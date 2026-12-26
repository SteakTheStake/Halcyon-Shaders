"""Exercise the actual reflection trace with synthetic projected geometry."""
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl
import numpy as np


class ReflectionChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.ctx = gl.create_standalone_context(require=330)
        cls.addClassCleanup(cls.ctx.release)

    def setUp(self):
        # A dark green wall six blocks away. Move a reflected ray in
        # subpixel increments across the wall, holding its projected X.
        self.depth = np.full((128, 128), 6, "f4")
        self.wall = np.full((128, 128, 3), (0, 0.75, 0.30), "f4")

    def scan(self, steps=16, filtering=gl.LINEAR):
        src = "#version 330 core\n#define HN_REFLECT_STEPS %d\n" % steps + """
uniform sampler2D depthtex1, source;
uniform mat4 gbufferModelView, gbufferProjectionInverse;
in vec2 texcoord;
out vec4 sampleRGB;
""" + expand(ROOT / "shaders/lib/reflection.glsl") + """
void main() {
    float x=texcoord.x*2.0-1.0;
    sampleRGB=hnTrace(source,vec3(2.0*x,-0.42,-2.0),normalize(vec3(x,0.42,-1.0)));
}
"""
        pg = self.ctx.program(vertex_shader=TRIANGLE, fragment_shader=src)
        vao = self.ctx.vertex_array(pg, [])
        dst = self.ctx.texture((2048, 1), 4, dtype='f4')
        fb = self.ctx.framebuffer([dst])
        # Perspective near 0.1, far 128. A depth of 128 maps to sky.
        a, b = 10, 1/128
        inv = np.array([[1,0,0,0], [0,1,0,0], [0,0,0,-1], [0,0,(b-a)/2,(b+a)/2]], 'f4')
        pg['gbufferProjectionInverse'].write(inv.T.tobytes())
        pg['gbufferModelView'].write(np.eye(4, dtype='f4').tobytes())
        encoded = (a - 1/self.depth)/(a-b)
        for i, (name, data, channels) in enumerate([('source', self.wall, 3), ('depthtex1', encoded, 1)]):
            tex = self.ctx.texture((128,128), channels, data.tobytes(), dtype='f4')
            tex.filter = (filtering, filtering) if i == 0 else (gl.NEAREST, gl.NEAREST)
            tex.use(i)
            self.addCleanup(tex.release)
            pg[name].value = i
        for obj in (pg, vao, dst, fb):
            self.addCleanup(obj.release)
        fb.use()
        vao.render(vertices=3)
        result = np.frombuffer(dst.read(), "f4").reshape(-1,4)
        self.assertTrue(np.isfinite(result).all())
        return result

    def test_foreground_silhouette(self):
        # The red foreground touches the hit texel's filter footprint.
        # It cannot be reflected because the ray starts behind it.
        self.depth[:, :64] = 1.5
        self.wall[:, :64] = (8, 0, 0)
        hits = self.scan()
        print("Peak stray red contribution", np.max(hits[:,0]*hits[:,3]))
        self.assertLess(np.max(hits[:,0]*hits[:,3]), 1e-5)
        self.assertEqual(np.max(hits[:1024,3]), 0)
        self.assertGreater(hits[1024,3], 0.1)
        self.assertLess(hits[1024,3], 0.9)
        self.assertAlmostEqual(hits[1040,3], 1.0, places=5)
        np.testing.assert_allclose(hits, self.scan(filtering=gl.NEAREST), atol=1e-5)

    def test_missed_ledge(self):
        # Ray crosses y=0 at depth 3. The visible ledge starts at y=0
        # but is nearer than that, so the ray passes underneath.
        self.depth[:64,:] = 128
        self.depth[64:,:] = 2.73
        hits = self.scan()
        print("Peak false ledge confidence", hits[:,3].max())
        self.assertEqual(hits[:,3].max(), 0)

    def test_viewport_fade_and_presets(self):
        for steps in (6,9,12,16,24):
            hits = self.scan(steps)
            np.testing.assert_allclose(hits[1024], (0,0.75,0.3,1.0), atol=1e-5)
            self.assertEqual(hits[0,3], 0)
            self.assertEqual(hits[-1,3], 0)
            self.assertTrue(np.all(np.diff(hits[:256,3]) >= -1e-5))
            self.assertTrue(np.all(np.diff(hits[-256:,3]) <= 1e-5))


if __name__ == '__main__':
    unittest.main(verbosity=2)
