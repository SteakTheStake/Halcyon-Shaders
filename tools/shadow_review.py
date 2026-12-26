"""Compare concrete shadow edges in NativeScene.sunlight, e.g. shadow_review.py 40 41.

These are display-referred measurements in fixed 1600x900 captures. They depend
on the tone curve and exposure. Compare identical settings and inspect the PNGs
for moved geometry. A wider or lower-contrast edge can hide a large step.
"""
import argparse
from pathlib import Path

import numpy as np
from PIL import Image


OUT = Path(__file__).resolve().parents[1] / "out"
# Right-hand edges cast on light gray concrete. Avoid corners, leaves and posts.
# Each half-open rectangle includes an interior shadow and sunlit margin.
EDGES = {
    "penumbra": {"deck": (925, 505, 1010, 533), "canopy": (925, 626, 1045, 716)},
    "penumbraLow": {"deck": (1119, 519, 1183, 546), "canopy": (1030, 625, 1170, 756)},
}


def crossing(signal, level):
    """First crossing with fractional pixel position on every scan line."""
    row = np.arange(len(signal))
    i = np.argmax(signal >= level, axis=1)
    if np.any(i == 0):
        raise ValueError("Edge outside sample window. Check the camera and material.")
    a, b = signal[row, i - 1], signal[row, i]
    return i - 1 + (level - a) / (b - a)


def measure(region):
    # Anchor each row to the dark and bright ends of the same concrete plane.
    dark = np.median(region[:, :7], axis=1)
    contrast = np.median(region[:, -7:], axis=1) - dark
    if contrast.min() < 20:
        raise ValueError("Insufficient contrast. Check the scene and shader settings.")
    signal = (region - dark[:, None]) / contrast[:, None]
    # Suppress isolated grain while retaining 2-3 px terraces.
    filtered = (signal[:, :-2] + 2 * signal[:, 1:-1] + signal[:, 2:]) * 0.25
    inner = crossing(filtered, 0.10)
    outer = crossing(filtered, 0.90)
    # A straight physical edge projects to a line. Residuals include any
    # concrete texture or film noise still present after filtering.
    y = np.arange(len(inner))
    residual = inner - np.polyval(np.polyfit(y, inner, 1), y)
    largest_step = np.diff(filtered, axis=1).max(axis=1)
    return {
        "contrast": float(np.median(contrast)),
        "width_px": float(np.median(outer - inner)),
        "step_pct": float(100 * np.percentile(largest_step, 90)),
        "jag_px": float(np.sqrt(np.mean(residual ** 2))),
    }


def review(run):
    for scene, probes in EDGES.items():
        path = OUT / f"play-{run}" / "frames" / (scene + ".png")
        with Image.open(path) as image:
            if image.size != (1600, 900):
                raise ValueError(f"{path} needs the 1600x900 NativeScene camera")
            rgb = np.asarray(image.convert("RGB"))
            for name, (x0, y0, x1, y1) in probes.items():
                luma = rgb[y0:y1, x0:x1] @ [0.2126, 0.7152, 0.0722]
                yield scene, name, measure(luma)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("run", type=int, nargs="+", help="Isolated playtest numbers")
    args = parser.parse_args()
    print("Run  Scene         Edge     Contrast  Width px  Step %  Jag px")
    for run in args.run:
        for scene, edge, stats in review(run):
            print(f"{run:3}  {scene:<12}  {edge:<7}  {stats['contrast']:8.2f}"
                  f"  {stats['width_px']:8.2f}  {stats['step_pct']:6.2f}  {stats['jag_px']:6.2f}")
    print("Display luma 0-255. Median 10-90% width. P90 peak step as % of contrast.")
    print("Jag is RMS deviation of the 10% contour from a straight line, in pixels.")


if __name__ == "__main__":
    main()
