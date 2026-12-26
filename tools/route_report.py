"""Build a local scene and timing report for one isolated --motion run."""

import argparse
import html
import json
from pathlib import Path

from review import ROUTE, capture, load_run, measurements, preview_name, study_options


def report(run):
    scenes = [
        ("cave", "Lava cave"), ("pool", "Spillways"), ("meadow", "Rocky coast"),
        ("nightSurf", "Night water"), ("ice", "Clear ice"), ("lamps", "Lamp room"),
        ("lampRemoved", "Lamp removed"), ("wetStone", "Wet stone"),
        ("nether", "Nether"), ("end", "Ringed planet"), ("lens", "Black hole"),
    ]
    root, summary, stills = load_run(run, True, scenes)
    title = html.escape(preview_name(root, summary))
    route = summary["motion"]
    values = measurements(root, summary)
    poses = route["poses"]
    if set(poses) != {scene for scene, _, _ in ROUTE}:
        raise ValueError("Unexpected camera route")
    perf = route["draw_ms"]
    options = root/"shaderpacks/Halcyon-Native.zip.txt"
    settings = study_options(root) if options.exists() else {}
    maximum = 5 * (int(perf["maximum"] / 5) + 1)
    points = " ".join(f"{12*i+6},{100-100*v/maximum:.2f}" for i, v in enumerate(values))
    cards = []
    for name, caption, _ in ROUTE:
        tick = poses[name]["tick"]
        cards.append(("motion", name, caption, f"Tick {tick:,}", tick))
    for name, label in scenes:
        cost = f"{stills[name][1]:.2f} ms median" if name in stills else "Still camera"
        cards.append(("frames", name, label, cost, -1))
    buttons = []
    for folder, key, label, detail, tick in cards:
        capture(root, key, folder)  # Reject unexpected image formats or sizes.
        buttons.append(f'<a href="{folder}/{key}.png" data-tick="{tick}" data-label="{label}" '
                       f'data-detail="{detail}"><img alt="" src="{folder}/{key}.png">{label}</a>')
    controls = "\n".join(f"{k} = {v}" for k, v in sorted(settings.items()))
    replacements = dict(
        TITLE=title, BUTTONS="\n".join(buttons), POINTS=points, TOP=maximum,
        P50=f"{perf['p50']:.2f}", P95=f"{perf['p95']:.2f}", P99=f"{perf['p99']:.2f}",
        PEAK=f"{perf['maximum']:.2f}", WHEN=perf["worst_tick"],
        DETAILS=html.escape(controls or "Shader defaults"), ARCHIVE=summary["pack_sha256"],
    )
    page = Path(__file__).with_suffix(".html").read_text(encoding="utf8")
    for key, value in replacements.items():
        page = page.replace("@@"+key+"@@", str(value))
    if "@@" in page:
        raise ValueError("Unresolved field")
    output = root/"Route.html"
    output.write_text(page, encoding="utf8")
    print(output)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("run", type=int)
    report(parser.parse_args().run)
