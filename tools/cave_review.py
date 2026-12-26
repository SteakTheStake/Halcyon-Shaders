"""Compare fixed-camera cave studies. Usage: python -B tools/cave_review.py 58 59

All values use post-tone-map display luma, 0..255. Each spatial sample is
compared with the median of eight neighbors four pixels away. A bright
outlier must exceed both 18 levels and four local median absolute deviations.
This is a proxy for bright noise. Real textures can trigger it. Check temporal
variation, brightness and contrast alongside it, and inspect the frames.
"""

import argparse
import hashlib
import json
from pathlib import Path
import re
import zipfile

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parents[1] / "out"
FRAMES = ("cave", "caveB", "caveC", "caveD")
# Half-open bounds in the 1600 x 900 cave view. Keep the sampling ring clear
# of the pool, glowing lava, floor, lamp, silhouette edges and wall corners.
REGIONS = {
    "left": (48, 60, 320, 380),
    "mid": (328, 164, 496, 348),
    "ceiling": (624, 28, 960, 148),
    "back": (722, 206, 930, 320),
    "right": (1288, 54, 1536, 306),
}


def samples(frames, rect):
    x0, y0, x1, y1 = rect
    def offset(dx, dy):
        return frames[:, y0+dy:y1+dy, x0+dx:x1+dx]
    y = offset(0, 0)
    ring = np.stack([offset(i, j) for i in (-4,0,4) for j in (-4,0,4) if i or j])
    median = np.median(ring, axis=0)
    mad = np.median(np.abs(ring-median), axis=0)
    residual = y-median
    bright = residual > np.maximum(18., 4.*mad)
    return tuple(x.reshape(len(y), -1) for x in (y, residual, bright))


def metrics(y, residual, bright):
    # Compute per-pixel population SD across stationary frames before pooling.
    sd = y.std(axis=0) if len(y)>1 else None
    p10, p90 = np.percentile(y, [10, 90])
    return dict(pixels_per_frame=y.shape[1], mean_luma=float(y.mean()),
                contrast_p90_p10=float(p90-p10), residual_p99=float(np.percentile(residual, 99)),
                bright_pct=float(100*bright.mean()),
                temporal_rms=float(np.sqrt(np.mean(sd*sd))) if sd is not None else None,
                temporal_p95=float(np.percentile(sd,95)) if sd is not None else None)


def review(run, reference):
    root = OUT / f"play-{run}"
    report = json.loads((root/"results.json").read_text(encoding="utf8"))
    if not report["shaders"] or (not reference and not report.get("cave_study")):
        raise ValueError(f"Run {run} needs --cave-study, or use --reference for unmatched shots")
    pack = root/"shaderpacks"/"Halcyon-Native.zip"
    if hashlib.sha256(pack.read_bytes()).hexdigest() != report["pack_sha256"]:
        raise ValueError(f"Run {run} pack has changed")
    with zipfile.ZipFile(pack) as z:
        source = z.read("shaders/lib/settings.glsl").decode()
    settings = dict(re.findall(r"^#define (HN_\w+) (\S+)", source, re.M))
    config = pack.with_suffix(".zip.txt")
    if config.exists():
        settings.update(line.split("=",1) for line in config.read_text().splitlines()
                        if "=" in line and not line.startswith("#"))
    if not reference and (settings["HN_METER"]!="2" or settings["HN_FILM"]!="0"
                          or settings["HN_SHUTTER"]!="0" or settings["HN_DIAGNOSTIC"]!="0"):
        raise ValueError(f"Run {run} needs manual exposure, film off, no shutter or debug view")
    timing, = [s for s in report["timings"] if s.startswith("cave ")]
    prefix, data = timing.split(" p50=")
    p50, p95, p99 = map(float,re.findall(r"([0-9.]+)ms",data))
    frames = []
    for name in FRAMES if report.get("cave_study") else FRAMES[:1]:
        path = root/"frames"/(name+".png")
        with Image.open(path) as im:
            if im.size != (1600,900):
                raise ValueError(f"{path} has unexpected dimensions {im.size}")
            rgb = np.asarray(im.convert("RGB"), dtype=np.float32)
            frames.append(rgb[...,0]*0.2126 + rgb[...,1]*0.7152 + rgb[...,2]*0.0722)
    frames = np.stack(frames)
    probes = {name:samples(frames, rect) for name,rect in REGIONS.items()}
    probes["all"] = tuple(np.concatenate(x,axis=1) for x in zip(*probes.values()))
    return dict(run=run, pack=report["pack_sha256"], driver=report["driver_sha256"],
                gi=int(settings["HN_TRACE_GI"]), frames=len(frames), timing=prefix,
                gpu_ms=dict(p50=p50,p95=p95,p99=p99),
                camera={key:settings["HN_"+key] for key in ("EXPOSURE","METER","FILM","GRID","EDGE_AA")},
                regions={k:metrics(*v) for k,v in probes.items()})


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("runs", nargs="+", type=int)
    parser.add_argument("--reference", action="store_true", help="Allow unmatched historical stills")
    parser.add_argument("--json", action="store_true")
    args = parser.parse_args()
    rows = [review(n,args.reference) for n in args.runs]
    if not args.reference:
        for row in rows[1:]:
            for key in ("driver","camera","timing"):
                if row[key] != rows[0][key]:
                    parser.error(f"Differing {key} in run {row['run']}")
    if args.json:
        print(json.dumps(dict(reference=args.reference, runs=rows), indent=2))
        return
    if args.reference:
        print("Unmatched references. Exposure and other settings may differ.")
    print("Run GI  Region    Mean  P90-P10  HP99  Bright%  TimeRMS  TimeP95")
    for r in rows:
        for name,m in r["regions"].items():
            temporal = ("       -        -" if r["frames"]==1 else
                        f"{m['temporal_rms']:8.2f} {m['temporal_p95']:8.2f}")
            print(f"{r['run']:3} {r['gi']:2}  {name:<7} {m['mean_luma']:6.2f} "
                  f"{m['contrast_p90_p10']:7.2f} {m['residual_p99']:5.2f} "
                  f"{m['bright_pct']:8.4f} {temporal}")
        t = r["gpu_ms"]
        print(f"  {r['timing']} GPU p50/p95/p99 {t['p50']:.3f}/{t['p95']:.3f}/{t['p99']:.3f} ms")
    print("HP99 = p99 above ring median. TimeRMS and TimeP95 use per-pixel luma SD.")


if __name__ == "__main__":
    main()
