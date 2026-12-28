"""Compare two --land-study runs and an optional same-build settings control."""
import argparse
from html import escape
import re
import zipfile

from climate_review import write_page
from playtest import LAND_EVENTS, LAND_FRAMES, LAND_TIMINGS, land_options
from review import capture, load_run, preview_name, study_options


SCENES = {
    "courses": ("Cobble and planks", "Compare each stone and mossy joint with the thin plank seams and iron nails."),
    "underside": ("Horizontal logs", "Look along the exposed undersides of logs on both horizontal axes."),
    "collar": ("Root collar", "View the trunk at ground level and trace the roots through the grass."),
    "petals": ("Wildflower bed", "Inspect petal spacing, overlapping heads and centers at a low angle."),
    "tulips": ("Tulips from above", "Compare the four cups and the smaller bluet at the edge of the bed."),
    "clusters": ("Flower shapes", "Compare the orchid, lily bells, torchflower and wither rose against the same background."),
    "masonry": ("Masonry", "Follow the mortar joints from stone into mossy, cracked, fired clay and deepslate brick."),
    "samples": ("Material study", "Look across each row for the change from polished stone to ore, ribbed bark to wool, and gravel to concrete."),
    "quarry": ("Spruce and stone", "Trace the bark on the posts and the end grain of the fallen log. Compare sand in sun and shade."),
    "ledge": ("Snow shelf", "Look for the edge of each snow layer against the rock. Check the grain on the vertical and horizontal faces."),
    "wildflowers": ("Wildflowers", "Compare the color of the petals, the grass between them and the light on the far trunks."),
    "woodland": ("Under the trees", "Look through the gap between the crowns. Check the edges of the ferns and the light reaching the moss."),
    "glade": ("Last light", "The camera stays beneath the same trees at dusk. Look for points of light near the low vegetation and detail in the shaded trunks."),
    "shower": ("Summer rain", "Return to the meadow in rain. Compare the nearest leaves with the more distant canopy and the sky behind it."),
    "verge": ("At the sand line", "Compare the border where the sand meets turf on the left and the grass overlaps stone on the right."),
    "roots": ("Bark and roots", "The left trunk has bark. The right one is stripped. Follow each base down to the soil and check the flowers in front."),
    "raking": ("Across the ground", "Inspect the surface from a shallow angle. Look for pinholes, stretched edges and broken silhouettes."),
    "glasshouse": ("West windows", "Follow the light from three stained windows onto white quartz. Check the shadows between the windows."),
    "sunpatch": ("Across the floor", "The panes run from light blue through yellow to red, left to right. Compare each patch on the floor with the shade beside it."),
    "vault": ("Torch by the pool", "Trace the torchlight over the water to the sculk and amethyst. Check that the far ledges remain visible."),
    "embers": ("Torch removed", "Look for lingering orange light and for any daylight on the ceiling of this sealed cave."),
    "caldera": ("Basalt pillars", "Compare the dark columns against the glowing pool. Check the distant lava fall and the air above the surface."),
    "crust": ("Above the lava", "Follow the dark crust into the hot seams. Check the edge of the small rock shelf against the lava."),
    "archipelago": ("End islands", "Follow the spiral behind the island, the bright cloud tops and the point where the near rings cross the planet."),
    "eclipse": ("Across the void", "Turn toward the dark center of the lens. Follow the bent starlight and the bright edge of the disk."),
}


# Centers are in original capture pixels, followed by the shared magnification.
DETAILS = {
    "courses": [("Stone edges", 256, 390, 2.8), ("Moss", 524, 365, 3.2),
                ("Deepslate", 786, 385, 3), ("Nail heads", 1016, 443, 3.8),
                ("Wood grain", 1302, 420, 3)],
    "underside": [("Birch", 399, 173, 2.6), ("Inside corner", 673, 373, 3),
                  ("Oak", 1044, 303, 3), ("Grass tips", 1070, 760, 3)],
    "archipelago": [("Storm eye", 707, 365, 2.6), ("Upper jet", 757, 174, 3.3),
                    ("Dust and rings", 880, 524, 2.8), ("Moon", 418, 285, 4)],
    "collar": [("Buttress", 852, 498, 2.4), ("Grass blades", 705, 540, 4),
               ("Side root", 464, 542, 3.6), ("Poppy", 1261, 368, 3.5)],
    "petals": [("Poppy", 342, 456, 4), ("Daisy", 664, 482, 4),
               ("Cornflower", 820, 452, 4), ("Dandelion", 1134, 528, 4),
               ("Allium", 1440, 445, 4)],
    "tulips": [("Red and orange", 362, 488, 2.8), ("Pink and white", 982, 468, 2.8),
               ("Bluet", 1360, 460, 4)],
    "clusters": [("Orchid", 474, 508, 3.8), ("Lily", 648, 509, 3.8),
                 ("Torchflower", 962, 504, 3.0), ("Wither rose", 1260, 510, 3.5)],
    "masonry": [("Stone", 494, 384, 3), ("Moss", 633, 212, 3),
                ("Cracks", 787, 395, 3), ("Clay", 1097, 418, 3),
                ("Deepslate", 1398, 390, 3)],
    "roots": [("Base", 550, 627, 2), ("Stacked bark", 553, 405, 3),
              ("Upper join", 553, 136, 3.5), ("Stripped", 1300, 479, 2.5),
              ("Stripped join", 1360, 116, 3.8)],
    "sunpatch": [("Pillar foot", 1028, 417, 3), ("Red window", 1350, 536, 3),
                 ("Shaded corner", 614, 273, 3)],
    "verge": [("Sand", 367, 424, 3), ("Grass fringe", 1108, 593, 3), ("Poppy", 924, 276, 3)],
    "samples": [("Inclusions", 623, 195, 2.6), ("Cloth", 977, 441, 2.6)],
    "quarry": [("Bark", 347, 197, 2.4), ("End grain", 410, 575, 2.8),
               ("Stone", 1320, 379, 2.6), ("Sand", 872, 748, 3)],
    "wildflowers": [("Shaded turf", 691, 762, 3), ("Sunlit turf", 1252, 756, 3),
                    ("Petals", 548, 496, 2.4)],
}


