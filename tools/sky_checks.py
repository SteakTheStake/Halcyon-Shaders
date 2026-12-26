"""Evaluate the actual End sky in linear HDR, before camera effects."""
from pathlib import Path
import sys
import unittest

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl


class SkyChecks(unittest.TestCase):
    def setUp(self):
        self.ctx = gl.create_standalone_context(require=330)
        self.addCleanup(self.ctx.release)
        self.fb = self.ctx.simple_framebuffer((384, 216), components=4, dtype="f4")
        self.addCleanup(self.fb.release)
        self.fb.use()

    def render(self, t, cube=1, bevel=0.38, scale=1.0, companions=1, comet=1, lightning=0,
               lens=1, face_lens=False):
        src = f"""#version 330 core
#define HN_SKY_SHAPE {cube}
#define HN_BEVEL {bevel}
#define HN_PLANET_SIZE {scale}
#define HN_END_COMPANIONS {companions}
#define HN_COMET {comet}
#define HN_PLANET_LIGHTNING {lightning}
#define HN_BLACK_HOLE {lens}
#define HN_GRID 16
uniform vec3 cameraPosition;
uniform float seconds;
in vec2 texcoord;
out vec4 color;
"""
        for name in ("math", "void"):
            src += expand(ROOT / f"shaders/lib/{name}.glsl") + "\n"
        src += """
void main() {
    vec3 front = normalize(vec3(-1.0,0.52,-0.25));
    vec3 right = normalize(cross(front, vec3(0.0,1.0,0.0)));
    vec2 p = (texcoord-0.5)*vec2(1.6,0.9);
    vec3 ray = normalize(front+right*p.x+cross(right,front)*p.y);
    color = vec4(hnVoid(ray,seconds,0.9/216.0),1.0);
}
"""
        if face_lens:
            src = src.replace("vec3 front = normalize(vec3(-1.0,0.52,-0.25));",
                              "vec3 front = normalize(vec3(0.83,0.57,0.45));")
        pg = self.ctx.program(vertex_shader=TRIANGLE, fragment_shader=src)
        vao = self.ctx.vertex_array(pg, [])
        pg["seconds"].value = t
        vao.render(vertices=3)
        pixels = np.frombuffer(self.fb.read(components=3, dtype="f4"), np.float32)
        vao.release()
        pg.release()
        self.assertTrue(np.isfinite(pixels).all())
        self.assertGreaterEqual(pixels.min(), 0.0)
        return pixels.reshape(216, 384, 3)

    def test_companions_and_comet(self):
        full = self.render(37.125)
        for opts in (dict(companions=0), dict(comet=0)):
            change = np.abs(full-self.render(37.125, **opts))
            self.assertGreater(change.max(), 0.5)
            # The translucent tail extends across the upper-left sky. Check
            # occlusion on the planet itself, then bound spill on the far right.
            self.assertLess(change[88:128, 172:212].max(), 1e-5)
            self.assertLess(change[:, 224:].max(), 0.001)

    def test_lensed_sky_and_shadow(self):
        plain = self.render(0, face_lens=True, lens=0)
        sphere = self.render(0, cube=0, face_lens=True)
        cube = self.render(0, face_lens=True)
        self.assertGreater(np.abs(cube-sphere).max(), 0.3)
        for shape, shot in enumerate([sphere, cube]):
            self.assertLess(shot[106:110,189:195].max(), 0.001)
            self.assertGreater(shot.max(), 1.0)
            np.testing.assert_allclose(plain[:, :30], shot[:, :30], atol=1e-5)
            wrapped = self.render(3600, cube=shape, face_lens=True)
            np.testing.assert_allclose(shot, wrapped, atol=1e-5)
            change = np.abs(shot-self.render(51, cube=shape, face_lens=True))
            self.assertGreater(change.max(), 0.1)

    def test_lightning_is_local_and_fades(self):
        delta = self.render(0.45, lightning=1)-self.render(0.45)
        self.assertGreater(delta[..., 2].max(), 0.05)
        self.assertLess(np.mean(delta[..., 2] > 0.01), 0.025)
        np.testing.assert_allclose(self.render(5.0, lightning=1), self.render(5.0), atol=1e-5)

    def test_shapes_and_time_wrap(self):
        for opts in (dict(cube=0), dict(bevel=0.10, scale=1.25), dict(bevel=0.65, scale=0.75)):
            start = self.render(0, **opts)
            end = self.render(3600, **opts)
            self.assertLess(np.abs(start-end).mean(), 0.0001)
            self.assertGreater(start.std(), 0.06)


if __name__ == "__main__":
    unittest.main(verbosity=2)
