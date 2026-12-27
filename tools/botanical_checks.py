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
        cls.programs = {}
        for caster in (False, True):
            shader = source.replace("#version 330 core", "#version 330 core\n#define HN_BOTANICAL_CASTER") if caster else source
            pg = ctx.program(vertex_shader=TRIANGLE, fragment_shader=shader)
            vao = ctx.vertex_array(pg, [])
            cls.programs[caster] = pg, vao
            cls.addClassCleanup(pg.release)
            cls.addClassCleanup(vao.release)
        cls.image = ctx.texture((32, 32), 4, dtype="f4")
        cls.image.filter = gl.NEAREST, gl.NEAREST
        cls.out = ctx.texture((256, 256), 4, dtype="f4")
        cls.target = ctx.framebuffer([cls.out])
        for item in (cls.image, cls.out, cls.target):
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

    def render(self, kind=120, reach=2, extent=16, image=None, caster=False):
        pg, vao = self.programs[caster]
        self.image.write((self.sprite if image is None else image).tobytes())
        self.image.use(0)
        pg["reach"].value = reach
        pg["extent"].value = extent
        pg["material"].value = kind
        self.target.use()
        vao.render(vertices=3)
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

    def test_one_texel_gaps_and_caster(self):
        # Stems are a single source texel wide. Preserve the light between
        # them through the 4 to 12 block transition and in both passes.
        image = self.sprite.copy()
        tile = image[8:24, 8:24]
        tile[:] = (1, 0, 1, 0)
        tile[:, [6, 8]] = (0, 1, 0, 1)
        for kind in (105, 120, 130, 131):
            for reach in (2., 8., 11.5):
                with self.subTest(kind=kind, reach=reach):
                    view = self.render(kind, reach, image=image)
                    shadow = self.render(kind, reach, image=image, caster=True)
                    np.testing.assert_array_equal(shadow[:, :, 3], view[:, :, 3])
                    self.assertFalse(view[:, 114:126, 3].any())
                    self.assertTrue(view[:, 98:110, 3].all())
                    self.assertTrue(view[:, 130:142, 3].all())
                    self.assertLessEqual(np.max(abs(view[:, :, 3].sum(axis=1)-32)), 1)
                    if kind in (130, 131):
                        np.testing.assert_array_equal(view[0], view[-1])

    def test_shaped_tips_and_lobed_margins(self):
        # Top of a short row of blades. Compare silhouettes rather than
        # counting colors to ensure the taper reaches the shadow map too.
        sprite = self.sprite.copy()
        tile = sprite[8:24, 8:24]
        tile[:] = (1, 0, 1, 0)
        tile[4:12, 3:13] = (.77, .23, .04, 1.)
        for kind in (105, 117, 120):
            mask = self.render(kind, image=sprite)[:, :, 3]
            caster = self.render(kind, image=sprite, caster=True)[:, :, 3]
            np.testing.assert_array_equal(caster, mask)
            tops = np.argmax(mask[:, 64:192], axis=0)
            self.assertGreater(np.ptp(tops), 6 if kind == 105 else 3)
            self.assertTrue(mask[80:176, 64:192].all())
            self.assertFalse(mask[:56].any())

    def test_flower_boundaries_and_unmarked_petals(self):
        # A sharp pollen-to-petal boundary should not turn into a band of
        # a third color. A blank petal must not acquire painted radial ribs.
        image = self.sprite.copy()
        tile = image[8:24, 8:24]
        tile[:, :8] = (1, 0, 0, 1)
        tile[:, 8:] = (0, 1, 0, 1)
        for kind in (105, 117, 120):
            near = self.render(kind, image=image)
            red = near[:, :, 0]
            self.assertLessEqual(np.count_nonzero((red > .05) & (red < .95), axis=1).max(), 4)
            self.assertLess(np.ptp(red[:, :124]), 1.e-5)
            self.assertLess(np.ptp(red[:, 132:]), 1.e-5)
            np.testing.assert_allclose(near[:, :, :2].sum(axis=2), 1., atol=2.e-6)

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
