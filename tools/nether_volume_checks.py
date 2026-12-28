"""Drive the Nether compute chain with explicit material IDs and blockers."""
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
import numpy as np
import build
from tools.study import gl, expand


class NetherVolume(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        ctx = cls.ctx = gl.create_standalone_context(require=430)
        cls.addClassCleanup(ctx.release)
        cls.cells = ctx.texture3d((64, 32, 64), 1, dtype="u4")
        cls.cells.filter = (gl.NEAREST, gl.NEAREST)
        cls.cells.use(0)
        cls.addClassCleanup(cls.cells.release)
        cls.field = [ctx.texture3d((64, 32, 64), 4, dtype="f2") for _ in range(2)]
        for unit, image in enumerate(cls.field):
            image.bind_to_image(unit)
            cls.addClassCleanup(image.release)
        files = dict(build.programs())
        cls.passes = []
        for step in range(9):
            key = f"shaders/world-1/deferred{step or ''}.csh"
            src = expand(ROOT / key, {key: files[key].decode()})
            # This ModernGL build ignores uniform writes for image3D. Bind
            # the two units explicitly, as Iris does via its image manager.
            for unit, name in enumerate(("hnFloodA", "hnFloodB")):
                src = src.replace("layout(rgba16f) writeonly uniform image3D " + name,
                                  f"layout(rgba16f,binding={unit}) writeonly uniform image3D " + name)
                src = src.replace("layout(rgba16f) readonly uniform image3D " + name,
                                  f"layout(rgba16f,binding={unit}) readonly uniform image3D " + name)
            pg = ctx.compute_shader(src.replace("430 compatibility", "430 core"))
            if not step:
                pg["hnMap"].value = 0
            cls.passes.append(pg)
            cls.addClassCleanup(pg.release)

    def render(self, cells, eye=(0, 0, 0), time=0):
        self.cells.write(cells.tobytes())
        self.passes[0]["frameTimeCounter"].value = time
        self.passes[0]["cameraPosition"].value = eye
        for program in self.passes:
            program.run(16, 8, 16)
            self.ctx.memory_barrier()
        field = np.frombuffer(self.field[0].read(), "f2").reshape(64, 32, 64, 4)
        self.assertTrue(np.isfinite(field).all())
        return field[:, :, :, :3].astype("f4")

    def test_sources_and_removal(self):
        cells = np.zeros((64, 32, 64), "u4")
        for kind, channel in ((102, 0), (104, 0), (108, 2), (113, 0), (122, 0),
                              (123, 0), (184, 2), (185, 2), (186, 0)):
            with self.subTest(kind=kind):
                cells[32, 16, 32] = kind
                result = self.render(cells)
                ray = result[32, 16, 32:42]
                self.assertEqual(np.argmax(ray[1]), channel)
                self.assertTrue(np.all(np.diff(ray[:, channel]) < 0))
                self.assertEqual(ray[-1].max(), 0)
                self.assertLessEqual(result.max(), ray[0].max())
        self.assertEqual(self.render(cells * 0).max(), 0)

    def test_lake_and_wall(self):
        cells = np.zeros((64, 32, 64), "u4")
        cells[32, 12, 32] = 102
        lone = self.render(cells)
        cells[26:39, 12, 26:39] = 102
        lake = self.render(cells)
        self.assertGreater(lake[32, 16, 32, 0], 1.4 * lone[32, 16, 32, 0])
        cells[:, 14, :] = 1
        hidden = self.render(cells)
        self.assertEqual(hidden[:, 14:, :].max(), 0)
        cells[32, 14, 32] = 0
        opening = self.render(cells)
        self.assertGreater(opening[32, 16, 32, 0], 0.05)
        self.assertLess(opening[32, 16, 32, 0], lake[32, 16, 32, 0])

    def test_world_anchor_and_drift(self):
        cells = np.zeros((64, 32, 64), "u4")
        cells[32, 16, 32] = 102
        base = self.render(cells)
        shift = self.render(np.roll(cells, -1, axis=2), eye=(1.2, 0, 0))
        np.testing.assert_array_equal(base, np.roll(shift, 1, axis=2))
        later = self.render(cells, time=0.85)
        self.assertGreater(np.abs(later-base).max(), .04)
        self.assertLess(np.abs(later-base).max(), .52)


if __name__ == "__main__":
    unittest.main(verbosity=2)
