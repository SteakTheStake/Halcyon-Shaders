"""Build a local split viewer for a pair of fixed-exposure Nether studies."""
import argparse

from climate_review import write_page
from playtest import NETHER_FRAMES
from review import load_run, preview_name


VIEWS = {
    "lake": ("Lava lake", "Compare the lower faces of the basalt columns and the distance visible between the three falls."),
    "crust": ("Moving crust", "Drag the motion slider to follow the drifting plates. The cliffs and raised magma block stay in place."),
    "falls": ("Lavafalls", "Look at the strands parting around cooled fragments on the far left and the brighter center of the main fall."),
    "caldera": ("Caldera", "The fire and lava both warm the rock. Look for darker seams and a cool upper wall."),
    "litVault": ("Two lanterns", "Follow the blue light from the soul lantern on the left across the polished floor. Warm light comes from the right."),
    "darkVault": ("Lights removed", "Same room, same exposure. Both pools of colored light should disappear when the lanterns are removed."),
}
DETAILS = {
    "lake": [("Inlet", 614, 499, 2.2), ("Warm ledge", 1110, 526, 2.7)],
    "crust": [("Cooling skin", 804, 635, 2.4), ("Magma", 880, 239, 2.4)],
    "falls": [("Rear fall", 682, 308, 2.4), ("Ropes", 900, 409, 2.8)],
    "caldera": [("Fire", 1183, 440, 2.4), ("Basalt", 369, 449, 2.4)],
    "litVault": [("Soul lantern", 400, 478, 2.4), ("Lantern", 1185, 478, 2.4)],
}


def inspect(number):
    root, report, times = load_run(number, True, [(key,) for key in NETHER_FRAMES])
    if not report.get("nether_study") or tuple(report["poses"]) != NETHER_FRAMES:
        raise ValueError("Expected --nether-study with all 13 captures")
    if set(times) != {"lake", "caldera"} or any(n != report["chunks"] for n, _ in times.values()):
        raise ValueError("Expected timings for the same render distance")
    if report["overrides"].get("HN_METER") != 2:
        raise ValueError("Expected manual exposure")
    return root, report, times, preview_name(root, report)


def capture(root, key):
    path = root / "frames" / (key + ".png")
    if not path.is_file():
        raise ValueError(path)
    return path.relative_to(root.parent).as_posix()


def compare(before, after):
    a, left, ta, first = inspect(before)
    b, right, tb, last = inspect(after)
    for key in ("chunks", "driver_sha256", "poses", "overrides"):
        if left[key] != right[key]:
            raise ValueError("Unmatched " + key)
    pairs = []
    for key, (name, note) in VIEWS.items():
        pair = dict(name=name, note=note, off=capture(a, key), on=capture(b, key))
        if key in DETAILS:
            pair["details"] = DETAILS[key]
        if key in ta:
            pair["times"] = [left["chunks"], tb[key][1], ta[key][1]]
        if key == "crust":
            sequence = []
            for i in range(8):
                shot = "crust" + (str(i) if i else "")
                x, y = [r["capture_seconds"][shot] - r["capture_seconds"][key] for r in (left, right)]
                sequence.append(dict(off=capture(a, shot), on=capture(b, shot),
                                     label=f"{i+1} / 8 · Left +{x:.2f} s · Right +{y:.2f} s"))
            pair["sequence"] = sequence
        pairs.append(pair)
    footer = (f"<strong>{a.name} → {b.name} · Daylight film · {left['chunks']} chunks</strong><br>"
              "Original 1600 × 900 Minecraft captures from a constructed basalt delta. "
              "Camera and exposure match. Motion samples show elapsed capture time within each run. "
              "The lava phase and particles vary. Timings are medians of 96 stationary GPU draws at 1440p.")
    write_page("Nether", "Fire and basalt", first, last, pairs, footer)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before", type=int)
    parser.add_argument("after", type=int)
    args = parser.parse_args()
    compare(args.before, args.after)
