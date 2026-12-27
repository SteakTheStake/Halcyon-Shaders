"""Probe opaque held-light resolve and cave materials before film or haze."""
from pathlib import Path
import re
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl
import numpy as np


class CaveChecks(unittest.TestCase):
    def setUp(self):
        self.ctx = gl.create_standalone_context(require=330)
        self.addCleanup(self.ctx.release)

    def probe(self, source, side, targets=1):
        ctx = self.ctx
        pg = ctx.program(vertex_shader=TRIANGLE, fragment_shader=source)
        vao = ctx.vertex_array(pg, [])
        planes = [ctx.texture((side,side),4,dtype="f4") for _ in range(targets)]
        fb = ctx.framebuffer(planes)
        for obj in (pg, vao, *planes, fb):
            self.addCleanup(obj.release)

        def draw(**inputs):
            for key, value in inputs.items():
                if key in pg:
                    pg[key].value = value
            fb.use()
            vao.render(vertices=3)
            images = [np.frombuffer(t.read(),"f4").reshape(side,side,4) for t in planes]
            self.assertTrue(np.isfinite(images[0]).all())
            for snapshot in images[1:]:
                np.testing.assert_array_equal(images[0], snapshot)
            return images[0][:,:,:3]

        return pg, draw

    def held(self, enabled=1, diagnostic=0):
        # Real resolve and frozen snapshot, with the unrelated transport disabled.
        source = expand(ROOT/"shaders/program/resolve.frag.glsl")
        options = dict(HN_CAVERNS=enabled,HN_DIAGNOSTIC=diagnostic,HN_INDIRECT_SAMPLES=0,
                       HN_TRACE_GI=0,HN_CONTACT_SHADOWS=0,HN_MATERIAL_REFLECTIONS=0)
        for key, value in options.items():
            source = re.sub(rf"^#define {key} \S+",f"#define {key} {value}",source,flags=re.M)
        source = source.replace("gl_FragData[0]","lit").replace("gl_FragData[1]","frozen")
        header = """#version 330 core
#define HN_OVERWORLD 1
#define HN_RESOLVE 1
layout(location=0) out vec4 lit;
layout(location=1) out vec4 frozen;
"""
        n = 129
        pg, draw = self.probe(header+source,n,2)
        inverse = np.array([[.5,0,0,0],[0,.5,0,0],[0,0,0,-1],
                            [0,0,(.01-10)/2,(.01+10)/2]],"f4")
        for name in ("gbufferModelView","gbufferModelViewInverse","gbufferProjectionInverse"):
            if name in pg:
                matrix = inverse if name=="gbufferProjectionInverse" else np.eye(4,dtype="f4")
                pg[name].write(matrix.T.tobytes())
        buffers = {}
        for unit, (name, channels) in enumerate((("colortex0",3),("colortex5",4),("depthtex1",1))):
            tex = self.ctx.texture((n,n),channels,dtype="f4")
            self.addCleanup(tex.release)
            tex.filter = (gl.NEAREST,gl.NEAREST)
            tex.write(np.zeros((n,n,channels),"f4").tobytes())
            buffers[name] = tex
            if name in pg:
                pg[name].value = unit

        def sample(main=204, power=15, off=0, secondary=0, tag=5/6, depth=4., time=0.):
            dist = np.broadcast_to(np.asarray(depth,"f4"), (n,n))
            buffers["depthtex1"].write(((10-1/dist)/9.99).astype("f4").tobytes())
            material = np.broadcast_to(np.array([.75,.75,.75,tag],"f4"),(n,n,4))
            buffers["colortex5"].write(material.tobytes())
            for unit, tex in enumerate(buffers.values()):
                tex.use(unit)
            rgb = draw(heldItemId=main,heldBlockLightValue=power,
                       heldItemId2=off,heldBlockLightValue2=secondary,
                       frameTimeCounter=time,viewWidth=float(n),viewHeight=float(n))
            return rgb[n//2,n//2]

        return sample

    def test_held_power_tint_and_expiry(self):
        sample = self.held()
        warm = sample()
        self.assertGreater(warm[0], .1)
        self.assertGreater(warm[0], 4*warm[2])
        self.assertGreater(abs(warm[0]-sample(time=.5)[0]), .001)
        np.testing.assert_array_equal(sample(main=205), sample(main=205,time=.5))
        self.assertGreater(sample(main=-1,power=15)[0],.1)
        cool = sample(main=0,power=0,off=201,secondary=10)
        self.assertGreater(cool[2], 4*cool[0])
        both = sample(off=201,secondary=10)
        np.testing.assert_allclose(both, warm+cool, atol=1e-6)
        red = sample(main=203,power=7)
        self.assertGreater(red[0], 5*red[1])
        power = [sample(main=202,power=i)[2] for i in (0,7,12,15)]
        self.assertTrue(np.all(np.diff(power)>0))
        np.testing.assert_array_equal(sample(power=0), 0)
        np.testing.assert_array_equal(sample(depth=16.), 0)
        np.testing.assert_array_equal(sample(tag=0.04), 0)
        np.testing.assert_array_equal(sample(tag=1.0), 0)
        np.testing.assert_array_equal(self.held(enabled=0)(), 0)
        np.testing.assert_array_equal(self.held(diagnostic=8)(), 0)

    def test_held_wall_and_opening(self):
        sample = self.held()
        floor = np.full((129,129),4.,"f4")
        direct = sample(depth=floor)
        left = sample(main=0,power=0,off=201,secondary=10,depth=floor)
        # Leave the center receiver at four blocks. A nearer wall on its
        # right intersects only the ray towards the positive-X hand.
        floor[:,65:] = 2.
        blocked = sample(depth=floor)
        np.testing.assert_array_equal(blocked, 0)
        opposite = sample(main=0,power=0,off=201,secondary=10,depth=floor)
        np.testing.assert_allclose(opposite,left,atol=1e-6)
        floor[50:66,65:] = 4.
        np.testing.assert_allclose(sample(depth=floor), direct, atol=1e-6)
        # An isolated bar at sample three must not leak a fixed residual.
        floor[:,:] = 4.
        floor[:,69:72] = 2.
        np.testing.assert_array_equal(sample(depth=floor), 0)

    def minerals(self):
        header = """#version 330 core
uniform vec3 cameraPosition;
uniform float frameTimeCounter;
uniform int kind;
uniform vec2 levels;
uniform vec3 pigment;
uniform float footprint;
in vec2 texcoord;
out vec4 color;
"""
        libs = "\n".join(expand(ROOT/f"shaders/lib/{lib}.glsl") for lib in ("math","cave"))
        body = """
void main() {
    vec3 p=vec3((texcoord-0.5)*8.0,-3.0);
    vec3 lit=hnCaveMaterial(kind,p,vec3(0,0,1),pigment,levels,footprint,vec3(0.0));
    color=vec4(lit,1.0);
}
"""
        return self.probe(header+libs+body,128)[1]

    def test_amethyst_requires_light_and_changes_with_view(self):
        draw = self.minerals()
        dark = draw(kind=124,pigment=(.33,.14,.55),footprint=.02,levels=(0.,0.))
        np.testing.assert_array_equal(dark, 0)
        shine = draw(levels=(1.,0.))
        self.assertGreater(shine.max(), .1)
        self.assertGreater(np.abs(shine[:,:,0]-shine[:,:,2]).max(), .08)
        np.testing.assert_allclose(draw(levels=(0.,1.)), shine, atol=1e-6)
        turned = draw(cameraPosition=(3.,1.,0.))
        self.assertGreater(np.abs(turned-shine).mean(), .005)
        coarse = draw(footprint=.3)
        self.assertLess(coarse.max(), .04)

    def test_sculk_veins_and_trigger(self):
        draw = self.minerals()
        quiet = draw(kind=125,pigment=(.02,.27,.31),footprint=.02,levels=(0.,0.))
        self.assertGreater(quiet[:,:,2].mean(), .05)
        self.assertGreater(np.abs(draw(frameTimeCounter=1.)-quiet).mean(), .01)
        np.testing.assert_allclose(draw(frameTimeCounter=4.), quiet, atol=1e-5)
        active = draw(kind=133,frameTimeCounter=0.)
        self.assertGreater((active[:,:,2]-quiet[:,:,2]).min(), .5)
        np.testing.assert_array_equal(draw(kind=110), 0)
        np.testing.assert_array_equal(draw(kind=125,footprint=.3), 0)
        np.testing.assert_array_equal(draw(footprint=.02,pigment=(.1,.1,.1)), 0)


if __name__ == "__main__":
    unittest.main(verbosity=2)
