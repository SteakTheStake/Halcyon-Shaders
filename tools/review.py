"""Make a portable HTML wipe from two isolated runs. Keep screenshots lossless."""
import argparse
import base64
import json
import hashlib
import zipfile
from pathlib import Path
import re
import statistics
import struct

OUT = Path(__file__).resolve().parents[1] / "out"
ROUTE = [
    ("deck", "Wet planks", "Watch the wet highlights along the pier, especially near the posts."),
    ("leaves", "Under the canopy", "Compare the edges of the leaves against the bright sky and check the oak bark for softness."),
    ("surface", "At the surface", "Just above the water, look at the sky reflection to the right of the spillways."),
    ("submerged", "Underwater", "Compare the gravel bed and the way light falls off with depth."),
    ("rise", "Resurfacing", "Check the underside of the surface and the transition near the bank."),
    ("stop", "Return to the pier", "Compare the lantern reflection with the edge of the wet log."),
    ("rest", "Holding still", "The camera has stopped for nearly five seconds. Water and rain keep moving."),
]
VIEWS = [
    ("ice", "Ice and lamplight", "Trace the fence and leaf edges in front of the ice. Look at the small lantern behind the central pane."),
    ("evening", "Last light", "Follow the sun across the water and check the silhouette at the horizon."),
    ("golden", "Golden hour", "Look through the leaves toward the sun. Follow the warm light over the pier and across the water."),
    ("rain", "Downpour", "Compare wet wood and foliage with the clear view. Watch the reflections break up on the rough surface."),
    ("night", "Moonlight", "Check the falloff around the lanterns and the contrast between warm reflections and cold sky."),
    ("pool", "Test pool", "Compare the sheltered spillway with the open one, then follow the tree reflection across the water."),
    ("shallows", "Shallows", "Check how much gravel detail survives under a single block of water."),
    ("falls", "Spillways", "Look for vertical strands of spray and a difference in brightness under cover."),
    ("dive", "Waterline", "Check the view through the underside of the surface and the falloff into the distance."),
    ("floor", "Sunlit bed", "Follow the refracted light across the bottom and into the shade."),
    ("cave", "Lantern cave", "Look at the warm reflections, distant walls and the light on the water beside the lava."),
    ("meadow", "Rocky coast", "Compare the cliff shadows and distant terrain at midday."),
    ("start", "Open sea", "Compare the ocean from above, especially where the sea floor drops away."),
    ("landscape", "Ocean horizon", "Look for changes in the water texture between the foreground and the horizon."),
    ("nether", "The Nether", "Inspect the transition from hot lava to distant haze."),
    ("end", "The End", "Trace the rings around the beveled gas giant and the bands along its edge."),
]

LIGHTING = [
    ("penumbraLow", "Canopy edge", "Follow the right edge of the foreground shadow. Slide across the transition to compare its steps and sharpness."),
    ("penumbra", "Overhead view", "Compare the shadow under the raised deck with the wider shadow under the canopy."),
    ("sunsetShadow", "Low sun", "Check the contact at each post and the longer sloping shadow."),
    ("lamps", "Two lanterns", "Look at the floor behind the posts and the pools of warm and cool light."),
    ("lampTurn", "Around the post", "Check the falloff near the base of the lamp from the opposite side."),
    ("lampRemoved", "One lantern", "The warm light has been removed. Check the shaded side of the remaining pillar."),
    ("sealedLamp", "Sealed source", "A glowstone block sits inside a sealed stone shell. Look for light escaping onto the room walls."),
    ("apertures", "Six openings", "One opening in each face of the shell lets light reach the room. Compare the transitions on the side walls."),
    ("aperturesReverse", "Opposite corner", "The same light seen from below. Look at the edges of the bright patch on the ceiling."),
]

