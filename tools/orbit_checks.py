"""Check the End sky, ring transmission and mineral sheen in linear HDR."""
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl, planet_textures
import numpy as np


class OrbitChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        ctx = gl.create_standalone_context(require=330)
        cls.addClassCleanup(ctx.release)
        cls.fb = ctx.simple_framebuffer((384, 216), components=4, dtype="f4")
        cls.addClassCleanup(cls.fb.release)
        src = "#version 330 core\n#define HN_END 1\n#define HN_RESOLVE 1\n"
        for name in ("settings", "environment"):
            src += expand(ROOT / f"shaders/lib/{name}.glsl") + "\n"
        src += """
in vec2 texcoord;
out vec4 color;
uniform int mode;
uniform int kind;
uniform vec3 view;
void main() {
    vec2 xy=(texcoord-0.5)*vec2(1.6,0.9);
    float t=frameTimeCounter;
    if(mode==0) {
        vec3 ray=normalize(hnPoleward+xy.x*hnAcross+xy.y*hnUpright);
        color=vec4(hnVoid(ray,t,0.9/216.0),1.0);
    } else if(mode==1) {
        vec3 world=vec3(xy.x*220.0,64.0,xy.y*220.0);
        float depth=hnIslandShade(world,t);
        color=vec4(depth,hnIslandShade(world+hnPoleward*16.0,t),0.0,1.0);
    } else if(mode==2) {
        vec3 sky=vec3(0.48), direct=vec3(0.61);
        hnOrbitLight(vec3(12.0*xy.x,-1.5,12.0*xy.y),vec3(0,1,0),view,
                     vec3(0.62),kind,t,sky,direct);
        color=vec4(sky+direct,1.0);
    } else {
        color=vec4(hnStarStream(6.0*xy,t,0.025),1.0);
    }
}
"""
        cls.pg = ctx.program(vertex_shader=TRIANGLE, fragment_shader=src)
        cls.addClassCleanup(cls.pg.release)
        for tex in planet_textures(ctx, cls.pg): cls.addClassCleanup(tex.release)
        cls.vao = ctx.vertex_array(cls.pg, [])
        cls.addClassCleanup(cls.vao.release)

    def render(self, mode, time=0.0, kind=0, view=(0.0, 1.0, 0.0)):
        self.fb.use()
        for key, value in dict(mode=mode, frameTimeCounter=time, kind=kind, view=view).items():
            self.pg[key].value = value
        self.vao.render(vertices=3)
        pixels = np.frombuffer(self.fb.read(components=3, dtype="f4"), "f4").reshape(216, 384, 3)
        self.assertTrue(np.isfinite(pixels).all())
        self.assertGreaterEqual(pixels.min(), 0.0)
        return pixels

    def test_shadow_translation_and_motion(self):
        bands = self.render(1)
        a, b = bands[..., 0], bands[..., 1]
        self.assertLessEqual(a.max(), 0.961)
        self.assertGreater((a > 0.5).mean(), 0.025)
        self.assertGreater((a == 0).mean(), 0.1)
        self.assertLess(np.abs(a - b).mean(), 0.00005)
        self.assertGreater(np.abs(a - self.render(1, 75)[..., 0]).mean(), 0.01)
        print(f"Island area above half shadow density {(a > 0.5).mean():.2%}")

    def test_view_angle_changes_minerals_only(self):
        low = (0.96, 0.28, 0.0)
        np.testing.assert_array_equal(self.render(2), self.render(2, view=low))
        change = np.abs(self.render(2, kind=127) - self.render(2, kind=127, view=low))
        self.assertGreater(change.mean(), 0.01)
        self.assertLess(change.max(), 1.1)

    def test_motion_and_clock_wrap(self):
        for mode in (0, 1, 3):
            first = self.render(mode)
            self.assertLess(np.abs(first - self.render(mode, 3600)).mean(), 0.0001)
            self.assertGreater(np.abs(first - self.render(mode, 17)).max(), 0.035)
        stream = self.render(3)
        self.assertLess((stream[..., 2] > 0.1).mean(), 0.2)
        self.assertGreater(stream.max(), 0.2)


if __name__ == "__main__":
    unittest.main(verbosity=2)
