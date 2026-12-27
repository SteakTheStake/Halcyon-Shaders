"""Measure halation at a bright boundary in linear HDR, before exposure."""
from pathlib import Path
import re
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl
import numpy as np


class LensChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        ctx = cls.ctx = gl.create_standalone_context(require=430)
        cls.addClassCleanup(ctx.release)
        size = (256, 64)
        cls.hdr = ctx.texture(size, 3, dtype="f4")
        cls.hdr.repeat_x = cls.hdr.repeat_y = False
        cls.depth = ctx.texture(size, 1, np.ones(size, "f4").tobytes(), dtype="f4")
        cls.out = ctx.texture(size, 4, dtype="f4")
        cls.target = ctx.framebuffer([cls.out])
        for obj in (cls.hdr, cls.depth, cls.out, cls.target):
            cls.addClassCleanup(obj.release)
        cls.source = expand(ROOT / "shaders/program/lens.frag.glsl")
        cls.variants = {}

    def develop(self, right, *, left=0.02, stock=1, film=1, glare=0.12):
        key = stock, film, glare
        if key not in self.variants:
            # A sky-only depth buffer bypasses the atmospheric resolve.
            src = self.source.replace("gl_FragData[0]", "result")
            for name, value in zip(("STOCK", "FILM", "GLARE"), key):
                src = re.sub(rf"^#define HN_{name} \S+", f"#define HN_{name} {value}", src, flags=re.M)
            src = "#version 330 core\n#define HN_END 1\nlayout(location=0) out vec4 result;\n" + src
            pg = self.ctx.program(vertex_shader=TRIANGLE, fragment_shader=src)
            self.addClassCleanup(pg.release)
            pg["colortex0"].value = 0
            pg["depthtex0"].value = 1
            vao = self.ctx.vertex_array(pg, [])
            self.addClassCleanup(vao.release)
            self.variants[key] = vao

        pixels = np.full((64, 256, 3), left, "f4")
        pixels[:, 128:] = right
        self.hdr.write(pixels.tobytes())
        self.hdr.build_mipmaps()
        self.hdr.filter = (gl.LINEAR_MIPMAP_LINEAR, gl.LINEAR)
        self.hdr.use(0)
        self.depth.use(1)
        self.target.use()
        self.variants[key].render(vertices=3)
        rgb = np.frombuffer(self.out.read(), "f4").reshape(64, 256, 4)[:, :, :3]
        self.assertTrue(np.isfinite(rgb).all())
        self.assertGreaterEqual(rgb.min(), 0.0)
        return rgb[32]

    def test_film_bypass_and_uniform_light(self):
        for controls in ({"film": 0}, {"glare": 0.0}):
            row = self.develop(12.0, **controls)
            np.testing.assert_array_equal(row[:128], np.float32(0.02))
            np.testing.assert_array_equal(row[128:], 12.0)
        np.testing.assert_allclose(self.develop(6.0, left=6.0), 6.0, atol=2e-6)
        np.testing.assert_array_equal(self.develop(0.75)[:128], np.float32(0.02))

    def test_backlit_silhouette(self):
        neutral = self.develop(3.0, stock=0)
        for stock in (1, 2):
            row = self.develop(3.0, stock=stock)
            self.assertGreater(row[127, 0], neutral[127, 0] + 0.01)
            self.assertGreater(row[127, 1], row[127, 2])
            np.testing.assert_allclose(row[117], neutral[117], atol=2e-6)
            np.testing.assert_allclose(row[128:], neutral[128:], atol=2e-6)
        np.testing.assert_allclose(self.develop(3.0, stock=3), neutral, atol=2e-6)
        np.testing.assert_allclose(self.develop((0.0, 0.4, 4.0))[:128, 0], 0.02, atol=1e-6)
        print("Dark edge next to white light, neutral and color stock", neutral[127], row[127])

    def test_solar_knee(self):
        levels = [self.develop(v)[127] for v in (3.0, 9.0, 32.0, 256.0)]
        y = np.array(levels) @ np.array([0.2126, 0.7152, 0.0722])
        self.assertTrue((np.diff(y) > 0.0).all())
        self.assertLess(y[-1], 0.21)
        print("Shadow edge luminance at source levels 3, 9, 32 and 256", y)


if __name__ == "__main__":
    unittest.main(verbosity=2)
