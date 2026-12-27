"""Time close terrain detail alone at 1440p. This is not a game frame."""
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl
from tools.surface_fixture import foundry_texture, surface_variant
import numpy as np


BODY = """
uniform int kind;
uniform float span;
in vec2 texcoord;
layout(location=0) out vec4 result;
void main() {
    vec2 coord=(texcoord-0.5)*vec2(2560,1440)*span;
    vec3 local=vec3(coord,-3.0);
    vec2 uv=fract(coord);
    vec4 c=textureLod(gtexture,uv,0.0);
    vec3 face=vec3(0,0,1),n=face;
    #if HN_SURFACE_DETAIL > 0
        c=hnBotanical(kind,uv,vec2(0.5),vec2(0.5),local,c);
    #endif
    vec3 base=hnLinear(c.rgb);
    #if HN_SURFACE_DETAIL > 0
        if(hnGroundMaterial(kind) && hnLowResolutionTile(vec2(0.5))) {
            base=hnGroundColor(uv,vec2(0.5),vec2(0.5),vec3(1),base,span);
            hnSurfaceDetail(kind,local,face,span,base,n);
        }
    #endif
    result=vec4(base*dot(n,vec3(0.36,0.5,0.78)),c.a);
}
"""


def measure():
    ctx = gl.create_standalone_context(require=330)
    fb = ctx.simple_framebuffer((2560, 1440), components=4, dtype="f2")
    fb.use()
    data = np.random.default_rng(23).integers(45, 220, (16, 16, 4), dtype=np.uint8)
    data[:, :, 3] = 255
    atlas = ctx.texture((16, 16), 4, data.tobytes())
    atlas.filter = gl.NEAREST, gl.NEAREST
    foundry = foundry_texture(ctx)
    foundry.use(1)
    atlas.use(0)
    src = "#version 330 core\n#define HN_OVERWORLD 1\nuniform sampler2D gtexture;\n"
    src += "\n".join(expand(ROOT / "shaders/lib" / (lib + ".glsl"))
                     for lib in ("settings", "environment", "relief", "surface", "botanical"))
    variants = []
    for level, enabled in ((1, 0), (1, 1), (2, 1)):
        fs = surface_variant(src, level, enabled)
        program = ctx.program(vertex_shader=TRIANGLE, fragment_shader=fs+BODY)
        program["gtexture"].value = 0
        if enabled:
            program["hnFoundry"].value = 1
        variants.append((program, ctx.vertex_array(program, [])))
    print(ctx.info["GL_RENDERER"], "2560x1440, single material, median ms, 96 draws each")
    print("scene     Preview23 Natural   Fine    Natural-P23  Fine-P23")
    for label, kind in (("granite", 110), ("timber", 115), ("turf", 135), ("sand", 111), ("petals", 120)):
        for program, vao in variants:
            if "kind" in program:
                program["kind"].value = kind
            program["span"].value = .004
            for _ in range(16):
                vao.render(vertices=3)
        queries = [[ctx.query(time=True) for _ in range(96)] for _ in variants]
        for start in range(0, 96, 8):
            order = (0, 1, 2) if start % 16 == 0 else (2, 1, 0)
            for i in order:
                for q in queries[i][start:start+8]:
                    with q:
                        variants[i][1].render(vertices=3)
        ns = np.array([[q.elapsed for q in qs] for qs in queries])
        if np.any((ns <= 0) | (ns >= 0xffffffff)):
            raise RuntimeError("Invalid GPU timestamps")
        legacy, natural, fine = np.median(ns, axis=1)/1e6
        print(f"{label:10s} {legacy:.4f}  {natural:.4f}  {fine:.4f}    {natural-legacy:+.4f}   {fine-legacy:+.4f}")
    for program, vao in variants:
        vao.release()
        program.release()
    foundry.release()
    atlas.release()
    fb.release()
    ctx.release()


if __name__ == "__main__":
    measure()
