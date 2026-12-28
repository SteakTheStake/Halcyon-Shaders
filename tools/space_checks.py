"""Measure End dust, ring transmission and cloud-deck illumination before film."""
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl, planet_textures
import numpy as np


class SpaceChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.ctx = gl.create_standalone_context(require=330)
        cls.addClassCleanup(cls.ctx.release)
        cls.fb = cls.ctx.simple_framebuffer((384, 216), components=4, dtype="f4")
        cls.addClassCleanup(cls.fb.release)

    def measure(self, shape=1):
        src = f"""#version 330 core
#define HN_SKY_SHAPE {shape}
#define HN_BEVEL 0.38
#define HN_PLANET_SIZE 1.0
#define HN_GRID 16
#define HN_ORBIT 0
#define HN_COMET 0
#define HN_END_COMPANIONS 0
#define HN_BLACK_HOLE 0
#define HN_PLANET_LIGHTNING 0
uniform vec3 cameraPosition;
in vec2 texcoord;
out vec4 color;
"""
        for name in ("math", "void"):
            src += expand(ROOT / f"shaders/lib/{name}.glsl") + "\n"
        src += """
void main() {
    vec2 xy=(texcoord-0.5)*vec2(1.6,0.9);
    vec3 sky=hnDeepSky(normalize(vec3(xy,1.0)),0.9/216.0);
    const vec3 front=normalize(vec3(0.43,0,1));
    const vec3 side=vec3(front.z,0,-front.x);
    const float rise=sqrt(1.0-0.39*0.39);
    const vec3 v=front*rise+vec3(0,0.39,0);
    const vec3 up=vec3(0,rise,0)-0.39*front;
    const vec3 sun=normalize(-0.82*side+0.54*up+0.06*v);
    vec3 q=hnSurface(xy.x*side+xy.y*up,v);
    float deck=hnLuma(hnGas(q,v,sun,23.5,0.006));
    vec4 belt=hnRings(1.2+1.2*texcoord.x,0.006);
    color=vec4(hnLuma(sky),deck,hnLuma(belt.rgb),belt.a);
}
"""
        pg = self.ctx.program(vertex_shader=TRIANGLE, fragment_shader=src)
        self.addCleanup(pg.release)
        for tex in planet_textures(self.ctx, pg): self.addCleanup(tex.release)
        vao = self.ctx.vertex_array(pg, [])
        self.addCleanup(vao.release)
        self.fb.use()
        vao.render(vertices=3)
        samples = np.frombuffer(self.fb.read(components=4, dtype="f4"), "f4")
        self.assertTrue(np.isfinite(samples).all())
        self.assertGreaterEqual(samples.min(), 0.0)
        return samples.reshape(216, 384, 4).transpose(2, 0, 1)

    def test_dark_horizon_and_gaps(self):
        sky, _, ring, opacity = self.measure()
        horizon = sky[96:120]
        self.assertLess(np.median(horizon), 0.008)
        self.assertLess(np.percentile(sky, 99), 0.065)
        self.assertGreater(sky.max(), 0.04)
        self.assertGreater(opacity.max(), 0.6)
        self.assertLess(opacity.max(), 0.96)
        self.assertTrue(np.all(ring <= opacity*0.65))
        self.assertTrue(np.all(ring[:, :24] == 0.0))
        print(f"Horizon median {np.median(horizon):.5f}, peak ring radiance {ring.max():.4f}")

    def test_terminator_both_shapes(self):
        for shape in (0, 1):
            _, deck, _, _ = self.measure(shape)
            day = deck[92:124, 32:112].mean()
            night = deck[92:124, 272:352].mean()
            self.assertGreater(day, 0.055)
            self.assertGreater(night, 0.0002)
            self.assertLess(night, day*0.16)
            print(f"Shape {shape}, lit deck {day:.4f}, shadowed deck {night:.4f}")


if __name__ == "__main__":
    unittest.main(verbosity=2)
