"""Exercise the five-stage solid pipeline with a log on controlled supports."""
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
import build
from tools.study import expand, gl
from tools.terrain_mesh_checks import HEADER, VERTEX
from tools.surface_fixture import foundry_texture
import numpy as np

TURF_VERTEX = VERTEX.replace('    material=blockID;', """
    if (blockID == 135 || blockID == 136) {
        relativePos=vec3(q.x-1.0,-0.5,planeZ-q.y);
        faceNormal=vec3(0,1,0);
    }
    material=blockID;""")

FRAG = HEADER + """
flat in int material;
in vec3 relativePos;
layout(location=0) out vec4 samplePoint;
void main() {
    samplePoint = vec4(relativePos, float(material));
}
"""


class RootMesh(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        ctx = cls.ctx = gl.create_standalone_context(require=430)
        cls.addClassCleanup(ctx.release)
        files = dict(build.programs())

        def stage(ext):
            key = 'shaders/world0/gbuffers_terrain_solid.' + ext
            return expand(ROOT / key, {key: files[key].decode()}).replace('430 compatibility','430 core')

        cls.program = pg = ctx.program(
            vertex_shader=TURF_VERTEX, geometry_shader=stage('gsh'), fragment_shader=FRAG,
            tess_control_shader=stage('tcs'), tess_evaluation_shader=stage('tes'))
        cls.vao = ctx.vertex_array(pg, [])
        cls.soil = ctx.texture3d((64, 32, 64), 1, dtype='u4')
        sprite = ctx.texture((16, 16), 4, bytes([120, 100, 80, 255])*256)
        foundry = foundry_texture(ctx)
        cls.target = ctx.texture((640, 384), 4, dtype='f4')
        cls.depth = ctx.depth_renderbuffer(cls.target.size)
        cls.fb = ctx.framebuffer([cls.target], cls.depth)
        for obj in (pg, cls.vao, cls.soil, sprite, foundry, cls.target, cls.depth, cls.fb):
            cls.addClassCleanup(obj.release)
        for index, (name, tex) in enumerate((('gtexture', sprite), ('hnFoundry', foundry), ('hnSoilMap', cls.soil))):
            if name in pg:
                pg[name].value = index
                tex.use(index)
        ctx.patch_vertices = 3
        ctx.enable(gl.DEPTH_TEST | gl.CULL_FACE)
        pg['gbufferModelView'].write(np.eye(4, dtype='f4').tobytes())
        pg['cameraPosition'].value = (0., 0.5, 0.)
        pg['model'].value = (1., 0.)

    def render(self, bed=135, kind=115, z=-2, neighbor=135, time=0):
        # Looking down the Z axis and slightly above the ground.
        proj = np.array([[.64, 0, 0, 0], [0, 1.55, -.50, .35+.50*z],
                         [0, 0, -.30, .30*z], [0, 0, 0, 1]], dtype='f4')
        pg = self.program
        pg['gbufferProjection'].write(proj.T.copy().tobytes())
        pg['blockID'].value = kind
        pg['planeZ'].value = z
        pg['frameTimeCounter'].value = time
        grid = np.zeros((64, 32, 64), 'u4')
        grid[:, 15, :] = neighbor << 24
        grid[31+z, 15, 31] = bed << 24
        if kind not in (135, 136):
            grid[31+z, 16, 31] = kind << 24
        self.soil.write(grid.tobytes())
        self.fb.use()
        self.fb.clear()
        self.vao.render(mode=gl.PATCHES, vertices=6)
        values = np.frombuffer(self.target.read(), 'f4').reshape(-1, 4)
        self.assertTrue(np.isfinite(values).all())
        return values

    def test_above_grade(self):
        frame = self.render()
        for kind in (190, 191):
            points = frame[frame[:, 3] == kind, :3]
            self.assertGreater(len(points), 80)
            self.assertGreater(points[:, 1].max(), -.44)
            self.assertGreater(np.ptp(points[:, 2]), .10)
        self.assertGreater(frame[frame[:, 3] == 190, 2].max(), -1.5)
        self.assertFalse(np.array_equal(frame, self.render(time=.7)))

    def test_turf_tufts_without_a_tree(self):
        turf = self.render(kind=135)
        stems = turf[turf[:, 3] == 191]
        self.assertGreater(len(stems), 12)
        self.assertGreater(stems[:, 1].max(), -.465)
        self.assertFalse((turf[:, 3] == 190).any())
        for case in (dict(kind=135, z=-8), dict(kind=136, bed=136), dict(kind=135, bed=110)):
            with self.subTest(**case):
                self.assertFalse((self.render(**case)[:, 3] >= 190).any())

    def test_material_and_distance(self):
        for options in (dict(bed=110), dict(kind=144), dict(z=-9), dict(neighbor=0)):
            with self.subTest(**options):
                frame = self.render(**options)
                self.assertTrue((frame[:, 3] == options.get('kind', 115)).any())
                self.assertFalse((frame[:, 3] >= 190).any())
        frame = self.render(bed=136, neighbor=136)
        self.assertTrue((frame[:, 3] == 190).any())
        self.assertFalse((frame[:, 3] == 191).any())


if __name__ == '__main__':
    unittest.main()
