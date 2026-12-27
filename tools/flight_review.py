"""Compare two --climate-flight runs, optionally with an AFTER weights diagnostic."""
import argparse
import math
import re
import zipfile
from itertools import pairwise

from climate_review import write_page
from review import capture, load_run, preview_name, study_options

LEGS = ("ridge", "coast")
STOPS = range(0, 241, 60)
SCENES = [(f"{leg}{tick}",) for leg in LEGS for tick in STOPS]
CHANNELS = ("cold coast", "reef", "dust", "wetland", "woodland", "mountain")


def route(rows, diagnostic):
    if len(rows) != len(LEGS)*241:
        raise ValueError("Expected 241 samples per flight leg")
    for i, row in enumerate(rows):
        leg, tick = LEGS[i//241], i%241
        if (row["leg"] != leg or row["tick"] != tick or type(row["tick"]) is not int
                or not re.fullmatch(r"[a-z0-9_]+", row["biome"])
                or len(row["pose"]) != 5
                or not all(type(v) in (int, float) and math.isfinite(v) for v in row["pose"])
                or type(row["ms"]) is not int or row["ms"] < 0
                or (tick and row["ms"] < rows[i-1]["ms"])):
            raise ValueError(f"Invalid flight sample at {leg} tick {tick}")
        if diagnostic:
            for key in ("raw", "air"):
                values = row.get(key, [])
                if len(values) != 6 or not all(type(v) is int and 0 <= v <= 255 for v in values):
                    raise ValueError(f"Invalid {key} at {leg} tick {tick}")
        if tick == 240 and (row["ms"] == rows[i-240]["ms"]
                            or all(r["pose"][:3] == row["pose"][:3] for r in rows[i-240:i])):
            raise ValueError(f"No elapsed time or movement on {leg}")
    return [(r["pose"], r["biome"]) for r in rows]


def inspect(number, diagnostic=0):
    root, report, _ = load_run(number, True, SCENES)
    if (report.get("climate_flight") is not True or report.get("debug_light", 0) != diagnostic
            or not re.fullmatch("[0-9a-f]{64}", report["driver_sha256"]) or report["chunks"] != 8):
        raise ValueError(f"Expected a climate flight with diagnostic {diagnostic} in {root}")
    label = preview_name(root, report)
    with zipfile.ZipFile(root/"shaderpacks/Halcyon-Native.zip") as pack:
        defines = pack.read("shaders/lib/settings.glsl").decode()
    opts = dict(re.findall(r"^#define (HN_\w+) (\S+)", defines, re.M))
    opts.update(study_options(root))
    fixed = dict(HN_DIAGNOSTIC=diagnostic, HN_METER=2, HN_FILM=0, HN_SHUTTER=0,
                 HN_STOCK=0, HN_GLARE="0.0", HN_GRAIN="0.0")
    fields = dict(grid="HN_GRID", water_mesh="HN_WAVE_MESH", current_override="HN_CURRENT",
                  lamplight_override="HN_LAMPLIGHT", indirect_samples_override="HN_INDIRECT_SAMPLES")
    for settings in (fixed, report["overrides"], {k:report[f] for f,k in fields.items() if f in report}):
        if any(opts.get(k) != str(v) for k,v in settings.items()):
            raise ValueError(f"Effective settings disagree with the flight setup in {root}")
    opts.pop("HN_DIAGNOSTIC")
    match = (report["driver_sha256"], report["chunks"], report.get("dh", False),
             route(report["flight"], diagnostic))
    return root, report, label, opts, match


def weights(values):
    return ", ".join(f"{name} {v/255:.1%}" for name,v in zip(CHANNELS, values) if v) or "neutral"


def chart_stats(rows):
    leg = rows[0]["leg"]
    changes = [b for a,b in pairwise(rows) if a["raw"] != b["raw"]]
    print(leg, "targets", " | ".join(f'{r["tick"]} {weights(r["raw"])}' for r in [rows[0], *changes]))
    gap, tick = max((b["ms"]-a["ms"], b["tick"]) for a,b in pairwise(rows))
    duration = rows[-1]["ms"]-rows[0]["ms"]
    print(f"{leg} chart duration {duration} ms, maximum gap {gap} ms at tick {tick}")
    for key in ("raw", "air"):
        delta, tick, name = max((abs(b[key][i]-a[key][i]), b["tick"], name)
                                for a,b in pairwise(rows) for i,name in enumerate(CHANNELS))
        dt = rows[tick]["ms"]-rows[tick-1]["ms"]
        print(f"{leg} maximum {key} step {delta}/255 in {name} at tick {tick} over {dt} ms")


def air_curve(leg, samples):
    name = "mountain" if leg == "ridge" else "cold coast"
    column = CHANNELS.index(name)
    target = [s["raw"][column] for s in samples]
    response = [s["air"][column] for s in samples]
    if len(set(target)) < 2 or len(set(response)) < 2:
        raise ValueError(f"Missing {name} transition on {leg}")
    return dict(label=name.capitalize(), target=target, response=response)


def build(before, after, chart=None):
    a, left, base, x, match = inspect(before)
    b, right, current, y, check = inspect(after)
    if match != check:
        raise ValueError("Flight driver, view distance, mods, camera path or biomes differ")
    if left["pack_sha256"] == right["pack_sha256"]:
        if x.get("HN_BIOME_AIR") != "0" or dict(x, HN_BIOME_AIR="1") != y:
            raise ValueError("For one archive, change only Biome Atmosphere from off to on")
        base, current = "Air off", "Air on"
    elif any(x[k] != y[k] for k in x.keys() & y.keys()):
        raise ValueError("Shared shader settings differ between builds")
    elif base == current:
        base, current = f"Run {before}", f"Run {after}"
    if chart is not None:
        c, probe, _, opts, check = inspect(chart, 19)
        if match != check or probe["pack_sha256"] != right["pack_sha256"] or opts != y:
            raise ValueError("Weights run must match AFTER apart from diagnostic 19")
        for name, in SCENES:
            capture(c, name)

    pairs = []
    for leg in LEGS:
        rows = [r for r in right["flight"] if r["leg"] == leg]
        crossings = [b for a,b in pairwise(rows) if a["biome"] != b["biome"]]
        print(leg, "biomes", " | ".join(f'{r["tick"]} {r["biome"]}' for r in [rows[0], *crossings]))
        if chart is not None:
            samples = [r for r in probe["flight"] if r["leg"] == leg]
            curve = air_curve(leg, samples)
            chart_stats(samples)
        for tick in STOPS:
            name = f"{leg}{tick}"
            px, py, pz = rows[tick]["pose"][:3]
            place = rows[tick]["biome"].replace("_", " ").capitalize()
            note = f"{place} · X {px:.1f} · Y {py:.1f} · Z {pz:.1f}. "
            if crossings:
                edge = min(crossings, key=lambda r: abs(tick-r["tick"]))["tick"]
                source, dest = (r["biome"].replace("_", " ") for r in rows[edge-1:edge+1])
                note += f"The route crosses from {source} into {dest} at tick {edge}. "
            if chart is not None:
                note += f'The separate weights run reads {weights(samples[tick]["air"])} after smoothing.'
            pairs.append(dict(name=f"{leg.title()} · {tick}", tick=tick, note=note,
                              off=capture(a, name), on=capture(b, name)))
            if chart is not None:
                pairs[-1]["curve"] = curve
    footer = (f'<strong>Two flights · {right["chunks"]} chunks · 1600 × 900</strong><br>'
              "Each leg starts at tick zero in naturally generated terrain. Camera positions and biomes match. "
              "Wind, waves and the time spent crossing each boundary can vary between runs.")
    write_page("Flight", "Biome crossings", base, current, pairs, footer)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before", type=int)
    parser.add_argument("after", type=int)
    parser.add_argument("--chart", type=int, help="Matching AFTER run with --debug-light 19")
    args = parser.parse_args()
    build(args.before, args.after, args.chart)
