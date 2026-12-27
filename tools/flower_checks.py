"""Offscreen flower profiles through two crossed planes and the shadow variant."""
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl
import numpy as np


PROBE = """
uniform float rot, pitch, reach, span;
uniform int species;
uniform vec3 cameraPosition;
uniform sampler2D gtexture;
layout(location=0) out vec4 rgba;
layout(location=1) out vec4 direction;
"""
DRAW = """
void main() {
    vec3 eye=vec3(0,sin(pitch),cos(pitch));
    vec3 axis=vec3(cos(rot),0,sin(rot));
    vec2 q=gl_FragCoord.xy/256.0-0.5;
    float x=q.x/axis.x;
    float y=q.y/cos(pitch)+x*axis.z*tan(pitch);
    vec2 st=vec2(x+0.5,0.5-y);
    vec2 uv=vec2(0.5)+(st-0.5)*span/32.0;
    vec3 p=x*axis+vec3(0,y,0)-eye*reach;
    vec3 n=vec3(0,0,1);
    vec4 source=texture(gtexture,uv);
    vec2 halfTile=vec2(span/64.0);
    vec4 base=hnBotanical(species,uv,vec2(0.5),halfTile,p,source);
    rgba=hnFlowerHead(species,uv,vec2(0.5),halfTile,p,eye,base,n);
    direction=vec4(n,hnFlowerSurface ? 1.0 : 0.0);
    if(any(greaterThan(abs(st-0.5),vec2(0.5)))) {rgba=vec4(0); direction=vec4(0);}
}
"""


class FlowerChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        ctx = gl.create_standalone_context(require=330)
        cls.addClassCleanup(ctx.release)
        cls.programs = {}
        for caster in (False, True):
            header = "#version 330 core\n"
            if caster:
                header += "#define HN_BOTANICAL_CASTER\n"
            code = "\n".join(expand(ROOT / "shaders/lib" / (f+".glsl")) for f in ("botanical", "flowers"))
            pg = ctx.program(vertex_shader=TRIANGLE, fragment_shader=header+PROBE+code+DRAW)
            vao = ctx.vertex_array(pg, [])
            cls.addClassCleanup(pg.release)
            cls.addClassCleanup(vao.release)
            cls.programs[caster] = pg, vao
        cls.atlas = ctx.texture((32, 32), 4, dtype="f4")
        cls.atlas.filter = gl.NEAREST, gl.NEAREST
        cls.addClassCleanup(cls.atlas.release)
        cls.outputs = [ctx.texture((256, 256), 4, dtype="f4") for _ in range(2)]
        for t in cls.outputs:
            cls.addClassCleanup(t.release)
        cls.fb = ctx.framebuffer(cls.outputs)
        cls.addClassCleanup(cls.fb.release)

    def draw(self, species, rot=.6, pitch=.41, reach=2., span=16., caster=False, flower=True, leaves=False):
        pg, vao = self.programs[caster]
        tex = np.zeros((32, 32, 4), "f4")
        tex[:] = (1, 0, 1, 1)
        tile = tex[8:24, 8:24]
        tile[:] = (1, 0, 1, 0)
        tile[8:, 7] = (0, .7, 0, 1)
        if leaves:
            tile[11:15, 5:11] = (.23, .69, .12, 1)
        if flower:
            c = {170:(.97,.2,.17), 171:(1,.81,.04), 172:(.19,.38,.99),
                 173:(1,.99,.95), 178:(.77,.38,.89)}.get(species, (.96,.52,.34))
            tile[4:8, 4:11] = (*c, 1)
        self.atlas.write(tex.tobytes())
        self.atlas.use(0)
        for key, value in dict(species=species, rot=rot, pitch=pitch, reach=reach,
                               span=span, cameraPosition=(.5, 64.37, .5+reach*np.cos(pitch))).items():
            pg[key].value = value
        self.fb.use()
        vao.render(vertices=3)
        rgba, n = [np.frombuffer(t.read(), "f4").reshape(256, 256, 4) for t in self.outputs]
        self.assertTrue(np.isfinite(rgba).all() and np.isfinite(n).all())
        return rgba, n

    def test_species_and_shadow(self):
        for species in range(170, 180):
            with self.subTest(species=species):
                c, n = self.draw(species)
                head = n[:, :, 3] > .5
                self.assertGreater(head.sum(), 450)
                self.assertLess(head.sum(), 14500)
                np.testing.assert_allclose(np.linalg.norm(n[head, :3],axis=-1), 1., atol=2.e-5)
                self.assertGreater(n[head, 0].std(), .15)
                self.assertGreater(c[:100, :, 1].max(), .65)
                self.assertFalse(((c[head,0]>.9)&(c[head,1]<.05)&(c[head,2]>.9)).any())
                caster, shadow = self.draw(species, caster=True)
                np.testing.assert_array_equal(caster[:,:,3],c[:,:,3])
                np.testing.assert_array_equal(shadow[:,:,3],n[:,:,3])

    def test_same_crown_on_crossed_planes(self):
        for angle in (.12,.37,.77):
            for species in (170,171,172,173,174,178):
                left = self.draw(species, rot=.7854, pitch=angle)[1][:,:,3]
                right = self.draw(species, rot=-.7854, pitch=angle)[1][:,:,3]
                self.assertLess(np.abs(left-right).sum(), .01*left.sum(), (species, angle))

    def test_allium_filled_from_low_and_high_views(self):
        # The stem sits at the bottom of a globe, not in a wreath of lobes.
        y, x = np.mgrid[:256, :256]
        for pitch in (.04, .43, .86):
            for rot in (-.71, .62):
                head = self.draw(178, pitch=pitch, rot=rot)[1][:, :, 3] > .5
                center = (x[head].mean(), y[head].mean())
                core = (x-center[0])**2+(y-center[1])**2 < 15.**2
                self.assertTrue(head[core].all(), (pitch, rot))

    def test_clean_transition_and_taper(self):
        for species in (170, 173, 178):
            c, near = self.draw(species)
            _, mid = self.draw(species, reach=9.5)
            # The same crown must not dissolve into a stippled sprite.
            self.assertLess(abs(mid[:, :, 3]-near[:, :, 3]).sum(), 12.)
            stalk = c[28:108, :, 3].sum(axis=1)
            self.assertGreater(stalk.min(), 3)
            self.assertLess(stalk.max(), 11)
            self.assertGreater(stalk[0], stalk[-1])

    def test_rosette_and_stalk_are_shared_between_cards(self):
        for kind in (170, 171, 172, 173, 174, 179):
            plain = self.draw(kind, rot=.68)[0][:,:,3]
            left = self.draw(kind, rot=.68, leaves=True)[0][:,:,3]
            right = self.draw(kind, rot=-.68, leaves=True)[0][:,:,3]
            # Restrict the comparison to the central overlapping parts of
            # the crossed test planes. The bottom rim may crop a low leaf.
            self.assertGreater(left.sum()-plain.sum(), 130)
            self.assertLess(np.abs(left-right)[48:194,76:180].mean(), 0.005)
            caster = self.draw(kind, rot=.68, leaves=True, caster=True)[0][:,:,3]
            np.testing.assert_array_equal(left, caster)

    def test_bypass(self):
        for options in (dict(reach=15),dict(span=32),dict(flower=False)):
            self.assertFalse(self.draw(173, **options)[1][:,:,3].any())


if __name__ == "__main__":
    unittest.main(verbosity=2)
