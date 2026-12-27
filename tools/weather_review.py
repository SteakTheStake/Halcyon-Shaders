"""Build lossless comparisons of a shower, the night coast and two camera controls."""
import argparse
import re
import zipfile

from climate_review import write_page
from review import capture, load_run, preview_name, study_options


SCENES = {
    "lastRain": ("Clearing shower", "Face away from the low sun. Follow the color through the gaps in the rain."),
    "darkCoast": ("New moon", "Trace the pale lane of stars above the wave fronts. Look for dark openings inside it."),
    "whitecaps": ("Living tide", "Follow one breaking front. Compare the light in the foam with the water between waves."),
    "backlight": ("Against the sun", "Inspect the transition from the bright sky into the posts, then the glints on the water."),
    "cumulus": ("Cloud bank", "Compare the shadows under the white lobes and the detail in their thin edges."),
    "rim": ("Low sun", "Watch the light reach through the upper edges of the clouds."),
    "firstRain": ("First drops", "Look across the sea for gaps between the descending curtains."),
    "downpour": ("Downpour", "Compare the darkest folds in the clouds and the visibility at the horizon."),
    "afterRain": ("Last drops", "Face the light. Compare the brightness of the remaining rain and the color under the clouds."),
    "sunset": ("Sunset", "Compare the reflection under the sun with the sun itself."),
    "afterglow": ("Afterglow", "Inspect the warm lower clouds against the cooler upper sky."),
    "starField": ("Looking up", "Check the bright points, faint stars and areas of open sky above the coast."),
    "moon": ("Full moon", "Compare the size of the glow around the moon with the visibility of the stars."),
    "lanterns": ("Lantern pier", "Look at the dark post directly under the highest lamp and the broken reflections below."),
}
CAMERA = ("backlight", "lanterns", "rim", "whitecaps", "moon", "darkCoast")
# A camera move starts a fresh exposure. A time command alone can leave a held image.
TRIPOD = ("whitecaps", "lanterns", "darkCoast", "starField")


def inspect(number):
    root, report, times = load_run(number, True, [(name,) for name in SCENES])
    if not report.get("weather_study") or set(times) != {"clouds", "rain", "night"}:
        raise ValueError(f"Expected a completed weather route in {root}")
    label = preview_name(root, report)
    with zipfile.ZipFile(root / "shaderpacks/Halcyon-Native.zip") as archive:
        text = archive.read("shaders/lib/settings.glsl").decode()
    opts = dict(re.findall(r"^#define (HN_\w+) (\S+)", text, re.M))
    opts.setdefault("HN_TRAILS", "0")
    opts.update(study_options(root))
    requested = dict(report["overrides"])
    if "grid" in report:
        requested["HN_GRID"] = report["grid"]
    if any(opts.get(key) != str(value) for key, value in requested.items()):
        raise ValueError(f"Saved Iris settings differ from the capture record in {root}")
    if any(chunks != report["chunks"] for chunks, _ in times.values()):
        raise ValueError(f"Unexpected measured view distance in {root}")
    if opts["HN_METER"] != "2" or opts["HN_PLANKTON"] != "1":
        raise ValueError(f"Expected fixed exposure and bioluminescence in {root}")
    setup = report["driver_sha256"], report["chunks"], report.get("dh", False)
    return root, report["pack_sha256"], setup, opts, label


def build(before, current, bypass=None, exposure=None):
    target, sha, setup, standard, label = inspect(current)
    if any(standard[k] != v for k, v in {"HN_FILM": "1", "HN_SHUTTER": "0", "HN_TRAILS": "0"}.items()):
        raise ValueError("Choose a current build with Film Camera on and shutter off")

    def match(number, previous=False, **overrides):
        root, digest, route, options, name = inspect(number)
        if setup != route:
            raise ValueError(f"Camera driver, mods or view distance differ in {root}")
        if previous and digest == sha:
            raise ValueError("The weather comparison needs two different builds")
        if not previous and digest != sha:
            raise ValueError("Camera and shutter controls must use the same build")
        expected = dict(standard, **overrides)
        if expected != options:
            keys = sorted(k for k in expected.keys() | options.keys() if expected.get(k) != options.get(k))
            raise ValueError(f"Settings differ in {root} on {', '.join(keys)}")
        return root, name

    def page(file, title, a, b, left, right, keys, note):
        pairs = [dict(name=SCENES[k][0], note=SCENES[k][1], off=capture(a, k), on=capture(b, k)) for k in keys]
        footer = (f"<strong>{a.name} → {b.name}</strong><br>{note} "
                  "Original 1600 × 900 frames. Camera positions and weather commands match. "
                  "Waves, particle positions and cloud motion can differ.")
        write_page(file, title, left, right, pairs, footer)

    old, base = match(before, previous=True)
    page("Weather", "From rain to starlight", old, target, base, label, SCENES,
         "The same settings are active in both builds, including bioluminescence.")
    if bypass is not None:
        disabled, _ = match(bypass, HN_FILM="0")
        stock = ("Neutral", "Daylight", "Tungsten", "Monochrome")[int(standard["HN_STOCK"])]
        page("Camera", "Film Camera", disabled, target, "Bypass", stock + " film", CAMERA,
             "Only Film Camera changes. Compare contrast, glow and color together.")
    if exposure:
        average, _ = match(exposure[0], HN_SHUTTER="1")
        trails, _ = match(exposure[1], HN_SHUTTER="1", HN_TRAILS="1")
        page("Trails", "One second by the sea", average, trails, "Average", "Light Trails", TRIPOD,
             "Both shutters use one second. Each selected shot follows a change in camera pose.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before", type=int)
    parser.add_argument("current", type=int)
    parser.add_argument("--bypass", type=int)
    parser.add_argument("--exposure", type=int, nargs=2, metavar=("AVERAGE", "TRAILS"))
    build(**vars(parser.parse_args()))
