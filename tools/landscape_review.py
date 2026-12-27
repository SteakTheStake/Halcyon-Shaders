"""Compare two builds across matched ocean, flight and optional inlet captures."""
import argparse

import climate_review
import flight_review
import ocean_compare
from review import capture


FLIGHT = [
    ("coast0", "Above the grove", "Compare the dark spruce crowns against the pale shore and the far ice spires."),
    ("coast60", "Stony bay", "Follow the shadowed slope down to the water. Check how clearly the ice stands out beyond it."),
    ("coast120", "Ice channel", "Look along the narrow strip of open water between the snow and the blue ice."),
    ("coast180", "Frozen coast", "Trace the bright water between the floes. Compare the frosted tops with the blue faces in shade."),
    ("coast240", "Ice wall", "Inspect the pale veins in the right wall and the dark water at its foot."),
    ("ridge0", "Snowy ridge", "Compare the snow in direct light with the blue shadows under the spruce branches."),
    ("ridge60", "Tree line", "Follow the last spruce up to the ridge. Check the snow edges against the sky."),
    ("ridge120", "Rock and snow", "Look at the shadow under each snow ledge and the exposed rock between steps."),
    ("ridge180", "High pass", "Trace the sunlit edge of the snow into the haze. Check the separation between slopes."),
    ("ridge240", "Far summit", "Compare the nearest terraces with the crest as it fades into the clouds."),
]
HIGHLIGHTS = ("coast180", "oceanSunset", "ridge0", "stormLow", "warm_ocean", "coldRain")


def inspect(ocean, flight, inlet=None):
    sea, water, label, options, mesh, chunks, *_ = ocean_compare.ocean_run(ocean)
    sky, air, _, flight_options, route = flight_review.inspect(flight)
    # The ocean helper returns displacement separately for its mesh comparisons.
    settings = {"Ocean": dict(options, HN_WAVE_MESH=str(mesh)), "Flight": flight_options}
    roots = {"Ocean": sea, "Flight": sky}
    reports = [water, air]
    distances = [chunks, air["chunks"]]
    if inlet is not None:
        shore, climate, (distance, _), _, shore_options = climate_review.inspect(inlet)
        roots["Inlet"] = shore
        settings["Inlet"] = shore_options
        reports.append(climate)
        distances.append(distance)
    if any(r["pack_sha256"] != water["pack_sha256"] for r in reports):
        raise ValueError(f"All routes on the same side must use the archive from {sea}")
    if any(r["driver_sha256"] != air["driver_sha256"] for r in reports):
        raise ValueError(f"All routes must use the camera driver from {sky}")
    setup = (route, distances, [r.get("dh", False) for r in reports])
    return roots, label, water["pack_sha256"], settings, setup, air["flight"]


def build(ocean, flight, inlet=None):
    a, base, old, before, first, _ = inspect(ocean[0], flight[0], inlet[0] if inlet else None)
    b, current, new, after, second, rows = inspect(ocean[1], flight[1], inlet[1] if inlet else None)
    if old == new:
        raise ValueError("Choose two different builds")
    if first != second:
        raise ValueError("Camera drivers, view distances, mods, flight paths or biomes differ")
    for group, options in before.items():
        other = after[group]
        changed = sorted(k for k in options.keys() | other.keys() if options.get(k) != other.get(k))
        if changed:
            raise ValueError(f"{group} settings differ in " + ", ".join(changed))
    if base == current:
        base, current = "Before", "After"

    stops = {f'{r["leg"]}{r["tick"]}': r for r in rows}
    groups = {"Flight": FLIGHT, "Ocean": ocean_compare.SCENES}
    if inlet:
        groups["Inlet"] = climate_review.SCENES
    scenes = {key: (group, label, note) for group, views in groups.items() for key, label, note in views}
    pairs = []
    for key in dict.fromkeys([*HIGHLIGHTS, *scenes]):
        if key not in scenes:
            continue
        group, label, note = scenes[key]
        pair = dict(name=label, note=note, off=capture(a[group], key), on=capture(b[group], key))
        if group == "Flight":
            stop = stops[key]
            biome = stop["biome"].replace("_", " ")
            pair["tick"] = stop["tick"]
            pair["note"] = f'{stop["leg"].title()} flight · {biome} · Y {stop["pose"][1]:.1f}. {note}'
        else:
            pair["note"] = f"{group} study · {note}"
        pairs.append(pair)

    runs = {"Ocean": ocean, "Flight": flight}
    if inlet:
        runs["Inlet"] = inlet
    sources = " &nbsp; / &nbsp; ".join(f"{group} {left} → {right}" for group, (left, right) in runs.items())
    footer = (f"<strong>{sources}</strong><br>"
              "The ridge and coast flights cross naturally generated terrain. "
              "The other scenes use controlled test worlds. Each pair shares the same camera and settings. "
              "Waves, clouds and rain can move between runs. Original captures at 1600 × 900.")
    climate_review.write_page("Landscapes", "Landscapes", base, current, pairs, footer)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("ocean", "flight", "inlet"):
        parser.add_argument("--" + name, nargs=2, type=int, metavar=("BEFORE", "AFTER"),
                            required=name != "inlet", help=f"Run numbers for the {name} pair")
    args = parser.parse_args()
    build(args.ocean, args.flight, args.inlet)
