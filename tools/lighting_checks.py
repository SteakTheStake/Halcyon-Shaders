"""Run with python -B tools/lighting_checks.py using the GPU study dependencies.

Synthetic Overworld patches at the pack defaults. Read linear RGB before and
after fog. Visibility, light levels and the opaque bed are controlled inputs.
"""
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl
import numpy as np


SIZE = (64, 64)
FAR = 256.0
NEAR = 0.1
FLOOR = np.array([[1, 0, 0, 0], [0, 0, -1, 0], [0, 1, 0, 0], [0, 0, 0, 1]], 'f4')
WALL = np.eye(4, dtype='f4')
CLOSED = (0, 0)


def luma(rgb):
    return rgb @ [0.2126, 0.7152, 0.0722]


class LightingChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        ctx = gl.create_standalone_context(require=330)
        cls.addClassCleanup(ctx.release)
        print("Offscreen linear RGB on", ctx.info["GL_RENDERER"])
        body = expand(ROOT / "tools" / "probe.glsl")
        cls.program = ctx.program(vertex_shader=TRIANGLE, fragment_shader=body)
        cls.vao = ctx.vertex_array(cls.program, [])
        cls.target = ctx.framebuffer([ctx.texture(SIZE, 4, dtype='f4') for _ in range(2)])
        cls.target.use()
        cls.bed = ctx.texture(SIZE, 3, dtype='f4')
        cls.depth = ctx.texture(SIZE, 1, dtype='f4')
        cls.bed.use(0)
        cls.depth.use(1)
        p = cls.program
        p["colortex4"].value = 0
        p["depthtex1"].value = 1
        p["far"].value = FAR
        p["cameraPosition"].value = (0.35, 66.25, 0.31)
        p["frameTimeCounter"].value = 37.125
        a, b = 1 / FAR, 1 / NEAR
        inv = np.array([[0.5, 0, 0, 0], [0, 0.5, 0, 0], [0, 0, 0, -1],
                        [0, 0, (a-b)/2, (a+b)/2]], 'f4')
        p["gbufferProjectionInverse"].write(inv.T.tobytes())

    def sample(self, *, view=FLOOR, distance=4, sun=(0, 1, 0), light=(0, 1), visibility=1,
               rain=0, eye_sky=240, underwater=False, water=False, gap=1, bed=0.0,
               time=37.125, spatial=False):
        p = self.program
        p["gbufferModelView"].write(view.T.tobytes())
        p["gbufferModelViewInverse"].write(view.tobytes())
        p["sunPosition"].value = tuple(view[:3, :3] @ sun)
        p["light"].value = light
        p["visibility"].value = visibility
        p["rainStrength"].value = rain
        p["eyeBrightnessSmooth"].value = (0, eye_sky)
        p["isEyeInWater"].value = int(underwater)
        p["water"].value = water
        p["distanceToFace"].value = distance
        p["frameTimeCounter"].value = time
        if water:
            z = (1 / NEAR - 1 / (distance + gap)) / (1 / NEAR - 1 / FAR)
            self.depth.write(np.full(SIZE, z, 'f4'))
            self.bed.write(np.full((*SIZE, 3), bed, 'f4'))
        self.vao.render(vertices=3)
        result = []
        for target in self.target.color_attachments:
            rgb = np.frombuffer(target.read(), 'f4').reshape(-1, 4)[:, :3]
            self.assertTrue(np.isfinite(rgb).all() and rgb.min() >= 0, "Invalid radiance")
            result.append(rgb.copy() if spatial else rgb.mean(axis=0, dtype='f8'))
        return result

    def test_cave_stone(self):
        dark, _ = self.sample(light=CLOSED, eye_sky=0)
        night, _ = self.sample(light=CLOSED, eye_sky=0, sun=(0, -1, 0))
        lamp, _ = self.sample(light=(0.8, 0), eye_sky=0)
        print("Cave stone RGB, unlit and lamp", dark.round(5), lamp.round(5))
        np.testing.assert_allclose(dark, night, atol=1e-5)
        self.assertGreater(dark.min(), 0)
        self.assertLess(dark.max(), 3 * dark.min())
        self.assertGreater(luma(lamp), 3 * luma(dark))
        self.assertGreater(lamp[0], lamp[2])

    def test_direct_light(self):
        def direct(**kwargs):
            lit, _ = self.sample(**kwargs)
            shade, _ = self.sample(visibility=0, **kwargs)
            self.assertGreater(luma(shade), 0)
            return luma(lit - shade)

        noon = direct()
        cloud = direct(rain=0.5)
        rain = direct(rain=1)
        moon = direct(sun=(0, -1, 0))
        print("Direct stone Y, noon / half rain / storm / moon", np.round([noon, cloud, rain, moon], 5))
        self.assertGreater(noon, cloud)
        self.assertGreater(cloud, rain)
        self.assertGreaterEqual(rain, 0)
        self.assertGreater(moon, 0)
        self.assertLess(moon, 0.5 * noon)

    def test_ambient_separation(self):
        # The daylight beam crosses the same surface at fixed skylight.
        # Visibility changes direct light linearly. The sky remains present.
        shadow = self.sample(visibility=0)[0]
        lit = self.sample(visibility=1)[0]
        self.assertGreater(luma(lit), 3*luma(shadow))
        for fraction in (0.1, 0.25, 0.5, 0.8):
            value = self.sample(visibility=fraction)[0]
            np.testing.assert_allclose(value, shadow+fraction*(lit-shadow), atol=2e-6)
        facing = self.sample(view=WALL,sun=(0,0.4,1),visibility=0)[0]
        facing_away = self.sample(view=WALL,sun=(0,0.4,-1),visibility=0)[0]
        self.assertGreater(luma(facing),luma(facing_away))
        unlit = self.sample(view=WALL,sun=(0,0.4,1),light=CLOSED)[0]
        np.testing.assert_allclose(unlit,self.sample(view=WALL,sun=(0,0.4,-1),light=CLOSED)[0],atol=2e-6)

    def test_directional_sky_redistributes_ambient(self):
        # In full shade, swapping the key's azimuth must preserve the
        # mean of two opposed walls. Rain erases the directional contrast.
        def wall(sun, rain=0):
            return self.sample(view=WALL, sun=sun, visibility=0, rain=rain)[0]

        forward = (0, 0.6, 0.8)
        backward = (0, 0.6, -0.8)
        across = (0.8, 0.6, 0)
        np.testing.assert_allclose(0.5*(wall(forward)+wall(backward)), wall(across), atol=2e-6)
        np.testing.assert_allclose(wall(forward, 1), wall(backward, 1), atol=2e-6)
        self.assertGreater(luma(wall(forward)), luma(wall(across)))
        patches = [self.sample(light=(0, sky), visibility=0)[0] for sky in (0, 0.1, 0.5, 0.9, 1)]
        self.assertTrue(np.all(np.diff(patches, axis=0) > 0))

    def test_horizon(self):
        # Keep the wall facing the rising sun through the light-direction swap.
        def wall(y):
            return self.sample(view=WALL, sun=(0, y, 1))[0]

        values = [luma(wall(y)) for y in np.linspace(-0.04, 0.04, 41)]
        jump = np.abs(np.diff(values)).max()
        before, after = wall(-1e-5), wall(1e-5)
        print(f"Horizon stone Y, max step at 0.002 increments {jump:.6f}, "
              f"change across zero {luma(after - before):.6f}")
        self.assertLess(jump, 0.1 * np.mean(values))
        np.testing.assert_allclose(after, before, rtol=0.01, atol=1e-5)

    def test_water(self):
        for name, view, sun in [("Pool", FLOOR, (0, 1, 0)), ("Waterfall", WALL, (0, 1, 1))]:
            with self.subTest(surface=name):
                # A black bed isolates light contributed by the liquid itself.
                def water(**kwargs):
                    rgb, _ = self.sample(water=True, view=view, sun=sun, **kwargs)
                    return luma(rgb)

                lit = water()
                shade = water(visibility=0)
                cave = water(light=CLOSED, eye_sky=0)
                lamp = water(light=(0.8, 0), eye_sky=0)
                print(name, "Y, sun / shade / cave / lamp", np.round([lit, shade, cave, lamp], 5))
                self.assertGreater(lit, shade)
                self.assertLess(cave, 0.1 * shade)
                self.assertGreater(lamp, cave)

    def test_receiver(self):
        # Moving underwater patterns must respond to sun visibility alone.
        def change(**kw):
            a,_=self.sample(spatial=True,time=2.0,**kw)
            b,_=self.sample(spatial=True,time=2.8,**kw)
            return np.mean(np.abs(luma(a)-luma(b)))
        lit=change(underwater=True)
        print("Underwater receiver time delta", round(lit,5))
        self.assertGreater(lit,0.01)
        self.assertAlmostEqual(change(underwater=True,visibility=0),0.0)
        self.assertAlmostEqual(change(underwater=True,sun=(0,-1,0)),0.0)
        self.assertAlmostEqual(change(underwater=False),0.0)

    def test_fall_detail(self):
        def sheet(t):
            return luma(self.sample(spatial=True,water=True,view=WALL,time=t)[0])
        a,b=sheet(2.0),sheet(2.65)
        self.assertGreater(a.std(),0.01)
        self.assertGreater(np.mean(np.abs(a-b)),0.01)

    def test_water_transmission(self):
        contrast = []
        for gap in (1, 3, 8):
            # Subtract the dark bed to isolate transmission from reflected light.
            bright, _ = self.sample(water=True, visibility=0, gap=gap, bed=1)
            dark, _ = self.sample(water=True, visibility=0, gap=gap)
            contrast.append(bright - dark)
        print("Transmitted RGB contrast at 1 / 3 / 8 blocks", np.round(contrast, 4))
        self.assertTrue(np.all(np.diff(contrast, axis=0) < 0))
        self.assertGreater(luma(contrast[0]), 0.3)
        self.assertGreater(contrast[1][2], contrast[1][0])

    def test_cave_fog(self):
        # Test both the transition to full fog and its endpoint inside the clip plane.
        for distance, underwater in [(64, False), (0.95 * FAR, False), (0.99 * FAR, False), (32, True)]:
            with self.subTest(distance=distance, underwater=underwater):
                def fog(eye_sky, sun=(0, 1, 0)):
                    _, color = self.sample(view=WALL, distance=distance, light=CLOSED,
                                           underwater=underwater, eye_sky=eye_sky, sun=sun)
                    return luma(color)

                dark, open_air = fog(0), fog(240)
                print(f"Fogged wall Y at {distance} blocks, underwater={underwater}, "
                      f"closed / exposed {dark:.5f} / {open_air:.5f}")
                self.assertLess(dark, 0.25 * open_air)
                self.assertAlmostEqual(dark, fog(0, sun=(0, -1, 0)), delta=0.1 * dark + 1e-5)


if __name__ == "__main__":
    unittest.main(verbosity=2)
