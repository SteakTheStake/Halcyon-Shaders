"""GL fixtures for off-screen material, water and ice reflection fallback."""
from pathlib import Path
import sys
import unittest

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl


class LocalReflectionChecks(unittest.TestCase):
    def setUp(self):
        self.ctx = gl.create_standalone_context(require=330)
        self.addCleanup(self.ctx.release)
        self.cells = np.zeros((64, 32, 64), dtype="u4")
        self.light = np.zeros((64, 32, 64, 4), dtype="f2")

    def manage(self, obj):
        self.addCleanup(obj.release)
        return obj

    def setup_trace(self, flood=0, steps=16):
        header = f"""#version 330 core
#define HN_LOCAL_REFLECTIONS 1
#define HN_FLOOD_GI {flood}
#define HN_REFLECT_STEPS {steps}
uniform vec3 cameraPosition;
uniform vec3 origin;
uniform vec3 ray;
uniform float rough;
out vec4 result;
"""
        body = expand(ROOT / "shaders/lib/local_reflection.glsl")
        code = header + body + """
void main() { result=hnLocalReflection(origin,normalize(ray),rough); }
"""
        pg = self.manage(self.ctx.program(vertex_shader=TRIANGLE, fragment_shader=code))
        vao = self.manage(self.ctx.vertex_array(pg, []))
        dst = self.manage(self.ctx.texture((1, 1), 4, dtype="f4"))
        fb = self.manage(self.ctx.framebuffer([dst]))
        blocks = self.manage(self.ctx.texture3d((64, 32, 64), 1, dtype="u4"))
        blocks.filter = (gl.NEAREST, gl.NEAREST)
        if flood:
            radiance = self.manage(self.ctx.texture3d((64, 32, 64), 4, dtype="f2"))
            pg["hnFloodMap"].value = 1

        def trace(origin=(0., 0., 0.), ray=(1., 0., 0.), rough=0.08):
            pg["cameraPosition"].value = (-2.5, 21.5, -0.5)
            pg["origin"].value = origin
            pg["ray"].value = ray
            pg["rough"].value = rough
            if flood:
                radiance.write(self.light.tobytes())
                radiance.use(1)
            blocks.write(self.cells.tobytes())
            blocks.use(0)
            fb.use()
            vao.render(vertices=3)
            result = np.frombuffer(dst.read(), "f4")
            self.assertTrue(np.isfinite(result).all())
            return result

        return trace

    def test_lamp_occlusion_and_removal(self):
        for steps in (9, 16):
            trace = self.setup_trace(steps=steps)
            self.cells[:] = 0
            np.testing.assert_array_equal(trace(), 0)
            self.cells[32, 16, 37] = 4
            np.testing.assert_allclose(trace(), [2.28, 1.07, .405, 1.0], atol=1e-5)
            self.cells[32, 16, 37] = 5
            np.testing.assert_allclose(trace(), [.21, 1.22, 1.64, 1.0], atol=1e-5)
            self.cells[32, 16, 35] = 3
            np.testing.assert_array_equal(trace(), [0, 0, 0, 1])
            self.cells[32, 16, 35] = 6
            np.testing.assert_array_equal(trace(), [0, 0, 0, 1])
            self.cells[32, 16, 35] = 150
            self.assertLess(trace()[0]/0.21, trace()[2]/1.64)
            self.cells[32, 16, 37] = 0
            np.testing.assert_array_equal(trace(), 0)

    def test_volume_limits_and_roughness(self):
        trace = self.setup_trace()
        self.cells[32, 16, 37] = 4
        self.assertLess(trace(rough=0.55)[3], trace()[3])
        np.testing.assert_array_equal(trace(rough=0.8), 0)
        np.testing.assert_array_equal(trace(origin=(-35., 0., 0.)), 0)
        np.testing.assert_array_equal(trace(origin=(5., 0., 0.)), 0)
        self.cells[32, 16, 33] = 3
        self.cells[35, 16, 35] = 5
        np.testing.assert_allclose(trace(ray=(1., 0., 1.)), [.21, 1.22, 1.64, 1.0], atol=1e-5)

    def test_flood_is_read_on_near_side(self):
        trace = self.setup_trace(flood=1)
        self.cells[32, 16, 35] = 3
        self.light[32, 16, 36, 0] = 10
        np.testing.assert_array_equal(trace(), [0, 0, 0, 1])
        self.light[32, 16, 34, 1] = 1
        np.testing.assert_allclose(trace(), [0, .29, 0, 1], atol=1e-5)


if __name__ == "__main__":
    unittest.main(verbosity=2)
