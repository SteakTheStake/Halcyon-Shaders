"""Check sprite coverage and pigment before lighting and alpha rejection."""
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl
import numpy as np


class BotanicalChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        ctx = gl.create_standalone_context(require=330)
        cls.addClassCleanup(ctx.release)
        source = """#version 330 core
uniform sampler2D gtexture;
uniform float reach, extent;
uniform int material;
in vec2 texcoord;
out vec4 result;
"""
        source += expand(ROOT / "shaders/lib/botanical.glsl") + """
void main() {
    vec2 uv=0.5+(texcoord-0.5)*extent/32.0;
    result=hnBotanical(material,uv,vec2(0.5),vec2(extent/64.0),
                      vec3(0.0,0.0,reach),texture(gtexture,uv));
}
"""
        cls.pg = ctx.program(vertex_shader=TRIANGLE, fragment_shader=source)
        cls.vao = ctx.vertex_array(cls.pg, [])
        cls.image = ctx.texture((32, 32), 4, dtype="f4")
        cls.image.filter = gl.NEAREST, gl.NEAREST
        cls.out = ctx.texture((256, 256), 4, dtype="f4")
        cls.target = ctx.framebuffer([cls.out])
        for item in (cls.pg, cls.vao, cls.image, cls.out, cls.target):
            cls.addClassCleanup(item.release)
        # Green stem and two petals surrounded by transparent magenta.
        cls.sprite = np.empty((32, 32, 4), "f4")
        cls.sprite[:] = (1, 0, 1, 1)
        tile = cls.sprite[8:24, 8:24]
        tile[:] = (1, 0, 1, 0)
        tile[1:10, 7] = (0, 1, 0, 1)
        tile[9:12, 4:11] = (1, 0.4, 0, 1)
        tile[8:13, 6:9] = (0.5, 0.8, 0, 1)
        tile[14, 13] = (0, 1, 0, 1)

    def render(self, kind=120, reach=2, extent=16, image=None):
        self.image.write((self.sprite if image is None else image).tobytes())
        self.image.use(0)
        self.pg["reach"].value = reach
        self.pg["extent"].value = extent
        self.pg["material"].value = kind
        self.target.use()
        self.vao.render(vertices=3)
        rgba = np.frombuffer(self.out.read(), "f4").reshape(256, 256, 4)
        self.assertTrue(np.isfinite(rgba).all())
        return rgba

    def test_subtexel_edges_and_coverage(self):
        ref = self.render(reach=20)[:, :, 3]
        for kind in (105, 117, 120, 130, 131, 132):
            rgba = self.render(kind)
            alpha = rgba[:, :, 3]
            self.assertTrue(np.isin(alpha, [0, 1]).all())
            self.assertAlmostEqual(alpha.sum()/ref.sum(), 1, delta=0.025)
            self.assertGreater(np.count_nonzero(alpha != ref), 80)
            self.assertFalse(rgba[alpha == 1, 2].any())
            self.assertGreater(alpha[216:248, 200:232].sum(), 220)

    def test_native_fallback(self):
        expected = self.render(reach=24)
        np.testing.assert_array_equal(self.render(reach=12), expected)
        for kind in (110, 121):
            np.testing.assert_array_equal(self.render(kind), expected)
        np.testing.assert_array_equal(self.render(extent=32), self.render(reach=24, extent=32))
        fractional = self.sprite.copy()
        fractional[:, :, 3] = 0.25
        np.testing.assert_array_equal(self.render(image=fractional), self.render(reach=24, image=fractional))


if __name__ == "__main__":
    unittest.main(verbosity=2)
