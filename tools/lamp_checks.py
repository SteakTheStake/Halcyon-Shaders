"""Render packed emitter bins and six axial wall apertures in linear RGB."""
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl
import numpy as np


class LampChecks(unittest.TestCase):
    def setUp(self):
        ctx = gl.create_standalone_context(require=330)
        self.addCleanup(ctx.release)
        source = """#version 330 core
uniform vec3 cameraPosition;
uniform bool edgeProbe;
#define HN_SHADOW_SAMPLES 9
out vec4 color;
""" + expand(ROOT / 'shaders/lib/local_light.glsl') + """
void main() {
    if (edgeProbe) {
        // The shadow boundary of x=1 at z=3 projects to x=1.5 at
        // z=5.5 and x=1.1 at z=3.5. Keep the blocker fixed in space.
        float dx=(gl_FragCoord.y-8.0)*0.03;
        vec3 farSide=vec3(1.5+dx,0.5,5.5);
        vec3 nearSide=vec3(1.1+dx,0.5,3.5);
        color=vec4(hnLampVisibility(farSide,vec3(0.5),0.26),
                   hnLampVisibility(farSide,vec3(0.5),0.072),
                   hnLampVisibility(nearSide,vec3(0.5),0.26),
                   hnLampVisibility(farSide,vec3(0.5)));
        return;
    }
    int side = int(gl_FragCoord.x);
    vec3 axis = vec3(0.0);
    axis[side / 2] = side % 2 == 0 ? -1.0 : 1.0;
    vec3 origin = vec3(0.5) + axis * 5.0;
    float level = floor(gl_FragCoord.y) / 15.0;
    vec3 result = hnLocalBlockLight(origin-fract(cameraPosition),-axis,level,vec3(level));
    color = vec4(result,float(hnLampRay(origin,vec3(0.5))));
}
"""
        self.pg = ctx.program(vertex_shader=TRIANGLE, fragment_shader=source)
        self.vao = ctx.vertex_array(self.pg, [])
        self.fb = ctx.simple_framebuffer((6, 16), components=4, dtype='f4')
        self.occupancy = np.zeros((64, 32, 64), dtype=np.uint32)
        self.bins = np.zeros((8, 4, 8), dtype=np.uint32)
        self.cells = ctx.texture3d((64, 32, 64), 1, dtype='u4')
        self.emitters = ctx.texture3d((8, 4, 8), 1, dtype='u4')
        for obj in (self.pg, self.vao, self.fb, self.cells, self.emitters):
            self.addCleanup(obj.release)
        self.pg['hnMap'].value = 1
        self.pg['hnEmitterMap'].value = 2
        self.pg['cameraPosition'].value = (0.0, 0.0, 0.0)
        self.occupancy[32, 16, 32] = 4
        self.bins[4, 2, 4] = 2048

    def draw(self):
        self.cells.write(self.occupancy.tobytes())
        self.emitters.write(self.bins.tobytes())
        self.cells.use(1)
        self.emitters.use(2)
        self.fb.use()
        self.vao.render(vertices=3)
        result = np.frombuffer(self.fb.read(components=4, dtype="f4"), 'f4').reshape(16, 6, 4)
        self.assertTrue(np.isfinite(result).all())
        return result

    def test_six_apertures(self):
        open_air = self.draw()
        np.testing.assert_array_equal(open_air[0, :, :3], 0)
        self.assertTrue(np.all(np.diff(open_air[:4, :, 0], axis=0) > 0))
        self.assertGreater(open_air[3, :, 0].min(), 0.30)
        self.occupancy[30:35, 14:19, 30:35] = 3
        self.occupancy[31:34, 15:18, 31:34] = 0
        self.occupancy[32, 16, 32] = 4
        np.testing.assert_array_equal(self.draw(), 0)
        for index in range(6):
            at = [32, 16, 32]
            at[2-index//2] += 2 if index % 2 else -2
            self.occupancy[tuple(at)] = 0
            opened = self.draw()
            np.testing.assert_allclose(opened[:, index], open_air[:, index])
            np.testing.assert_array_equal(np.delete(opened, index, axis=1), 0)
            self.occupancy[tuple(at)] = 3

    def test_penumbra_follows_emitter_and_separation(self):
        self.occupancy[34, 16, 33:] = 3
        self.pg["edgeProbe"].value = True
        edge = self.draw()[:, 0]
        np.testing.assert_allclose(edge[:, 0], edge[:, 3])
        self.assertTrue(np.all(np.diff(edge, axis=0) <= 0))
        np.testing.assert_array_equal(edge[0], 1)
        np.testing.assert_array_equal(edge[-1], 0)
        width = ((edge > 0) & (edge < 1)).sum(axis=0)
        self.assertGreater(width[0], width[1])
        self.assertGreater(width[0], width[2])
        self.assertGreater(width[1], 0)

    def test_packed_color_and_stale_bin(self):
        self.pg['cameraPosition'].value = (-1.75, 0.70, -4.25)
        self.bins[4, 2, 4] = 2048 + 512 + 6 + 64*3
        self.occupancy[32, 16, 32] = 5
        rgb = self.draw()[15, :, :3]
        self.assertTrue(np.all(rgb[:, 2] > 6 * rgb[:, 0]))
        self.occupancy[32, 16, 32] = 3
        stale = self.draw()
        np.testing.assert_array_equal(stale[15, :, :3], 1)
        np.testing.assert_array_equal(stale[:, :, 3], 0)


if __name__ == "__main__":
    unittest.main(verbosity=2)