EVENT_PAIRS = (
    ("sunlit", "ingress", "First contact", "The camera holds still as the approaching disk cuts into the afternoon side of the sun."),
    ("ingress", "totality", "Lights out", "Watch the uncovered arc disappear and look for a fine corona and the first stars."),
    ("ingress", "egress", "Across the disk", "Equal time offsets about noon. The uncovered limb changes sides."),
    ("emptyHand", "firelight", "Torch", "A lit torch occupies the main hand. Check the warm face of the pillar and the stone on either side."),
    ("emptyHand", "soulLight", "Soul torch", "Only the off hand carries a light. Compare the cold side of the same pillar."),
    ("firelight", "bothHands", "Both hands", "The warm torch stays put. A second, blue light falls across the opposite side.")
)


def event_page(number):
    root, report, timings = load_run(number, True, [(k,) for k in LAND_EVENTS])
    if (not report.get("land_events") or tuple(report["poses"]) != LAND_EVENTS
            or tuple(timings) != ("bothHands",) or timings["bothHands"][0] != report["chunks"]):
        raise ValueError("Use a complete --land-events session")
    label = preview_name(root, report)
    settings = study_options(root)
    if settings.get("HN_ECLIPSE") != "1" or settings.get("HN_METER") != "2":
        raise ValueError("Event shots require the natural eclipse and fixed land exposure")
    pairs = []
    for a, b, title, note in EVENT_PAIRS:
        if report["poses"][a] != report["poses"][b]:
            raise ValueError("Event camera moved")
        pairs.append(dict(name=title, note=note, off=capture(root,a), on=capture(root,b)))
    footer = (f"<strong>{label} · {root.name} · {report['chunks']} chunks</strong><br>"
              "Original 1600 × 900 images from a single run. Each pair changes game time or inventory. "
              "The camera, exposure and shader settings stay fixed within the pair.")
    write_page("Transit", "At noon and underground", "Before", "After", pairs, footer)


def inspect(number):
    classic = tuple(k for k in LAND_FRAMES if k not in ("courses","underside"))
    garden = tuple(k for k in classic if k != "clusters")
    previous = tuple(k for k in garden if k not in ("collar", "petals", "tulips", "masonry"))
    original = tuple(k for k in previous if k not in ("verge", "roots", "raking", "samples"))
    root, report, times = load_run(number, True, [(key,) for key in original])
    if (not report.get("land_study") or tuple(report["poses"]) not in (original, previous, garden, classic, LAND_FRAMES)
            or not set(report["poses"]).issubset(report["frames"])
            or tuple(times) != LAND_TIMINGS or any(n != report["chunks"] for n, _ in times.values())):
        raise ValueError(f"Missing land study poses or timings in {root}")
    label = preview_name(root, report)
    archive = root / "shaderpacks/Halcyon-Native.zip"
    with zipfile.ZipFile(archive) as pack:
        text = pack.read("shaders/lib/settings.glsl").decode()
    defaults = dict(re.findall(r"^#define (HN_\w+) (\S+)", text, re.M))
    requested = report["overrides"]
    changes = [f"{k}={v}" for k, v in requested.items() if k not in {"HN_METER", "HN_FILM", "HN_STOCK"}]
    if land_options(archive, changes) != requested:
        raise ValueError(f"Unexpected fixed camera settings in {root}")
    effective = defaults | study_options(root)
    expected = defaults | {k: str(v) for k, v in requested.items()}
    if effective != expected:
        raise ValueError(f"Saved Iris options disagree with the capture record in {root}")
    if any(effective[k] != v for k, v in dict(HN_GRID="16", HN_EXPOSURE="0.0", HN_DIAGNOSTIC="0",
                                              HN_SHUTTER="0").items()):
        raise ValueError(f"Expected the default grid, exposure and standard view in {root}")
    return root, report, times, label, effective


