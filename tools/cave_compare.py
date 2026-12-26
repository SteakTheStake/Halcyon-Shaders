"""Make a lossless four-frame comparison of two fixed-camera cave runs."""

import argparse
import json
import re
from pathlib import Path

from cave_review import FRAMES, review
from review import OUT, capture, load_run, preview_name, study_options


def build(before, after):
    shots = [(key,) for key in FRAMES]
    old, new = (review(n, False) for n in (before, after))
    a, base, _ = load_run(before, True, shots)
    b, active, _ = load_run(after, True, shots)
    for field in ("driver", "camera", "gi", "timing"):
        if old[field] != new[field]:
            raise ValueError("Run mismatch in " + field)
    if study_options(a) != study_options(b):
        raise ValueError("Shader settings differ")
    chunks = int(re.search(r"chunks=(\d+)", old["timing"])[1])
    if old["gi"] != 4:
        raise ValueError("Expected reservoir GI")
    left, right = preview_name(a, base), preview_name(b, active)
    frames = []
    for i, key in enumerate(FRAMES):
        frames.append(dict(name=f"Frame {i+1}", on=capture(b, key), off=capture(a, key),
            times=[chunks, new["gpu_ms"]["p50"], old["gpu_ms"]["p50"]],
            note="Drag across the dark stone at left. Watch for isolated bright flecks. "
                 "Switch frames to see which details hold still."))
    def pair(field, unit):
        return " → ".join(f'{r["regions"]["all"][field]:.2f}{unit}' for r in (old, new))
    footer = (
        f'<strong>Bright outliers {pair("bright_pct","%")} · '
        f'Temporal variation {pair("temporal_rms","")} · '
        f'Mean brightness {pair("mean_luma","")}</strong><br>'
        'Five fixed patches of stone across four 1600 × 900 captures, five game ticks apart. '
        'Brightness and temporal variation use display levels from 0 to 255. '
        'A bright outlier exceeds its local median by more than 18 levels and four median '
        'absolute deviations. Smoke and texture can also trigger the test. '
        'Both runs use manual exposure with film effects off. GPU times are medians of '
        '96 separate draws per run at 2560 × 1440.')
    html = Path(__file__).with_name("review.html").read_text(encoding="utf8")
    html = re.sub(r"<footer>.*?</footer>", f"<footer>{footer}</footer>", html, flags=re.S)
    # Clip a separate fixed-size container so the wipe stays aligned at both scales.
    html = html.replace('<img id="left" alt="">', '<div id="mask"><img id="left" alt=""></div>')
    html = html.replace('#left{clip-path:', '''#mask{position:absolute;inset:0;clip-path:''')
    html = html.replace("</style>", """
#photo.detail img{width:400%;height:400%;left:-5%;top:-50%;image-rendering:pixelated}
footer strong{color:var(--mint);font-weight:500}
@media(max-width:620px){.bar{flex-wrap:wrap}.actions{gap:4px}}
</style>""")
    html = html.replace("<small>Drag to compare</small>",
                        '<button id="zoom" aria-pressed="false">Inspect wall 4×</button>')
    html = html.replace("show(0);wipe(slider.value);", """
el("zoom").onclick=()=>{
  const detail=el("photo").classList.toggle("detail");
  el("zoom").setAttribute("aria-pressed",String(detail));
  el("zoom").textContent=detail?"Full view":"Inspect wall 4×";
};
show(0);wipe(slider.value);""")
    for key, value in dict(TITLE="Lava cave", MODE="Reservoir GI", KEY="hidden", BASE=left,
                           CURRENT=right, ROUTE="null", DATA=json.dumps(frames)).items():
        html = html.replace("@@"+key+"@@", value)
    if "@@" in html:
        raise ValueError("Unfilled template field")
    target = OUT / "Cave.html"
    target.write_text(html, encoding="utf8")
    print(left, "vs", right, target)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before", type=int)
    parser.add_argument("after", type=int)
    args = parser.parse_args()
    build(args.before, args.after)
