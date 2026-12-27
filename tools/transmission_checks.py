"""GPU probes for filtered daylight, finite lamps, and the flame clock."""
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl
import numpy as np


class TransmissionChecks(unittest.TestCase):
    def setUp(self):
        self.ctx = gl.create_standalone_context(require=330)
        self.addCleanup(self.ctx.release)

    def probe(self, size, code):
        ctx = self.ctx
        pg = ctx.program(vertex_shader=TRIANGLE, fragment_shader=code)
        vao = ctx.vertex_array(pg, [])
        fb = ctx.simple_framebuffer(size, components=4, dtype="f4")
        for obj in (pg, vao, fb):
            self.addCleanup(obj.release)

        def draw():
            fb.use()
            vao.render(vertices=3)
            samples = np.frombuffer(fb.read(components=4, dtype="f4"), "f4")
            self.assertTrue(np.isfinite(samples).all())
            return samples.reshape(size[1], size[0], 4)
        return pg, draw

    def test_window_and_opaque_stop(self):
        # Empty, red window, wall behind the red window, leaf, stone, blue.
        for separate in (False, True):
            header = """#version 330 core
#define HN_OVERWORLD 1
#define HN_LIGHT_GLASS 1
#define HN_SHADOW_SAMPLES 1
const int shadowMapResolution=6;
const float shadowDistance=128.0;
in vec2 texcoord;
out vec4 color;
"""
            if separate:
                header += "#define IRIS_FEATURE_SEPARATE_HARDWARE_SAMPLERS\n"
            pg, draw = self.probe((6, 1), header + expand(ROOT/"shaders/lib/shadow.glsl") + """
void main() { color=vec4(hnShadowSample(vec3(texcoord,0.5)),1.0); }
""")
            dyes = np.array([[0,0,0,1], [.7,.1,.05,.25], [.7,.1,.05,.25],
                             [.02,.12,.01,1], [0,0,0,1], [.04,.08,.6,.25]], "f4")
            dye = self.ctx.texture((6,1), 4, dyes.tobytes(), dtype="f4")
            self.addCleanup(dye.release)
            dye.use(2)
            pg["shadowcolor0"].value = 2
            for slot, depths in enumerate(([.9,.1,.1,.1,.1,.1], [.9,.9,.3,.1,.1,.9])):
                depth = self.ctx.depth_texture((6,1), np.asarray(depths,"f4").tobytes())
                self.addCleanup(depth.release)
                depth.compare_func = "<="
                depth.use(slot)
                pg[f"shadowtex{slot}" + ("HW" if separate else "")].value = slot
            expected = dyes[:, :3].copy()
            expected[0] = 1
            expected[2] = 0
            np.testing.assert_allclose(draw()[0,:,:3], expected, atol=1e-5)

    def test_solar_aperture(self):
        code = """#version 330 core
#define HN_OVERWORLD 1
#define HN_SKY_GLSL 1
#define HN_ECLIPSE 2
#define HN_SHADOW_SAMPLES 9
#define IRIS_FEATURE_SEPARATE_HARDWARE_SAMPLERS
const int shadowMapResolution=128;
const float shadowDistance=128.0;
in vec2 texcoord;
out vec4 color;
uniform float coverage;
vec3 hnSunWorld() { return vec3(0,1,0); }
float hnSolarCoverage() { return coverage; }
float hnSolarOffset() { return 1.93*(1.0-coverage); }
""" + expand(ROOT/"shaders/lib/shadow.glsl") + """
void main() {
    vec3 p=vec3((texcoord.x-0.5)*0.5,0,0);
    color=vec4(hnVisibilityRGB(p,vec3(0,0,1),vec3(0,0,1)),1.0);
}
"""
        pg, draw = self.probe((128,1), code)
        pg["shadowModelView"].write(np.eye(4,dtype="f4").tobytes())
        pg["shadowProjection"].write(np.diag([.25,.25,-.125,1]).astype("f4").tobytes())
        z = np.full((128,128), .12, dtype="f4")
        z[63:65,63:65] = .9
        raw = self.ctx.texture((128,128),1,z.tobytes(),dtype="f4")
        depth = self.ctx.depth_texture((128,128),z.tobytes())
        depth.compare_func = "<="
        for slot, obj in enumerate((raw, depth)):
            self.addCleanup(obj.release)
            obj.filter = (gl.LINEAR,gl.LINEAR)
            obj.use(slot)
        pg["shadowtex0"].value = 0
        pg["shadowtex0HW"].value = 1
        sun = draw()[0,:,0]
        pg["coverage"].value = .66
        partial = draw()[0,:,0]
        self.assertGreater(sun.max(), .1)
        self.assertLess(sun.max(), .99)
        self.assertLess(sun[0], .001)
        self.assertGreater(np.max(np.abs(sun-partial)), .02)
        self.assertLessEqual(partial.max(), 1.0)

    def test_pigments_clock_and_highlight(self):
        code = """#version 330 core
uniform vec3 cameraPosition;
out vec4 color;
""" + expand(ROOT/"shaders/lib/local_light.glsl") + """
void main() {
    float t=floor(gl_FragCoord.x)/64.0;
    vec3 n=vec3(0,1,0);
    float radius=mix(0.08,0.32,t/8.0);
    float peak=hnLampHighlight(n,n,n,0.14,vec3(0.04),radius,1.0).r;
    vec3 block=vec3(-76,82,301);
    vec3 red=hnPaneTint(vec3(0.65,0.04,0.07),0.4);
    vec3 leaf=hnLeafTint(vec3(0.15,0.48,0.16));
    color=vec4(hnFlamePulse(block,t,true),peak,red.r-red.g,leaf.g-leaf.r);
}
"""
        _, draw = self.probe((513,1), code)
        samples = draw()[0]
        self.assertAlmostEqual(samples[0,0], samples[-1,0], places=5)
        self.assertGreater(np.std(samples[:,0]), .02)
        self.assertLess(np.abs(samples[:,0]-1).max(), .12)
        self.assertTrue(np.all(np.diff(samples[:,1]) < 0))
        self.assertGreater(samples[0,2], .4)
        self.assertGreater(samples[0,3], .04)


if __name__ == "__main__":
    unittest.main(verbosity=2)
