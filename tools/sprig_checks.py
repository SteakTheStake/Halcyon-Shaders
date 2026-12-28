"""Rasterize native grass, fern and canopy coverage in both plant passes."""
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl
from tools import optics_checks
import numpy as np


PROBE = """
in vec2 texcoord;
uniform int kind;
uniform float distanceZ, edge, extent;
layout(location=0) out vec4 rgba;
layout(location=1) out vec4 orientation;
void main() {
    vec2 p=texcoord;
    if(edge>=0.0) p.y=edge;
    vec3 local=vec3(p,1.0);
    vec3 rel=vec3(p,-distanceZ);
    vec2 halfTile=vec2(extent/64.0);
    vec2 uv=0.5+2.0*halfTile*(p-0.5)*vec2(1,-1);
    vec4 original=texture(gtexture,uv);
    vec4 raw=hnBotanical(kind,uv,vec2(0.5),halfTile,rel,original);
    rgba=hnSprig(kind,uv,vec2(0.5),halfTile,rel,local,raw);
    vec3 n=vec3(0,0,1);
    float ao=1.0,thin=0.0;
    hnSprigSurface(n,local,kind,n,ao,thin);
    orientation=vec4(n,ao);
}
"""


class Sprigs(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        ctx = gl.create_standalone_context(require=330)
        cls.addClassCleanup(ctx.release)
        shader = """#version 330 core
uniform sampler2D gtexture;
uniform float frameTimeCounter,rainStrength;
uniform vec3 cameraPosition;
"""
        shader += "\n".join(expand(ROOT / "shaders/lib" / f"{lib}.glsl")
                             for lib in ("settings", "botanical", "sprigs"))
        cls.draws = {}
        for caster in (False, True):
            code = shader.replace("#version 330 core", "#version 330 core\n#define HN_BOTANICAL_CASTER") if caster else shader
            pg = ctx.program(vertex_shader=TRIANGLE, fragment_shader=code + PROBE)
            vao = ctx.vertex_array(pg, [])
            cls.addClassCleanup(pg.release)
            cls.addClassCleanup(vao.release)
            cls.draws[caster] = pg, vao
        cls.sprite = ctx.texture((32, 32), 4, dtype="f4")
        cls.sprite.filter = gl.NEAREST, gl.NEAREST
        cls.out = [ctx.texture((256, 256), 4, dtype="f4") for _ in range(2)]
        cls.target = ctx.framebuffer(cls.out)
        for obj in [cls.sprite, *cls.out, cls.target]:
            cls.addClassCleanup(obj.release)
        cls.atlas = np.zeros((32, 32, 4), "f4")
        cls.atlas[:] = (1, 0, 1, 0)
        cls.atlas[8:24, 8:24] = (0.32, 0.68, 0.11, 1.0)

    def sample(self, kind, *, caster=False, edge=-1, y=72, t=0.3, rain=0, dist=3, extent=16, atlas=None):
        pg, vao = self.draws[caster]
        for key, value in dict(kind=kind, frameTimeCounter=t, rainStrength=rain, extent=extent,
                               edge=edge, cameraPosition=(-53, y, 8), distanceZ=dist).items():
            pg[key].value = value
        self.sprite.write(self.atlas if atlas is None else atlas)
        self.sprite.use(0)
        self.target.use()
        vao.render(vertices=3)
        data = [np.frombuffer(o.read(), "f4").reshape(256, 256, 4) for o in self.out]
        self.assertTrue(np.isfinite(data).all())
        return data

    def test_caster_and_motion(self):
        for kind in (105, 117, 118, 119, 132, 192, 193, 194, 195, 196):
            with self.subTest(kind=kind):
                rgba, n = self.sample(kind)
                self.assertTrue(0.025 < rgba[..., 3].mean() < 0.95)
                np.testing.assert_allclose(np.linalg.norm(n[..., :3], axis=2), 1., atol=1.e-6)
                shadow = self.sample(kind, caster=True)[0]
                np.testing.assert_array_equal(shadow[..., 3], rgba[..., 3])
                storm = self.sample(kind, rain=1.)[0]
                self.assertGreater(np.mean(storm[..., 3] != rgba[..., 3]), .001)

    def test_shared_half_and_pin(self):
        for lower in (192, 194):
            foot = self.sample(lower, edge=0)[0]
            np.testing.assert_array_equal(foot, self.sample(lower, edge=0, rain=1.)[0])
            a = self.sample(lower, edge=1)[0]
            b = self.sample(lower+1, edge=0, y=73)[0]
            np.testing.assert_array_equal(a, b)

    def test_guarded_atlas(self):
        full = self.sample(105, dist=14)[0]
        for kind in (110, 121, 143):
            np.testing.assert_array_equal(full, self.sample(kind)[0])
        np.testing.assert_array_equal(self.sample(105, extent=32)[0],
                                      self.sample(105, extent=32, dist=14)[0])
        translucent = self.atlas.copy()
        translucent[..., 3] = 0.5
        np.testing.assert_array_equal(self.sample(117, atlas=translucent)[0],
                                      self.sample(117, atlas=translucent, dist=14)[0])


class PlantLighting(unittest.TestCase):
    probe = optics_checks.OpticsChecks.probe

    @classmethod
    def setUpClass(cls):
        cls.ctx = gl.create_standalone_context(require=330)
        cls.addClassCleanup(cls.ctx.release)
        cls.header = """#version 330 core
#define HN_TERRAIN 1
#define HN_OVERWORLD 1
layout(location=0) out vec4 rgb;
"""
        # Isolate direct light from the local lamp volume.
        cls.header += optics_checks.planar_settings()

    def test_matte_turf_and_backlit_petals(self):
        program, draw = self.probe((6, 1), ["environment", "light", "relief", "height", "generated"], """
void main() {
    int i=int(gl_FragCoord.x);
    int kind=i==0 ? 135 : (i==1 ? 105 : (i==2 ? 110 : 170));
    vec3 base=i<3 ? vec3(0.0) : vec3(0.77,0.035,0.011);
    vec3 n=i<3 ? vec3(0,1,0) : vec3(0,-1,0);
    vec3 key;
    vec4 optical=vec4(-1);
    vec4 props=vec4(0.0,0.0,i<3 ? 0.0 : (i==3 ? 0.12 : 0.67),0.0);
    float ao=1.0;
    hnMissingFinish(kind,vec3(0),n,0.1,base,false,1.0,n,ao,optical,props);
    hnShadeMaterial(base,n,-n,vec2(0,1),ao,kind,vec3(0,1,0),
                    vec3(i==5 ? 0.0 : 1.0),optical,props,key);
    rgb=vec4(key,optical.a);
}
""")
        for rain in (0., 1.):
            program["rainStrength"].value = rain
            turf, grass, stone, disk, petal, shadow = draw()[0]
            for surface in (turf, grass):
                self.assertGreater(surface[3], .85)
                self.assertLess(surface[0], stone[0] * .15)
            self.assertGreater(petal[0], 3.0 * disk[0])
            self.assertGreater(petal[0], 7.0 * petal[1])
            self.assertFalse(shadow[:3].any())


if __name__ == "__main__":
    unittest.main()