WATER = [
    ("channel", "Around the post", "Look down the channel with south at the top. Trace the split upstream of the post and the wake behind it."),
    ("current", "Against the flow", "From downstream, follow the surface through the gap between the post and each bank."),
    ("gap", "At water level", "Look along the waterline for detached edges or a trail passing through the post."),
    ("channelWest", "West up", "The camera turns above the same stream. Follow the current past the lantern toward the outlet."),
    ("channelNorth", "North up", "The channel now runs down the image. Compare the two sides of the post and the point where they meet."),
    ("channelEast", "East up", "Compare the wake with the other three headings. Its position should stay tied to the post."),
    ("postRemoved", "Post removed", "The lantern and its support have been removed. Check the middle of the channel for a lingering split."),
    ("dam", "Closed dam", "Stone bricks now seal the channel. Look for any current crossing the wall or persisting downstream."),
    ("slopes", "Four directions", "Read the four basins from top left to bottom right. Water should run south, north, east and west respectively."),
    ("isolated", "Lower pool", "A separate pool sits below the four slopes. Check that it stays still around the bubble columns."),
    ("pool", "Test pool", "Compare sheltered and exposed water near the spillways. Look at where the surface meets the ice and banks."),
    ("shallows", "Shallows", "Trace the surface around the lily pads and the island. Watch for gaps in the shallow margin."),
    ("falls", "Spillways", "Compare the exposed waterfall with its shaded neighbor. Inspect the impact at the base of each fall."),
    ("spray", "In the rain", "Inspect the rain impacts around the spillway and the surface detail at the foot of the falling water."),
    ("dive", "Below the surface", "Look through the underside of the moving surface and follow the light across the bed."),
]

def preview_name(root, report):
    pack = root / "shaderpacks/Halcyon-Native.zip"
    if hashlib.sha256(pack.read_bytes()).hexdigest() != report["pack_sha256"]:
        raise ValueError(f"Build differs from {root}/results.json")
    with zipfile.ZipFile(pack) as z:
        match = re.search(rb"Development (Preview [0-9]+)", z.read("README.md"))
    return match[1].decode() if match else root.name

def study_options(root):
    lines = (root/"shaderpacks/Halcyon-Native.zip.txt").read_text().splitlines()
    return dict(line.split("=",1) for line in lines if line and not line.startswith("#"))

def water_options(root, report):
    if not report.get("water_study"):
        raise ValueError(f"Expected a water study for {root}")
    options = study_options(root)
    # Iris omits options equal to the pack defaults, including a 16x16 grid.
    with zipfile.ZipFile(root/"shaderpacks/Halcyon-Native.zip") as z:
        defaults = z.read("shaders/lib/settings.glsl").decode("utf8")
    for key, field in (("HN_CURRENT","current_override"), ("HN_WAVE_MESH","water_mesh"), ("HN_GRID","grid")):
        if key not in options:
            options[key] = re.search(rf"^#define {key} (\d+)", defaults, re.M)[1]
        if field in report and int(options[key]) != report[field]:
            raise ValueError(f"{key} differs from {root}/results.json")
    return options

def load_run(number, enabled, scenes):
    root = OUT / f"play-{number}"
    report = json.loads((root / "results.json").read_text(encoding="utf8"))
    if report["shaders"] is not enabled or not {v[0] for v in scenes}.issubset(report["frames"]):
        raise ValueError(f"Check shader state and scene list for {root}")
    times = {}
    for row in report["timings"]:
        key, size, chunks, count, median, *_ = row.split()
        if size != "2560x1440" or count != "n=96" or not re.fullmatch(r"chunks=\d+", chunks):
            raise ValueError(row)
        times[key] = [int(chunks[7:]), float(median.removeprefix("p50=").removesuffix("ms"))]
    return root, report, times

def measurements(root, report):
    timing = json.loads((root/"motion"/"timing.json").read_bytes())
    ns = timing.pop("draw_ns")
    if timing != report["motion"] or len(ns)!=1200 or min(ns)<=0:
        raise ValueError("Incomplete motion route")
    if timing["resolution"] != [2560,1440] or timing["chunks"] != 8:
        raise ValueError("Unexpected motion settings")
    return [round(statistics.median(ns[i:i+12])/1e6,3) for i in range(0,1200,12)]

