"""Isolate stellar radiance, clock motion and the lunar veil before the cloud pass."""
from pathlib import Path
import sys
import unittest

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl


class NightChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        ctx = gl.create_standalone_context(require=330)
        cls.addClassCleanup(ctx.release)
        cls.fb = ctx.simple_framebuffer((512, 320), components=4, dtype="f4")
        cls.addClassCleanup(cls.fb.release)
        src = "#version 330 core\n#define HN_OVERWORLD 1\n"
        for name in ("settings", "environment"):
            src += expand(ROOT / f"shaders/lib/{name}.glsl") + "\n"
        src += """
in vec2 texcoord;
uniform bool reflected;
uniform bool turn;
out vec4 color;
void main() {
    vec2 p=2.0*texcoord-1.0;
    vec3 centre=normalize(vec3(0.407,0.883,0.235));
    vec3 normal=normalize(vec3(0.625,-0.447,0.64));
    vec3 ray=normalize(centre+0.94*p.x*cross(normal,centre)+0.8*p.y*normal);
    vec3 moon=vec3(0.0,1.0,0.0);
    // Follow the same field as the moon moves along an untilted orbit.
    if (turn) {
        mat2 rotation=mat2(0.8,-0.6,0.6,0.8);
        ray.xy=rotation*ray.xy;
        moon.xy=rotation*moon.xy;
    }
    color=vec4(hnNightSky(ray,moon,frameTimeCounter,reflected),
               hnLuma(hnAir(ray,-moon,0.0)));
}
"""
        cls.pg = ctx.program(vertex_shader=TRIANGLE, fragment_shader=src)
        cls.addClassCleanup(cls.pg.release)
        cls.vao = ctx.vertex_array(cls.pg, [])
        cls.addClassCleanup(cls.vao.release)
        cls.pg["viewHeight"].value = 900.0
        cls.pg["gbufferProjectionInverse"].write(np.diag([1, 0.7, 1, 1]).astype("f4").tobytes())

    def render(self, phase=4, reflected=False, turn=False, time=0.0):
        for key, value in dict(moonPhase=phase, reflected=reflected,
                               turn=turn, frameTimeCounter=time).items():
            self.pg[key].value = value
        self.fb.use()
        self.vao.render(vertices=3)
        result = np.frombuffer(self.fb.read(components=4, dtype="f4"), "f4").reshape(320, 512, 4)
        self.assertTrue(np.isfinite(result).all())
        self.assertGreaterEqual(result.min(), 0.0)
        return result

    def test_stellar_depth(self):
        direct = self.render()[..., :3]
        broad = self.render(reflected=True)[..., :3]
        lane = broad[138:182]
        self.assertGreater(lane.mean(), 0.001)
        self.assertGreater(lane.std(), 0.32 * lane.mean())
        self.assertLess(broad[:30].mean(), 0.1 * lane.mean())
        hot = np.mean(direct.max(axis=2) > 0.20)
        self.assertGreater(hot, 0.0001)
        self.assertLess(hot, 0.045)
        self.assertLess(broad.max(), 0.2)
        print(f"Reflected lane mean {lane.mean():.5f}, direct bright pixels {hot:.3%}")

    def test_phase_response(self):
        full = self.render(phase=0)
        dark = self.render(phase=4)
        self.assertLess(full[..., :3].mean(), 0.8 * dark[..., :3].mean())
        self.assertGreater(full[..., 3].mean(), dark[..., 3].mean())

    def test_clock_and_timer_wrap(self):
        field = self.render()[..., :3]
        for view in (self.render(turn=True), self.render(time=3600.0)):
            self.assertLess(np.abs(view[..., :3] - field).mean(), 0.00002)


if __name__ == "__main__":
    unittest.main(verbosity=2)
