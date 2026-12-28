"""Measure open-water crests and glitter in linear light, before film and fog."""

from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl
from tools.optics_checks import planar_settings
import numpy as np


class CrestChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        ctx = gl.create_standalone_context(require=430)
        cls.addClassCleanup(ctx.release)
        source = "#version 330 core\n#define HN_OVERWORLD 1\n"
        source += planar_settings() + "\n".join(expand(ROOT / "shaders/lib" / f"{s}.glsl")
                                                 for s in ("environment", "light"))
        source += """
uniform sampler2D depthtex1, colortex4;
in vec2 texcoord;
layout(location=0) out vec4 body;
layout(location=1) out vec4 glitter;
layout(location=2) out vec4 caps;
layout(location=3) out vec4 wake;
"""
        source += "\n".join(expand(ROOT / "shaders/lib" / f"{s}.glsl")
                            for s in ("reflection", "water"))
        source += """
void main() {
    float lift=(gl_FragCoord.x-0.5)/127.0;
    float squeeze=hnSeaCompression(mat2(0.04-0.08*lift),1.0);
    vec3 up=vec3(0.0,1.0,0.0);
    body=vec4(hnSwellScatter(lift,squeeze,0.0,0.0,hnSkyFill(up,1.0),vec3(0.0)),squeeze);
    float rain=(gl_FragCoord.y-0.5)/127.0;
    vec3 n=normalize(vec3(lift*0.14,1.0,0.0));
    float closeWidth=hnGlitterWidth(1.0,rain,0.03125,1.0);
    float distantWidth=hnGlitterWidth(1.0,rain,0.20,1.0);
    glitter=vec4(hnGlitter(up,n,up,n.y,closeWidth),hnGlitter(up,n,up,n.y,distantWidth),
                 closeWidth,distantWidth);
    vec2 p=(gl_FragCoord.xy-64.0)/16.0;
    caps=vec4(hnSeaFoam(p,1.25,0.03125,vec2(0.13,-0.23),0.98,0.90,0.0,1.0,1.0,0.0),1.0);
    // Four quadrants test day, covered water, still water and disturbed open sea.
    float night=step(0.5,rain);
    float sky=step(0.5,lift);
    float stress=step(0.75,max(rain,lift));
    wake=vec4(hnLuminousWake(p,0.01,night,sky,stress),
              hnLuminousWake(p,0.30,1.0,1.0,1.0).b);
}
"""
        source = source.replace("#define HN_PLANKTON 0", "#define HN_PLANKTON 1")
        pg = ctx.program(vertex_shader=TRIANGLE, fragment_shader=source)
        cls.addClassCleanup(pg.release)
        vao = ctx.vertex_array(pg, [])
        cls.addClassCleanup(vao.release)
        outputs = [ctx.texture((128, 128), 4, dtype="f4") for _ in range(4)]
        for texture in outputs:
            cls.addClassCleanup(texture.release)
        target = ctx.framebuffer(outputs)
        cls.addClassCleanup(target.release)
        target.use()
        vao.render(vertices=3)
        cls.body, cls.glitter, cls.caps, cls.wake = [
            np.frombuffer(texture.read(), "f4").reshape(128, 128, 4) for texture in outputs
        ]

    def test_only_disturbed_near_water_glows_under_night_sky(self):
        self.assertTrue(np.isfinite(self.wake).all())
        self.assertFalse(self.wake[:64].any())
        self.assertFalse(self.wake[:, :64].any())
        self.assertFalse(self.wake[64:96, 64:96].any())
        self.assertFalse(self.wake[:, :, 3].any())
        crest = self.wake[96:, 64:, :3]
        self.assertTrue((crest[:, :, 2] > crest[:, :, 1]).all())
        self.assertGreater(crest[:, :, 2].max(), 1.0)
        self.assertLess(np.median(crest[:, :, 2]), 0.75)

    def test_rain_lip_and_trough(self):
        trough, lip = self.body[0, 0], self.body[0, -1]
        self.assertTrue(np.isfinite(self.body).all())
        self.assertTrue(np.all(np.diff(self.body[0, :, 3]) >= 0))
        self.assertEqual((trough[3], lip[3]), (0.0, 1.0))
        self.assertGreater(trough[2], trough[1])
        self.assertGreater(lip[1], 1.1 * lip[2])
        self.assertGreater(lip[1], 8.0 * trough[1])
        print(f"Overcast trough RGB {trough[:3]}, lip {lip[:3]}")

    def test_glitter_concentrates_on_resolved_ripples(self):
        self.assertTrue(np.isfinite(self.glitter).all())
        near, far, near_width, far_width = self.glitter.transpose(2, 0, 1)
        self.assertTrue(np.all(near_width < far_width))
        self.assertTrue(np.all(near[:, 0] > far[:, 0]))
        self.assertTrue(np.all(near[:, -1] < far[:, -1]))
        self.assertLess(float(near.max()), 7.15)
        print(f"Clear normal-incidence glitter peak {near[0, 0]:.3f}, distant {far[0, 0]:.3f}")

    def test_breaker_keeps_openings_at_grid_16(self):
        cover = self.caps[:, :, 0]
        self.assertTrue(np.isfinite(cover).all())
        self.assertGreater((cover < 0.15).mean(), 0.20)
        self.assertGreater((cover > 0.85).mean(), 0.10)
        self.assertLess(cover.mean(), 0.55)
        print(f"Strong crest cover {cover.mean():.2%}, open cells {(cover < 0.15).mean():.2%}")


if __name__ == "__main__":
    unittest.main(verbosity=2)