def compare(before, current, name, scenes, control=False, linked=False):
    def frame(root, key):
        data = capture(root, key)  # Also validates the PNG format and resolution.
        return f"{root.name}/frames/{key}.png" if linked else data

    a, left, ta, base, x = inspect(before)
    b, right, tb, label, y = inspect(current)
    if any(left.get(k) != right.get(k) for k in ("driver_sha256", "poses", "chunks", "dh")):
        raise ValueError("Camera driver, poses, biomes, view distance or mods differ")
    changed = sorted(k for k in x.keys() & y.keys() if x[k] != y[k])
    if left["pack_sha256"] == right["pack_sha256"]:
        if not changed or left["land_detail"] or not right["land_detail"]:
            raise ValueError("Use the standard run first, then a control with different settings")
        base, label = "Standard", "Control"
        if changed == ["HN_STYLE"]:
            styles = {"0": "Vanilla Ultra", "1": "Natural", "2": "Nocturne", "3": "Golden Hour"}
            base, label = styles[x["HN_STYLE"]], styles[y["HN_STYLE"]]
        if changed == ["HN_DEPTH_MODE"]:
            modes = {"0": "Normals", "1": "Parallax", "2": "Mesh"}
            for run, options in ((left, x), (right, y)):
                count = run.get("tess_evaluations")
                if count is not None and (count > 0) != (options["HN_DEPTH_MODE"] == "2"):
                    raise ValueError("The measured tessellation stages disagree with the requested modes")
            base, label = modes[x["HN_DEPTH_MODE"]], modes[y["HN_DEPTH_MODE"]]
        if changed == ["HN_INDIRECT_SAMPLES"] and y["HN_INDIRECT_SAMPLES"] == "0":
            base, label = "Local bounce and occlusion", "Both off"
        description = "Changed controls · " + " · ".join(
            f"{escape(k)} {escape(x[k])} → {escape(y[k])}" for k in changed)
        name = name or "LandDetail"
    else:
        if control:
            raise ValueError("Use the current build for the extra control")
        # One archive can use an explicit mesh override to match a newer default.
        left_shared = {k: v for k, v in left["overrides"].items() if k != "HN_DEPTH_MODE"}
        right_shared = {k: v for k, v in right["overrides"].items() if k != "HN_DEPTH_MODE"}
        if changed or left_shared != right_shared:
            raise ValueError("Use identical shared settings and overrides for two builds")
        if x.get("HN_DEPTH_MODE") == y.get("HN_DEPTH_MODE") == "2":
            if any(r.get("tess_evaluations") == 0 for r in (left, right)):
                raise ValueError("Mesh comparison needs active tessellation in both builds")
        if base == label:
            base, label = f"Run {before}", f"Run {current}"
        description = "Shared settings match. Each build uses its own defaults for newly introduced options."
        name = name or "Land"
    pairs = []
    if not scenes and "roots" in left["poses"]:
        first = tuple(k for k in ("courses", "underside", "collar", "archipelago", "masonry", "roots", "petals", "tulips", "clusters", "verge", "wildflowers",
                                  "quarry", "raking", "samples") if k in left["poses"])
        scenes = first + tuple(k for k in left["poses"] if k not in first)
    for key in scenes or left["poses"]:
        title, note = SCENES[key]
        pair = dict(name=title, note=note, off=frame(a, key), on=frame(b, key))
        if key in DETAILS:
            pair["details"] = DETAILS[key]
        if key in ta:
            pair["times"] = [left["chunks"], tb[key][1], ta[key][1]]
        pairs.append(pair)
    footer = (f"<strong>{a.name} → {b.name} · Daylight film · 16 × 16 grid · {left['chunks']} chunks</strong><br>"
              f"{description}<br>Original 1600 × 900 captures in constructed scenes. Poses and weather commands match. "
              "Particles, plants and clouds can move between runs. Timings show the median of 96 stationary "
              "1440p GPU draws after 24 warm-ups.")
    write_page(name, "From meadow to void", base, label, pairs, footer)


def build(before, current, detail=None, name=None, scenes=None, events=None, linked=False):
    if name and not re.fullmatch(r"[A-Za-z0-9_-]+", name):
        raise ValueError("Use a simple filename without extension")
    compare(before, current, name, scenes, linked=linked)
    if detail is not None:
        compare(current, detail, (name or "Land") + "Detail", scenes, control=True, linked=linked)
    if events is not None:
        event_page(events)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before", type=int)
    parser.add_argument("current", type=int)
    parser.add_argument("--events", type=int, help="Additional eclipse and held-light session")
    parser.add_argument("--detail", type=int, help="Additional run with the current ZIP and changed controls")
    parser.add_argument("--name", help="Output filename in out without extension")
    parser.add_argument("--scenes", choices=LAND_FRAMES, nargs="+", help="Include only these shots in the given order")
    parser.add_argument("--linked", action="store_true",
                        help="Link local frame folders in comparisons to avoid duplicating the PNG files")
    build(**vars(parser.parse_args()))
