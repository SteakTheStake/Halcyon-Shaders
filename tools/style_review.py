"""Render four style settings from identical offscreen cameras and lighting."""
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from tools.study import gl, draw, OUT

PAGE = """<!doctype html><html lang="en"><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Halcyon · Style studies</title>
<style>
*{box-sizing:border-box}
body{background:#101518;color:#ecf0ed;margin:0;font:16px/1.5 system-ui}
main{max-width:1440px;width:94%;margin:3vh auto}
header,nav,footer{display:flex;align-items:center;gap:10px;flex-wrap:wrap}
header{justify-content:space-between}h1{font-size:clamp(1.5em,3vw,2.2em);margin:0;font-weight:520;letter-spacing:-.04em}
a{color:#acdcd4}small,footer{color:#a7b7b4}small{letter-spacing:.16em}
button{padding:.55em .88em;font:inherit;color:inherit;border:1px solid #405154;
background:transparent;border-radius:8px;cursor:pointer}
button[aria-pressed=true]{background:#b8e7d9;border-color:#b8e7d9;color:#0c2424}
button:hover{border-color:white}
img{display:block;width:100%;aspect-ratio:16/9;max-height:68vh;object-fit:contain;
background:#080c10;margin:16px 0;border-radius:9px}output{margin-left:auto;color:#bed0ce}
footer{margin-top:14px;font-size:.9em}
</style>
<main>
<header><div><small>HALCYON &nbsp; / &nbsp; PREVIEW 31</small><h1>Style studies</h1></div>
<nav id="scenes" aria-label="Scene"><button>Coast</button><button>Sunset</button><button>Storm</button><button>Orbit</button></nav></header>
<img alt="Rendered shader study" src="styles/coast0.png" id="frame">
<nav id="looks" aria-label="Style"><button>Vanilla Ultra</button><button>Natural</button><button>Nocturne</button><button>Golden Hour</button>
<output id="note"></output></nav>
<footer>Standalone GLSL renders with the camera, time and light held fixed. Use keys 1–4 to change style.
<a href="Styles.html">Compare the two terrain styles in Minecraft</a></footer>
</main>
<script>
const frame=document.querySelector('#frame'), scenes=document.querySelector('#scenes'), looks=document.querySelector('#looks');
const notes=['16 × 16 with the original palette','Neutral color and softer highlights','Cooler, deeper shadows','Amber light and cool shade'];
let scene=0,style=0;
function render() {
  for (const [group,n] of [[scenes,scene],[looks,style]]) {
    group.querySelectorAll('button').forEach((b,i)=>{
      b.setAttribute('aria-pressed',i===n);
      b.onclick=()=>{if(group===scenes)scene=i;else style=i;render()};
    });
  }
  const title=scenes.children[scene].textContent;
  frame.src='styles/'+title.toLowerCase()+style+'.png';
  frame.alt=title+' in '+looks.children[style].textContent;
  document.querySelector('#note').textContent=notes[style];
}
document.addEventListener('keydown',e=>{if(/^[1-4]$/.test(e.key)){style=Number(e.key)-1;render()}});
render();
</script></html>
"""


def generate():
    target=OUT/"styles"
    target.mkdir(parents=True,exist_ok=True)
    ctx=gl.create_standalone_context(require=330)
    try:
        for scene in ("coast","sunset","storm","orbit"):
            for style in range(4):
                image=draw(ctx,(1280,720),scene,{"HN_STYLE":style})
                image.save(target/f"{scene}{style}.png")
    finally:
        ctx.release()
    (OUT/"StyleStudies.html").write_text(PAGE,encoding="utf8")


if __name__=="__main__":
    generate()
