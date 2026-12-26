"""GPU controls for the XZ current solver, with synthetic shadow-map occupancy."""
from pathlib import Path
import re
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT/"out/qa-deps")]
from tools.study import TRIANGLE, expand, gl
import numpy as np


def flume(post=False):
    # Z rows, X columns. A one-cell border is mapped stone. The seven
    # water levels are measured in 64ths from the bottom of the voxel.
    cells = np.full((9, 13), 3, dtype="u4")
    level = np.array([57, 55, 46, 39, 32, 25, 18], dtype="u4")
    cells[1:-1, 1:-1] = 128 + level[:, None]
    if post:
        cells[4:6, 6] = 3
    return cells


class CurrentChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.ctx = gl.create_standalone_context(require=430)
        cls.addClassCleanup(cls.ctx.release)
        source = expand(ROOT/"shaders/program/current.comp.glsl")
        source = re.sub(r"#define HN_CURRENT \d+", "#define HN_CURRENT 2", source)
        cls.program = cls.ctx.compute_shader("#version 430 core\n" + source)
        cls.grid = cls.ctx.texture3d((64, 32, 64), 1, dtype="u4")
        cls.output = cls.ctx.texture3d((64, 32, 64), 4, dtype="f2")
        for resource in (cls.program, cls.grid, cls.output):
            cls.addClassCleanup(resource.release)
        cls.program["hnMap"].value = 2
        cls.program["hnStream"].value = 0

    def setUp(self):
        self.cells = np.zeros((64, 32, 64), dtype="u4")  # Z, Y, X

    def dispatch(self):
        self.grid.write(self.cells.tobytes())
        self.grid.use(2)
        self.output.bind_to_image(0, read=False, write=True)
        self.program.run(4, 4, 32)
        self.ctx.memory_barrier()
        field = np.frombuffer(self.output.read(), "f2").reshape(64, 32, 64, 4).astype("f4")
        self.assertTrue(np.isfinite(field).all())
        self.assertLessEqual(np.max(np.linalg.norm(field[..., :2], axis=-1)), 1.151)
        self.assertGreaterEqual(field[..., 2].min(), 0)
        self.assertLessEqual(field[..., 2].max(), 1)
        return field

    def patch(self, cells, z=12, x=10):
        window = np.s_[z:z+cells.shape[0], 16, x:x+cells.shape[1]]
        self.cells.fill(0)
        self.cells[window] = cells
        return self.dispatch()[window]

    def test_four_headings(self):
        base = self.patch(flume())
        self.assertTrue(np.all(base[1:7, 1:-1, 1] > 0))
        self.assertTrue(np.all(base[..., 0] == 0))
        self.assertTrue(np.all(base[7, :, 1] == 0))
        print("Downhill velocity at center", base[1:8, 6, 1].round(4))
        for turns in (1, 2, 3):
            with self.subTest(turns=turns):
                rotated = self.patch(np.rot90(flume(), turns))
                restored = np.rot90(rotated, -turns).copy()
                # Undo both the spatial permutation and the vector rotation.
                for _ in range(turns):
                    restored[..., :2] = np.stack((-restored[..., 1], restored[..., 0]), axis=-1)
                np.testing.assert_allclose(restored, base, atol=0.001)

    def test_post_then_removal(self):
        clear = self.patch(flume())
        post = self.patch(flume(post=True))
        self.assertEqual(post[3, 6, 1], 0)
        self.assertLess(post[3, 5, 0], -0.02)
        self.assertGreater(post[3, 7, 0], 0.02)
        self.assertGreater(post[4, 5, 1], clear[4, 5, 1])
        self.assertGreater(post[3, 6, 2], clear[3, 6, 2])
        self.assertTrue(np.all(post[4:6, 5, 0] <= 0))
        self.assertTrue(np.all(post[4:6, 7, 0] >= 0))
        np.testing.assert_array_equal(post[4:6, 6, :3], 0)
        # Use the same GPU output image, without clearing it between dispatches.
        np.testing.assert_array_equal(self.patch(flume()), clear)
        print("Diversion", post[3, [5, 7], 0], "alongside", clear[4, 5, 1], "to", post[4, 5, 1])

    def test_dam_and_uncaptured_gap(self):
        for barrier in (0, 3):
            with self.subTest(barrier=barrier):
                cells = flume()
                cells[4, :] = barrier
                # A separate shallow stream below the dam must have no
                # influence through solid or uncaptured cells.
                field = self.patch(cells)
                self.assertGreater(field[5, 6, 1], 0)
                np.testing.assert_array_equal(field[:5, :, :3], 0)
                cells[5:, :] = 0
                np.testing.assert_array_equal(self.patch(cells)[..., :3], 0)

    def test_longer_dam(self):
        for depth in range(1,7):
            cells=flume()
            cells[depth+1:, :]=3
            np.testing.assert_array_equal(self.patch(cells)[..., :3], 0)

    def test_stacked_layers_and_dry_replacement(self):
        upper = self.patch(flume())
        self.cells[12:21, 15, 10:23] = 128 + 57
        self.cells[12:21, 14, 10:23] = np.flipud(flume())
        field = self.dispatch()
        np.testing.assert_array_equal(field[12:21, 16, 10:23], upper)
        np.testing.assert_array_equal(field[:, 15, :, :3], 0)
        self.assertLess(field[15, 14, 16, 1], 0)
        self.cells.fill(0)
        self.cells[8:23, 10:19, 10:25] = 3
        dry = self.dispatch()
        np.testing.assert_array_equal(dry[..., :3], 0)
        np.testing.assert_array_equal(dry[..., 3], np.where(self.cells == 0, 0, -1))

    def test_falling_sheet_and_bubble_base(self):
        self.cells[32,16,32]=185
        self.cells[32,18,33]=192
        self.assertEqual(self.dispatch()[32,16,32,3],57)
        self.cells[32,17,33]=192
        self.cells[32,15,32]=6
        field=self.dispatch()
        self.assertEqual(field[32,16,32,3],57+64*(16+2))
        np.testing.assert_array_equal(field[32,16,32,:3],0)
        self.cells[32,15,32]=3
        self.cells[32,17,33]=0
        self.assertEqual(self.dispatch()[32,16,32,3],57)

    def test_tracer_limits(self):
        # Drive the real fragment sampler at a dry edge and across a corner.
        # The extra flags on the wet cells must not change the decoded level.
        shader = "#version 330 core\n#define HN_CURRENT 2\n"
        shader += expand(ROOT/"shaders/lib/current.glsl")
        shader += """
            layout(location=0) out vec4 answer;
            void main() {
                ivec3 cell=ivec3(1);
                int events;
                vec4 data=hnStreamCell(cell,events);
                vec2 delta=hnStreamTrace(cell,vec2(0.25),data.w,vec2(0.60));
                float impact=0.0;
                vec3 flow=hnStreamSample(cell,vec2(0.0,0.5),data,impact);
                answer=vec4(delta.x,flow.x,data.w,float(events));
            }
        """
        ctx=self.ctx
        program=ctx.program(vertex_shader=TRIANGLE,fragment_shader=shader)
        program["hnStreamMap"].value=3
        vao=ctx.vertex_array(program,[])
        result=ctx.simple_framebuffer((1,1),components=4,dtype="f4")
        texture=ctx.texture3d((3,3,3),4,dtype="f2")
        for obj in (program,vao,result,texture):
            self.addCleanup(obj.release)
        data=np.zeros((3,3,3,4),dtype="f2")
        data[1,1,1]=[0.6,0,0,64*31+64]
        data[0,1,1]=[0.6,0,0,64]
        def draw():
            texture.write(data.tobytes())
            texture.use(3)
            result.use()
            vao.render(vertices=3)
            return np.frombuffer(result.read(components=4,dtype="f4"),dtype="f4")
        for barrier in (0,-1,24):
            data[1,1,0,3]=barrier
            travel,cross,height,flags=draw()
            self.assertLess(travel,0.25)
            self.assertEqual(cross,0)
            self.assertEqual((height,flags),(64,31))
        data[1,1,0]=[0.6,0,0,64]
        self.assertLess(draw()[0],0.25)
        data[0,1,0]=[0.6,0,0,64]
        np.testing.assert_allclose(draw()[:2],0.6,atol=0.001)

    def test_tile_boundaries(self):
        # Shift the same scene over every local X and Z invocation index.
        # The inner reference fits within one 16x16 tile.
        cells = flume(post=True)
        inside = self.patch(cells, z=19, x=17)
        for offset in range(16):
            shifted = self.patch(cells, z=16+offset, x=31-offset)
            np.testing.assert_array_equal(shifted, inside)


if __name__ == "__main__":
    unittest.main(verbosity=2)
