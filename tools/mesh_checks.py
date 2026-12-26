"""Exercise the production open-water vertex displacement with GPU transform feedback."""
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import expand, gl
import numpy as np


class MeshChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.ctx = gl.create_standalone_context(require=330)
        cls.addClassCleanup(cls.ctx.release)
        target = cls.ctx.simple_framebuffer((1, 1))
        cls.addClassCleanup(target.release)
        target.use()

    def probe(self, points, *, grid=16, strength=2.0, mesh=135, rain=1.0,
              corner=False, diagnostics=False, eye=(-18.25, 64.25, -0.125)):
        vertices = np.asarray(points, dtype="f4")
        if diagnostics:
            body = """
    float weight;
    vec3 delta=hnWaterOffset(point.xyz, point.w, 1.0, slope, weight);
    displacement=vec3(hnWetCorner(point.xyz), weight, hnShoreCorner(point.xyz));
"""
        elif corner:
            body = "displacement=hnWaterOffset(point.xyz,point.w,1.0,slope);"
        else:
            body = f"displacement=hnMeshDisplacement(point.xy,point.z,{rain},point.w,slope);"
        source = f"""#version 330 core
#define HN_GRID {grid}
#define HN_WAVE_MESH {mesh}
#define HN_WAVE_STRENGTH {strength}
uniform vec3 cameraPosition;
{expand(ROOT / 'shaders/lib/water_mesh.glsl')}
in vec4 point;
out vec3 displacement;
out vec2 slope;
void main() {{
    {body}
}}
"""
        p = self.ctx.program(vertex_shader=source, varyings=["displacement", "slope"])
        buf = self.ctx.buffer(vertices.tobytes())
        output = self.ctx.buffer(reserve=len(vertices)*20)
        attrs = [(buf, "4f", "point")] if "point" in p else []
        vao = self.ctx.vertex_array(p, attrs)
        for obj in (p, buf, output, vao):
            self.addCleanup(obj.release)
        if corner or diagnostics:
            p["cameraPosition"].value = eye
            p["hnMap"].value = 2

        def evaluate():
            vao.transform(output, mode=gl.POINTS, vertices=len(vertices))
            result = np.frombuffer(output.read(), "f4").reshape(-1, 5)
            self.assertTrue(np.isfinite(result).all())
            return result

        return evaluate

    def test_steepest_swell(self):
        rng = np.random.default_rng(31)
        points = rng.uniform([-12, -12, 0, 0], [12, 12, 20, 1], (8192, 4))
        points[::2, 3] = 1.0
        # A power-of-two offset keeps both horizontal probes symmetric
        # without losing small differences to 32-bit phase rounding.
        step = 1.0/64.0
        dx, dz = np.eye(4)[:2]*step
        cases = np.vstack([points, points+dx, points-dx, points+dz, points-dz])
        v, xp, xn, zp, zn = np.split(self.probe(cases)(), 5)
        x = (xp[:, :3]-xn[:, :3])/(2*step) + [1, 0, 0]
        z = (zp[:, :3]-zn[:, :3])/(2*step) + [0, 0, 1]
        jacobian = x[:, 0]*z[:, 2]-x[:, 2]*z[:, 0]
        self.assertGreater(jacobian.min(), 0.60)
        for tangent in (x, z):
            observed = np.sum(v[:, 3:]*tangent[:, [0, 2]], axis=1)
            np.testing.assert_allclose(observed, tangent[:, 1], atol=0.00035)
        travel = np.linalg.norm(v[:, [0, 2]], axis=1)
        print(f"Extreme heave {v[:,1].min():.4f} to {v[:,1].max():.4f}, "
              f"orbit {travel.max():.4f}, minimum Jacobian {jacobian.min():.4f}")
        # The maximum drive yields a gain below 1.605. A crest may be
        # taller than its trough due to the asymmetric second harmonic.
        self.assertLess(travel.max(), 0.295)
        self.assertGreater(travel.max(), 0.08)
        self.assertLess(v[:, 1].max(), 1.56)
        self.assertGreater(v[:, 1].min(), -1.13)
        self.assertGreater(v[:, 1].max(), 1.0)
        self.assertLess(v[:, 1].min(), -0.70)

    def test_weather_and_drawn_triangles(self):
        # Sample actual one-block quads, including corners pinned against
        # dry banks. Both possible triangle diagonals must remain ordered.
        points = np.random.default_rng(17).uniform([-36,-36,0,1], [36,36,120,1], (4096,4))
        offsets = np.array([[0,0,0,0], [1,0,0,0], [1,1,0,0], [0,1,0,0]])
        quads = points[:, None, :] + offsets
        clear, rain = (self.probe(points, strength=1.0, mesh=100, rain=r)()[:,1]
                       for r in (0.0, 1.0))
        print(f"Natural clear heave {clear.min():.4f} to {clear.max():.4f}, "
              f"rain {rain.min():.4f} to {rain.max():.4f}")
        self.assertLess(abs(clear.mean()), 0.025)
        self.assertGreater(clear.std(), 0.24)
        self.assertGreater(rain.std(), 1.15*clear.std())
        quads[:, :, 3] = (np.arange(len(points))[:, None] >> np.arange(4)) & 1
        v = self.probe(quads.reshape(-1, 4))().reshape(-1, 4, 5)
        corners = offsets[None, :, :2] + v[:, :, [0,2]]
        a = np.roll(corners, -1, axis=1) - corners
        b = np.roll(corners, 1, axis=1) - corners
        area = a[:, :, 0]*b[:, :, 1] - a[:, :, 1]*b[:, :, 0]
        print(f"Minimum projected triangle area ratio {area.min():.4f}")
        self.assertGreater(area.min(), 0.5)

    def test_shared_corners_and_guards(self):
        field = np.zeros((64, 32, 64), dtype="u4")
        field[31:33, 16, 31:33] = 185
        tex = self.ctx.texture3d((64, 32, 64), 1, field.tobytes(), dtype="u4")
        self.addCleanup(tex.release)
        tex.use(2)
        # Same physical corner in four neighboring quads with roundoff,
        # followed by one sloped surface, one bottom and one dry edge.
        points = [(-0.75+x, 0.639, -0.875+z, 1.75)
                  for x in (-0.0001, 0.0001) for z in (-0.0001, 0.0001)]
        points += [(-0.75, y, -0.875, 1.75) for y in (0.51, -0.25)]
        points += [(0.25, 0.639, -0.875, 1.75)]
        evaluate = self.probe(points, corner=True)
        valid = evaluate()
        self.assertGreater(np.linalg.norm(valid[0, :3]), 0.01)
        np.testing.assert_array_equal(valid[1:4], np.tile(valid[0], (3, 1)))
        np.testing.assert_array_equal(valid[4:], 0.0)
        for grid in (0, 8, 256):
            np.testing.assert_array_equal(self.probe(points, corner=True, grid=grid)(), valid)
        for z in (31, 32):
            for x in (31, 32):
                for y, code in ((16, 0), (16, 3), (16, 180), (16, 192),
                                (17, 3), (17, 185), (18, 3), (18, 185), (14, 185)):
                    field[z, y, x] = code
                    tex.write(field.tobytes())
                    np.testing.assert_array_equal(evaluate(), 0.0)
                    field[z, y, x] = 185 if y == 16 else 0
        field[31:33, 14:16, 31:33] = 192
        tex.write(field.tobytes())
        np.testing.assert_array_equal(evaluate(), valid)

    def test_shore_and_swimmer_limits(self):
        field = np.zeros((64, 32, 64), dtype="u4")
        field[:, 16, :] = 184
        tex = self.ctx.texture3d((64, 32, 64), 1, field.tobytes(), dtype="u4")
        self.addCleanup(tex.release)
        tex.use(2)
        eye = (-12.0, 63.875, -16.0)
        samples = [(x, 0.014, 0, 3.2) for x in (0, 1, 2, 3, 4, 21, 26, 30)]
        draw = self.probe(samples, diagnostics=True, eye=eye)
        data = draw()
        np.testing.assert_array_equal(data[:, 2], 0)
        np.testing.assert_array_equal(data[:6, 0], 1)
        self.assertEqual(data[0, 1], 0)
        self.assertTrue(np.all(np.diff(data[:5, 1])>0))
        self.assertEqual(data[4, 1], 1)
        self.assertTrue(np.all(np.diff(data[5:, 1])<0))
        self.assertEqual(data[-1, 1], 0)
        # Validate one-block bed damping, direct rock, outer fringe,
        # submerged surfaces, foliage and unloaded cells separately.
        for y,z,x,code,expected in (
                (15,32,36,3,(0.13,0.13,0)), (15,32,36,192,(1,1,0)),
                (16,32,36,3,(0,0,1)), (16,31,35,6,(0,0,1)),
                (16,33,37,3,(1,1,0.55)), (16,30,34,6,(1,1,0.55)),
                (16,32,36,1,(0,0,0)), (16,32,36,0,(0,0,0))):
            original = field[z,y,x]
            field[z,y,x] = code
            tex.write(field.tobytes())
            np.testing.assert_allclose(draw()[4, :3], expected, atol=1.e-5)
            field[z,y,x] = original
        tex.write(field.tobytes())
        underground = self.probe(samples, diagnostics=True, eye=(-12, 32.875, -16))()
        np.testing.assert_array_equal(underground[:, 1], 0)

    def test_pinned_and_zero_strength(self):
        np.testing.assert_array_equal(self.probe([[1, 2, 3, 0]])(), 0.0)
        np.testing.assert_array_equal(self.probe([[1, 2, 3, 1]], strength=0.0)(), 0.0)


if __name__ == "__main__":
    unittest.main(verbosity=2)