def capture(root, name, folder="frames"):
    raw = (root / folder / (name + ".png")).read_bytes()
    if raw[:8] != b"\x89PNG\r\n\x1a\n" or struct.unpack(">II", raw[16:24]) != (1600, 900):
        raise ValueError(f"Unexpected format for {root} / {name}")
    return "data:image/png;base64," + base64.b64encode(raw).decode("ascii")

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("native", type=int)
    parser.add_argument("control", type=int)
    parser.add_argument("--previous", action="store_true", help="Compare against an earlier build")
    studies = parser.add_mutually_exclusive_group()
    studies.add_argument("--lighting", action="store_true", help="Compare two matching light studies")
    studies.add_argument("--water", action="store_true", help="Compare two matching water studies")
    args = parser.parse_args()
    scenes = LIGHTING if args.lighting else WATER if args.water else VIEWS
    if args.lighting or args.water: args.previous=True
    on, active, a = load_run(args.native, True, scenes)
    off, baseline, b = load_run(args.control, args.previous, scenes)
    if args.lighting:
        if not (active.get("light_study") and baseline.get("light_study")) or study_options(on)!=study_options(off):
            raise ValueError("Lighting runs require the same fixed-camera settings")
    if args.water:
        settings = water_options(on, active)
        if settings != water_options(off, baseline):
            raise ValueError("Water runs require matching current mode, grid, mesh and camera settings")
    if "indirect_samples_override" in active or "indirect_samples_override" in baseline:
        raise ValueError("Use the default sample counts for this High comparison")
    matched = active["pack_sha256"] == baseline["pack_sha256"]
    if matched == args.previous or baseline["driver_sha256"] != active["driver_sha256"]:
        raise ValueError("Unexpected build pair or different camera scripts")
    if {k:v[0] for k,v in a.items()} != {k:v[0] for k,v in b.items()}:
        raise ValueError("Timing configurations differ")
    previous = preview_name(off,baseline) if args.previous else "Shaders off"
    current = preview_name(on,active)
    views = []
    for name, label, note in scenes:
        pair = dict(name=label, note=note, on=capture(on,name), off=capture(off,name))
        if name in a:
            pair["times"] = [*a[name], b[name][1]]
        views.append(pair)
    route = None
    if "motion" in active or "motion" in baseline:
        poses=active["motion"]["poses"]
        if poses != baseline["motion"]["poses"] or set(poses)!={v[0] for v in ROUTE}:
            raise ValueError("Camera routes do not match")
        route=dict(on=measurements(on,active),off=measurements(off,baseline),
                   current=active["motion"]["draw_ms"],previous=baseline["motion"]["draw_ms"])
        for name,label,note in ROUTE:
            views.append(dict(name=label, note=note, tick=poses[name]["tick"],
                              on=capture(on,name,"motion"),off=capture(off,name,"motion")))
    page = Path(__file__).with_name("review.html").read_text(encoding="utf8")
    title, mode, filename = "Field studies", "High · 16×16", "Review.html"
    show_key = False
    if args.lighting:
        title, mode, filename = "Light and shadow", "Fixed exposure", "Lighting.html"
        page=re.sub(r"<footer>.*?</footer>","<footer>Isolated Minecraft captures at 1600 × 900. Both runs use the same camera, neutral color and manual exposure with grain and glow disabled. Clouds can move between runs.</footer>",page,flags=re.S)
    if args.water:
        survey = settings["HN_CURRENT"] == "3"
        title = "Current survey" if survey else "Water and foam"
        filename = "Currents.html" if survey else "Water.html"
        grid = int(settings["HN_GRID"])
        mode = ("Off", "Surface", "Voxel", "Survey")[int(settings["HN_CURRENT"])]
        mode += f" · {grid}×{grid}" if grid else " · Smooth"
        show_key = survey and current != "Preview 12"
        note = "Isolated Minecraft captures at 1600 × 900 with the same camera and fixed exposure. Water, spray and cloud motion can differ between runs."
        if survey and "Preview 12" in (previous, current):
            note += " Preview 12 uses surface height and slope to tint water."
        page = re.sub(r"<footer>.*?</footer>", f"<footer>{note}</footer>", page, flags=re.S)
    page = page.replace("@@TITLE@@", title).replace("@@MODE@@", mode)
    page = page.replace("@@KEY@@", "" if show_key else "hidden")
    page = page.replace("@@BASE@@", previous).replace("@@CURRENT@@", current)
    page = page.replace("@@ROUTE@@", json.dumps(route))
    page = page.replace("@@DATA@@", json.dumps(views, ensure_ascii=True))
    path = OUT / filename
    path.write_text(page, encoding="utf8")
    print(f"{len(views)} pairs, {path.stat().st_size / 1e6:.1f} MB", path)

if __name__ == "__main__":
    main()
