"""Evaluate the Overworld cloud deck and End sky before camera effects."""
from pathlib import Path
import sys
import unittest

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl, planet_textures


class SkyChecks(unittest.TestCase):
    def setUp(self):
        self.ctx = gl.create_standalone_context(require=330)
        self.addCleanup(self.ctx.release)
        self.fb = self.ctx.simple_framebuffer((384, 216), components=4, dtype="f4")
        self.addCleanup(self.fb.release)
        self.fb.use()

    def test_cloud_lighting_and_coverage(self):
        # Sweep many bank cells with a fixed view. Turning the sun should
        # move the highlights while leaving the density field untouched.
        src = "#version 330 core\n#define HN_OVERWORLD 1\n"
        for name in ("settings", "environment"):
            src += expand(ROOT / f"shaders/lib/{name}.glsl") + "\n"
        src += """
in vec2 texcoord;
out vec4 color;
uniform vec3 lightDir;
uniform bool reflected;
void main() {
    vec2 base = (texcoord - 0.5) * vec2(16.0, 9.0);
    color = vec4(hnCloudLayer(base, vec2(0.21, -0.64), lightDir,
                              0.0, 37.125, reflected), 1.0);
}
"""
        pg = self.ctx.program(vertex_shader=TRIANGLE, fragment_shader=src)
        self.addCleanup(pg.release)
        vao = self.ctx.vertex_array(pg, [])
        self.addCleanup(vao.release)

        def deck(x):
            pg["lightDir"].value = (x, 0.6, 0.0)
            vao.render(vertices=3)
            data = np.frombuffer(self.fb.read(components=3, dtype="f4"), np.float32)
            self.assertTrue(np.isfinite(data).all())
            self.assertGreaterEqual(data.min(), 0.0)
            return data.reshape(-1, 3).T

        for reflected in (False, True):
            pg["reflected"].value = reflected
            alpha, beam, fill = deck(-0.8)
            other_alpha, other_beam, _ = deck(0.8)
            np.testing.assert_allclose(alpha, other_alpha, atol=1e-5)
            self.assertLessEqual(alpha.max(), 1.0)
            self.assertGreater((alpha > 0.9).mean(), 0.05)
            self.assertGreater((alpha < 0.1).mean(), 0.1)
            self.assertGreater(np.abs(beam - other_beam).mean(), 0.005)
            self.assertTrue((np.maximum(beam, fill) <= 1.5 * alpha + 1e-5).all())

    def render(self, t, cube=1, bevel=0.38, scale=1.0, companions=1, comet=1, lightning=0,
               lens=1, face_lens=False, cloud_steps=9):
        src = f"""#version 330 core
#define HN_SKY_SHAPE {cube}
#define HN_BEVEL {bevel}
#define HN_PLANET_SIZE {scale}
#define HN_END_COMPANIONS {companions}
#define HN_COMET {comet}
#define HN_PLANET_LIGHTNING {lightning}
#define HN_BLACK_HOLE {lens}
#define HN_GRID 16
#define HN_ORBIT 0
#define HN_CLOUD_STEPS {cloud_steps}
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
        planets=planet_textures(self.ctx,pg)
        pg["seconds"].value = t
        vao.render(vertices=3)
        pixels = np.frombuffer(self.fb.read(components=3, dtype="f4"), np.float32)
        for tex in planets: tex.release()
        vao.release()
        pg.release()
        self.assertTrue(np.isfinite(pixels).all())
        self.assertGreaterEqual(pixels.min(), 0.0)
        return pixels.reshape(216, 384, 3)

    def test_perspective_and_weather(self):
        # Freeze the orbit and remove moving companions. Between these two
        # frames only the giant's weather changes, so the motion mask gives
        # us its silhouette independently of ring transmission or albedo.
        y, x = np.mgrid[:216, :384]
        tangent = np.hypot(x-191.5, y-107.5)/240.0
        sine = tangent/np.sqrt(1.0+tangent*tangent)
        for scale in (0.75, 1.0, 1.25):
            opts = dict(cube=0, scale=scale, comet=0, companions=0, lens=0)
            shot = self.render(0.0, **opts)
            delta = np.abs(shot-self.render(36.0, **opts)).max(axis=-1)
            # Tangency to a unit sphere at camera distance 2.93 / scale.
            radius = scale/2.93
            self.assertLess(delta[sine > radius+0.008].max(), 1e-6)
            self.assertGreater((delta[sine < radius-0.008] > 1e-6).mean(), 0.97)
            if scale == 1.0:
                # Both amber and cool belts should survive pre-film lighting.
                red, _, blue = shot.transpose(2, 0, 1)
                lit = (sine < 0.30) & (red+blue > 0.25)
                self.assertGreater((red[lit] > 1.3*blue[lit]).mean(), 0.08)
                self.assertGreater((blue[lit] > 1.3*red[lit]).mean(), 0.08)
                # The dust veil should resolve differently at both ends
                # of the sample range without changing the planet's limb.
                for steps in (2,24):
                    with self.subTest(cloud_steps=steps):
                        delta=np.abs(self.render(0.0,cloud_steps=steps,**opts)-shot)
                        self.assertGreater(delta.max(),0.001)
                        self.assertLess(delta.mean(),0.01)
                        self.assertLess(delta[sine > radius+0.008].max(),1e-6)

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
