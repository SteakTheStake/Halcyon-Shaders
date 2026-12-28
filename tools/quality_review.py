"""Build linked split views for four --quality-study runs of one archive."""
import argparse
import re
import zipfile
from itertools import combinations

from climate_review import write_page
from land_review import DETAILS, SCENES
from nether_review import capture
from playtest import QUALITY_FRAMES, QUALITY_PROFILES, QUALITY_TIMINGS, quality_options
from review import load_run, preview_name, study_options


def inspect(number, profile):
    root, report, times = load_run(number, True, [(key,) for key in QUALITY_FRAMES])
    if (not report.get("quality_study") or report.get("profile") != profile
            or tuple(report["poses"]) != QUALITY_FRAMES or tuple(times) != QUALITY_TIMINGS
            or any(n != report["chunks"] for n, _ in times.values())):
        raise ValueError(f"Expected a complete {profile} study in {root}")
    label = preview_name(root, report)
    archive = root / "shaderpacks/Halcyon-Native.zip"
    requested = quality_options(archive, profile)
    if requested != report["overrides"]:
        raise ValueError(f"Profile and recorded overrides differ in {root}")
    # Iris omits default settings when rewriting its options file.
    with zipfile.ZipFile(archive) as pack:
        source = pack.read("shaders/lib/settings.glsl").decode()
    defaults = dict(re.findall(r"^#define (HN_\w+) (\S+)", source, re.M))
    defaults.update(re.findall(r"^const (?:int|float) (\w+)\s*=\s*([^; ]+);", source, re.M))
    effective = defaults | study_options(root)
    if effective != defaults | {k: str(v) for k, v in requested.items()}:
        raise ValueError(f"Saved Iris settings disagree with {profile} in {root}")
    return root, report, times, label


def budgets(runs, selected):
    headers = ("Preset", "Shadow map", "Range", "Shadow taps", "Shaft samples",
               "Indirect samples", "Reflection steps", "Meadow", "Ocean")
    cells = 'style="padding:4px 16px 4px 0;white-space:nowrap"'
    rows = []
    for name in QUALITY_PROFILES:
        _, report, times, _ = runs[name]
        settings = report["overrides"]
        values = [name.title(), f'{int(settings["shadowMapResolution"]):,}²',
                  f'{float(settings["shadowDistance"]):g} blocks']
        for key in ("HN_SHADOW_SAMPLES", "HN_AIR_SAMPLES", "HN_INDIRECT_SAMPLES", "HN_REFLECT_STEPS"):
            values.append(str(int(settings[key]) or "Off"))
        values.extend(f"{times[key][1]:.2f} ms" for key in ("wildflowers", "ocean"))
        color = "var(--mint)" if name in selected else "inherit"
        rows.append(f'<tr style="color:{color}">' +
                    "".join(f"<td {cells}>{v}</td>" for v in values) + "</tr>")
    return ('<div style="overflow-x:auto;margin:12px 0"><table aria-label="Rendering costs by preset" '
            'style="text-align:left;font-variant-numeric:tabular-nums"><thead><tr>' +
            "".join(f'<th scope="col" {cells}>{v}</th>' for v in headers) +
            '</tr></thead><tbody>' + "".join(rows) + '</tbody></table></div>')


def compare(numbers, baseline=None):
    runs = {p: inspect(n, p) for n, p in zip(numbers, QUALITY_PROFILES, strict=True)}
    if baseline is not None:
        runs["BASE"] = inspect(baseline, "HIGH")
    high = runs["HIGH"][1]
    for name, (folder, report, _, _) in runs.items():
        if name != "BASE" and report["pack_sha256"] != high["pack_sha256"]:
            raise ValueError(f"Expected the same archive for the four tiers in {folder}")
        for key in ("driver_sha256", "chunks", "poses"):
            if report[key] != high[key]:
                raise ValueError(f"Unmatched {key} in {folder}")

    pages = {(a, b): "Quality" + a.title() + b.title() for a, b in combinations(QUALITY_PROFILES, 2)}
    pages["POTATO", "MAX"] = "Quality"
    if baseline is not None:
        pages["BASE", "HIGH"] = "QualityBaseline"
    labels = {p: p.title() for p in QUALITY_PROFILES}
    if baseline is not None:
        labels["BASE"] = runs["BASE"][3] + " High"
    for (a, b), filename in pages.items():
        left, _, ta, first = runs[a]
        right, _, tb, last = runs[b]
        pairs = []
        for key in ("wildflowers", "woodland", "quarry", "ledge", "ocean"):
            if key == "ocean":
                title = "Open ocean"
                note = "Follow the reflected sky across the wave crests. The exact wave and cloud positions vary."
            else:
                title, note = SCENES[key]
            pair = dict(name=title, note=note, off=capture(left, key), on=capture(right, key))
            if key in DETAILS:
                pair["details"] = DETAILS[key]
            if key in ta:
                pair["times"] = [high["chunks"], tb[key][1], ta[key][1]]
            pairs.append(pair)
        links = []
        for (x, y), page in pages.items():
            label = f"{labels[x]} / {labels[y]}"
            links.append(f'<strong>{label}</strong>' if filename == page else
                         f'<a style="color:var(--mint)" href="{page}.html">{label}</a>')
        footer = (" · ".join(links) + budgets(runs, (a, b)) +
                  f"{first} · {left.name} → {last} · {right.name} · {high['chunks']} chunks · Daylight film<br>"
                  "Original 1600 × 900 Minecraft captures at matching poses and exposure. "
                  "GPU times show the median of 96 stationary draws at 2560 × 1440.")
        write_page(filename, "Quality presets", labels[a], labels[b], pairs, footer)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in QUALITY_PROFILES:
        parser.add_argument(name.lower(), type=int)
    parser.add_argument("--baseline", type=int, help="Optional High run from an earlier archive")
    args = parser.parse_args()
    compare([getattr(args, p.lower()) for p in QUALITY_PROFILES], args.baseline)
