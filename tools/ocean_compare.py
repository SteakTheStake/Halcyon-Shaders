"""Compare two --ocean-study runs in a portable, lossless HTML slider."""

import argparse
import json
from pathlib import Path
import re
import zipfile

from review import OUT, capture, load_run, preview_name, study_options


SCENES = [
    ("ocean", "Open sea", "Look for long swells carrying shorter ripples across the face of the water."),
    ("oceanTop", "From above", "Compare the darker troughs with the scatter of broken white foam along the crests."),
    ("oceanLow", "At wave height", "Follow the near crests across the horizon. Check for sharp joins and sudden changes in height."),
    ("oceanSunset", "Last light", "Trace the backlit edges and the reflection of the sunset on small ripples."),
    ("storm", "Rising wind", "Compare the swell and whitecaps with Open sea at the same camera position."),
    ("stormNext", "15 ticks later", "Switch between this frame and Rising wind. Follow the crests as they travel and the foam as it disperses."),
    ("stormLow", "Storm horizon", "Watch the silhouette of the nearer waves against the storm sky."),
    ("stormTop", "Storm from above", "Check how foam spreads over the surface and breaks into fine strands."),
    ("rocks", "Rocky outcrop", "Inspect the contact between the moving surface and the sides of the rocks."),
    ("oceanDive", "Under the swell", "Look up at the reflected underside and the transition to the sky."),
    ("shallows", "Sheltered water", "Check for gaps at the shore and look through the shallows to the bed."),
    ("dive", "Under the pond", "Compare the submerged bed and the viewing window with the open sea."),
]


def ocean_run(number):
    root, report, timings = load_run(number, True, SCENES)
    if report.get("ocean_reel"):
        raise ValueError("Use the standard ocean route without --ocean-reel for timed comparisons")
    if not report.get("ocean_study") or len(report["timings"]) != 1 or "ocean" not in timings:
        raise ValueError(f"Expected a complete ocean study in {root}")
    name = preview_name(root, report)  # Verifies the archive against results.json.
    # Iris removes overrides equal to the default of each individual build.
    with zipfile.ZipFile(root/"shaderpacks/Halcyon-Native.zip") as archive:
        source = archive.read("shaders/lib/settings.glsl").decode()
    options = dict(re.findall(r"^#define (HN_\w+) (\S+)", source, re.M))
    overrides = study_options(root)
    options.update(overrides)
    expected = dict(report.get("overrides", {}))
    for key, field in (("HN_WAVE_MESH", "water_mesh"), ("HN_GRID", "grid"), ("HN_CURRENT", "current_override")):
        if field in report:
            expected[key] = report[field]
    if any(options.get(k) != str(v) for k, v in expected.items()):
        raise ValueError(f"Settings differ from recorded overrides in {root}")
    if any(options[k] != v for k, v in dict(HN_FILM="0", HN_METER="2", HN_DIAGNOSTIC="0", HN_SHUTTER="0").items()):
        raise ValueError(f"Expected fixed exposure with film, diagnostics and shutter off in {root}")
    chunks, median = timings["ocean"]
    # timeView records the final sorted sample as p99 for a batch of 96.
    peak = float(re.search(r"p99=([0-9.]+)ms$", report["timings"][0])[1])
    mesh = int(options.pop("HN_WAVE_MESH"))
    return root, report, name, options, mesh, chunks, median, peak


def build(before, after, surface=False):
    a, old, left, first, mesh_a, chunks_a, cost_a, peak_a = ocean_run(before)
    b, new, right, second, mesh_b, chunks_b, cost_b, peak_b = ocean_run(after)
    if old["driver_sha256"] != new["driver_sha256"] or chunks_a != chunks_b:
        raise ValueError("Camera driver or chunk count differs")
    changed = sorted(k for k in first.keys() & second.keys() if first[k] != second[k])
    if surface:
        if (old["pack_sha256"] != new["pack_sha256"] or mesh_a != mesh_b
                or changed != ["HN_GRID"]):
            raise ValueError("A surface comparison requires one build and only a different pixel grid")
        def label(grid):
            return f"{grid}×{grid}" if grid != "0" else "Smooth"
        left, right = label(first["HN_GRID"]), label(second["HN_GRID"])
    elif changed:
        raise ValueError("Different effective options " + ", ".join(changed))
    elif old["pack_sha256"] == new["pack_sha256"] and mesh_a == mesh_b:
        raise ValueError("Expected different archives or displacement settings")
    if left == right:
        left, right = f"Run {before}", f"Run {after}"
    grid = int(first["HN_GRID"])
    mode = f"{grid}×{grid}" if grid else "Smooth"
    pairs = []
    for key, label, note in SCENES:
        row = dict(name=label, note=note, off=capture(a, key), on=capture(b, key))
        if key == "ocean":
            row["times"] = [chunks_a, cost_b, cost_a]
        pairs.append(row)
    footer = (
        f"<strong>Open sea · {chunks_a} chunks · 1440p</strong><br>"
        f"{left} · displacement {mesh_a}% · {cost_a:.3f} ms median · {peak_a:.3f} ms peak<br>"
        f"{right} · displacement {mesh_b}% · {cost_b:.3f} ms median · {peak_b:.3f} ms peak<br>"
        "Each timing covers 96 stationary GPU draws after 24 warm-ups. The original 1600 × 900 "
        "screenshots use matched cameras and fixed exposure. Wave, rain and cloud phases can differ."
    )
    page = Path(__file__).with_name("review.html").read_text(encoding="utf8")
    page = re.sub(r"<footer>.*?</footer>", f"<footer>{footer}</footer>", page, flags=re.S)
    title = "Surface detail" if surface else "Ocean swells"
    for key, value in dict(TITLE=title, MODE="Fixed exposure" if surface else mode, BASE=left, CURRENT=right,
                           KEY="hidden", ROUTE="null", DATA=json.dumps(pairs)).items():
        page = page.replace("@@" + key + "@@", value)
    if "@@" in page:
        raise ValueError("Unfilled template field")
    target = OUT/("Surface.html" if surface else "Ocean.html")
    target.write_text(page, encoding="utf8")
    print(f"{left} vs {right}, {len(pairs)} pairs, {target}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before", type=int)
    parser.add_argument("after", type=int)
    parser.add_argument("--surface", action="store_true", help="Compare two grid sizes in the same archive")
    args = parser.parse_args()
    build(args.before, args.after, args.surface)
