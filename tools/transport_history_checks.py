"""Offscreen GL validation of depth, transport, ping-pong history and filtering."""

from pathlib import Path
import re
import sys
import unittest

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl


class PathScene:
    """A diffuse wall and a warm perpendicular return with real perspective."""

    def __init__(self, case, ctx, mode=3, n=96, reuse="both"):
        self.ctx, self.case, self.mode, self.n = ctx, case, mode, n
        self.reuse = reuse
        self.frame = 2
        self.inv = np.array([[1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 0, -1],
                             [0, 0, (0.01-10)/2, (0.01+10)/2]], "f4")
        self.projection = np.linalg.inv(self.inv)
        self.shift = (0., 0., 0.)
        self.water = 0
        self.programs = {}
        self.radiance = np.zeros((n, n, 3), "f4")
        self.materials = np.full((n, n, 4), 0.86, "f4")
        self.materials[:, :, 3] = 5/6
        self.distance = np.full((n, n), 4, "f4")
        self.depth = self.texture(n, 1)
        self.albedo = self.texture(n)
        self.lit = self.texture(n, 3)
        self.bounds = self.texture(n//4, 2)
        self.history = [[self.texture(n//2, dtype="f2") for _ in range(3 if mode==4 else 2)]
                        for _ in range(2)]
        self.index = 0
        self.resolved = [self.texture(n), self.texture(n)]
        self.working = [self.texture(n//2,dtype="f2") for _ in range(2)]
        self.targets = {}
        for tex in (self.history[0], self.history[1], [self.bounds], self.resolved,
                    [self.working[0]],[self.working[1]]):
            fb = self.manage(ctx.framebuffer(tex))
            fb.clear()
            self.targets[tex[0]] = fb

    def manage(self, obj):
        self.case.addCleanup(obj.release)
        return obj

    def texture(self, n, components=4, dtype="f4"):
        tex = self.manage(self.ctx.texture((n, n), components, dtype=dtype))
        tex.filter = (gl.NEAREST, gl.NEAREST)
        return tex

    def room(self):
        x = (np.arange(self.n)+0.5)*2/self.n-1
        mask = x > 1.5/4.
        self.distance[:, mask] = 1.5 / x[mask]
        self.materials[:, mask, 3] = 2/6
        self.radiance[:, mask, :] = [1.9, 0.22, 0.06]

    def upload(self):
        self.depth.write(((10.0-1.0/self.distance)/9.99).astype("f4").tobytes())
        self.lit.write(self.radiance.tobytes())
        self.albedo.write(self.materials.tobytes())
        self.render("bounds", [self.bounds])

    def render(self, stage, outputs, debug=0):
        if (stage, debug) not in self.programs:
            program = 'denoise' if stage.startswith('denoise_') else stage
            source = expand(ROOT / f"shaders/program/{program}.frag.glsl")
            for option, value in (("HN_TRACE_GI", self.mode), ("HN_DIAGNOSTIC", debug),
                                  ("HN_CONTACT_SHADOWS", 0), ("HN_INDIRECT_SAMPLES", 0),
                                  ("HN_MATERIAL_REFLECTIONS", 0)):
                source = re.sub(rf"^#define {option} \S+", f"#define {option} {value}", source, flags=re.M)
            if self.reuse in ("none", "spatial"):
                source = source.replace("if(hnValidStream(temporal))", "if(false)")
            if self.reuse in ("none", "temporal"):
                source = source.replace("if(hnValidStream(spatial))", "if(false)")
            header = "#version 330 core\n#define HN_OVERWORLD 1\n#define HN_"+stage.upper()+" 1\n"
            for i in range(len(outputs)):
                header += f"layout(location={i}) out vec4 target{i};\n"
                source = source.replace(f"gl_FragData[{i}]", f"target{i}")
            pg = self.manage(self.ctx.program(vertex_shader=TRIANGLE, fragment_shader=header+source))
            vao = self.manage(self.ctx.vertex_array(pg, []))
            self.programs[stage, debug] = (pg, vao)
        pg, vao = self.programs[stage, debug]
        identity = np.eye(4, dtype="f4")
        for name, matrix in dict(gbufferModelView=identity, gbufferModelViewInverse=identity,
                                 gbufferPreviousModelView=identity, gbufferProjectionInverse=self.inv,
                                 gbufferPreviousProjection=self.projection).items():
            if name in pg:
                pg[name].write(matrix.T.tobytes())
        for name, value in dict(frameCounter=self.frame, cameraPosition=self.shift,
                                isEyeInWater=self.water).items():
            if name in pg:
                pg[name].value = value
        textures = dict(depthtex1=self.depth, colortex0=self.lit, colortex5=self.albedo,
                        colortex11=self.bounds)
        for i, tex in enumerate(self.history[self.index]):
            textures["colortex"+str(i+12)] = tex
        textures['colortex1']=self.working[1 if stage=='denoise_4' else 0]
        for unit, (name, tex) in enumerate(textures.items()):
            if name in pg:
                tex.use(unit)
                pg[name].value = unit
        self.targets[outputs[0]].use()
        vao.render(vertices=3)

    @staticmethod
    def read(texture):
        return np.frombuffer(texture.read(), texture.dtype).reshape(
            texture.height, texture.width, texture.components).astype("f4")

    def trace(self):
        self.render("paths", self.history[1-self.index])
        self.index = 1-self.index
        self.frame += 1
        return self.read(self.history[self.index][0])

    def resolve(self, debug=10):
        if self.mode==4 and debug in (0,10):
            for i,spacing in enumerate((1,2,4)):
                self.render(f'denoise_{spacing}',[self.working[i%2]])
        self.render("resolve", self.resolved, debug)
        return self.read(self.resolved[0])[:, :, :3]


class PathChecks(unittest.TestCase):
    def setUp(self):
        self.ctx = gl.create_standalone_context(require=330)
        self.addCleanup(self.ctx.release)

    def test_linear_bounds(self):
        scene = PathScene(self, self.ctx, n=99)
        scene.distance[:4, :8] = 100
        scene.distance[1, 1] = 2.25
        scene.distance[3, 2] = 63
        scene.upload()
        bounds = scene.read(scene.bounds)
        np.testing.assert_allclose(bounds[0, 0], [2.25, 63], rtol=1e-4)
        self.assertGreater(bounds[0, 1, 0], bounds[0, 1, 1])
        np.testing.assert_allclose(bounds[1:, :], 4, rtol=1e-4)

    def test_rejection_and_reprojection(self):
        scene = PathScene(self, self.ctx)
        scene.upload()

        def expect(age, reason):
            raw = scene.trace()[16, 16, 3]
            self.assertEqual(int(raw), age)
            self.assertEqual(int((raw-age)*8), reason)

        expect(1, 3)
        expect(2, 0)
        scene.shift = (0.17, 0., 0.)
        expect(3, 0)
        scene.shift = (16., 0., 0.)
        expect(1, 1)
        scene.shift = (0., 0., 0.)
        scene.distance[:] = 3
        scene.upload()
        expect(1, 6)
        scene.materials[:, :, 0] = 0.02
        scene.upload()
        expect(1, 5)
        scene.materials[:, :, 3] = 1/6
        scene.upload()
        expect(1, 4)
        scene.frame += 3
        expect(1, 3)
        scene.projection[0, 0] *= 1.2
        expect(1, 1)
        scene.projection[0, 0] /= 1.2
        scene.water = 1
        np.testing.assert_array_equal(scene.trace(), 0)
        scene.water = 0
        expect(1, 3)
        scene.materials[:] = 0
        scene.upload()
        np.testing.assert_array_equal(scene.trace(), 0)

    def test_filter_preserves_pigment(self):
        scene = PathScene(self, self.ctx, mode=4)
        # Alternating texture colors under uniform incoming light. The
        # half-resolution receiver sees only one stripe in each pair.
        scene.materials[:, ::2, :3] = [0.01, 0.84, 0.0]
        scene.materials[:, 1::2, :3] = [0.85, 0.0, 0.73]
        scene.materials[:48, ::2, :3] = 1.0
        scene.materials[:48, 1::2, :3] = 0.0
        scene.upload()
        raw = scene.trace()
        expected = np.minimum(scene.materials[:, :, :3]**2, 0.94) * [0.38, 0.24, 0.16]
        raw[:, :, :3] = [0.38, 0.24, 0.16]
        scene.history[scene.index][0].write(raw.astype("f2").tobytes())
        np.testing.assert_allclose(scene.resolve(), expected, rtol=0.002)

    def test_filter_rejects_disconnected_surfaces(self):
        for change in ("plane", "normal"):
            with self.subTest(change=change):
                scene = PathScene(self, self.ctx, mode=4)
                if change == "plane":
                    scene.distance[:, 48:] = 4.08
                else:
                    scene.materials[:, 48:, 3] = 1/6
                scene.upload()
                raw = scene.trace()
                raw[:, :24, :3] = 0.25
                scene.history[scene.index][0].write(raw.astype("f2").tobytes())
                result = scene.resolve()
                np.testing.assert_allclose(result[:, :48], 0.25 * 0.86**2, rtol=0.002)
                np.testing.assert_array_equal(result[:, 48:], 0)

    def test_black_receivers_keep_incident_light_for_adjacent_white_pixels(self):
        scene = PathScene(self, self.ctx, mode=4)
        scene.room()
        scene.materials[:, 1:66:2, :3] = 0.0
        scene.upload()
        for _ in range(12):
            raw = scene.trace()
        # At exact 2:1 resolution every receiver sample hits a black texel.
        # Bright neighbors need the incident field even in that worst case.
        result = scene.resolve()
        self.assertGreater(raw[8:40, 18:30, 0].mean(), 0.01)
        self.assertGreater(result[16:80, 36:60:2, 0].mean(), 0.005)
        np.testing.assert_array_equal(result[:, 1:66:2], 0)

    def test_first_frame_behind_moving_slab(self):
        scene = PathScene(self, self.ctx, mode=4)
        scene.room()
        scene.distance[:, 24:48] = 3.0
        scene.upload()
        for _ in range(16):
            scene.trace()
        # Move the occluder right while retaining its face and pigment.
        scene.distance[:, 24:36] = 4.0
        scene.distance[:, 48:60] = 3.0
        scene.upload()
        clean = PathScene(self, self.ctx, mode=4)
        clean.room()
        clean.distance[:] = scene.distance
        clean.frame = scene.frame
        clean.upload()
        first, baseline = scene.trace(), clean.trace()
        for stripe in (slice(12, 18), slice(24, 30)):
            np.testing.assert_array_equal(first[:, stripe, :3], baseline[:, stripe, :3])
            np.testing.assert_array_equal(np.floor(first[:, stripe, 3]), 1)
            np.testing.assert_array_equal(np.floor(8*np.mod(first[:, stripe, 3], 1)), 6)
        np.testing.assert_array_equal(np.floor(first[:, 18:24, 3]), 16)
        self.assertTrue(np.isfinite(scene.resolve()).all())

    def test_reservoir_streams(self):
        estimates = {}
        for reuse in ("none", "temporal", "spatial", "both"):
            with self.subTest(reuse=reuse):
                scene = PathScene(self, self.ctx, mode=4, reuse=reuse)
                scene.room()
                scene.upload()
                signal = []
                for frame in range(224):
                    raw = scene.trace()
                    if frame >= 16:
                        # Compare reflected light with prior builds. Mode 4
                        # now defers its first reflectance until upsampling.
                        signal.append(raw[8:40, 12:32, 0].mean() * 0.86**2)
                estimates[reuse] = np.array(signal)
                stream = scene.read(scene.history[scene.index][2])
                self.assertTrue(np.isfinite(stream).all())
                self.assertTrue(((stream[:, :, :2] >= 0) & (stream[:, :, :2] < 1)).all())
                expected = {"none": 1, "temporal": 5, "spatial": 2, "both": 6}
                self.assertEqual(stream[16, 16, 3], expected[reuse])
                # Remove radiance without changing depth, albedo or camera.
                scene.radiance[:] = 0
                scene.upload()
                np.testing.assert_array_equal(scene.trace()[:, :, :3], 0)
                np.testing.assert_array_equal(scene.resolve(), 0)
        baseline = estimates["none"]
        self.assertGreater(baseline.mean(), 0.01)
        for name, signal in estimates.items():
            print(f"{name} red mean {signal.mean():.6f}, temporal SD {signal.std():.6f}")
            self.assertAlmostEqual(signal.mean()/baseline.mean(), 1.0, delta=0.05)
        self.assertLess(estimates["both"].std(), baseline.std())

    def test_warm_return_and_filter(self):
        for mode in (2, 3, 4):
            with self.subTest(mode=mode):
                scene = PathScene(self, self.ctx, mode, n=99)
                scene.radiance[:] = 1
                scene.upload()
                np.testing.assert_array_equal(scene.trace()[:, :, :3], 0)
                scene.radiance[:] = 0
                scene.room()
                scene.upload()
                for _ in range(20):
                    raw = scene.trace()
                self.assertTrue(np.isfinite(raw).all())
                filtered = scene.resolve()
                self.assertTrue(np.isfinite(filtered).all())
                red = filtered[25:72, 40:63, 0]
                self.assertGreater(red.mean(), 0.006)
                self.assertGreater(red.mean(), 5*filtered[25:72, 40:63, 1].mean())
                gain = 0.86**2 if mode == 4 else 1.0
                self.assertLess(red.var(), (raw[12:36, 20:31, 0]*gain).var())
                for debug in (13, 14, 15, 16):
                    view = scene.resolve(debug)
                    self.assertTrue(np.isfinite(view).all())
                    self.assertGreater(view.max(), 0)
                np.testing.assert_allclose(scene.resolve(0), scene.radiance+filtered, atol=0.0001)
                scene.distance[:] = 6
                scene.radiance[:] = 0
                scene.upload()
                np.testing.assert_array_equal(scene.trace()[:, :, :3], 0)
                np.testing.assert_array_equal(scene.resolve(), 0)


if __name__ == "__main__":
    unittest.main(verbosity=2)
