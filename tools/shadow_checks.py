"""Sample raw solar visibility along a synthetic shadow edge before lighting or film."""
from pathlib import Path
import sys
import unittest
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl


class ShadowChecks(unittest.TestCase):
    def setUp(self):
        self.ctx = gl.create_standalone_context(require=330)
        self.addCleanup(self.ctx.release)

    def profile(self, taps, gap, stripe=False, slope=0.0):
        src = f"""#version 330 core
#define HN_OVERWORLD
#define IRIS_FEATURE_SEPARATE_HARDWARE_SAMPLERS
#define HN_SHADOW_SAMPLES {taps}
const int shadowMapResolution=128;
const float shadowDistance=128.0;
out vec4 color;
in vec2 texcoord;
""" + expand(ROOT/"shaders/lib/shadow.glsl") + """
void main() {
    vec3 n=normalize(vec3(0,SLOPE,1));
    vec3 p=vec3((texcoord.x-0.5)*12.0/16.0,0,0);
    color=vec4(hnVisibility(p,n,n));
}
"""
        ctx = self.ctx
        src=src.replace("SLOPE",str(slope))
        pg = ctx.program(vertex_shader=TRIANGLE,fragment_shader=src)
        # 16 texels per block, an orthographic shadow depth range of 16 blocks.
        pg["shadowModelView"].write(np.eye(4,dtype="f4").tobytes())
        pg["shadowProjection"].write(np.diag([0.25,0.25,-0.125,1]).astype("f4").tobytes())
        z = np.full((128,128),0.5,dtype="f4")
        z[:, 63 if stripe else 0:64] -= gap/16.0
        z+=slope*(np.arange(128)[:,None]-63.5)/256.0
        raw = ctx.texture((128,128),1,z.tobytes(),dtype="f4")
        depth = ctx.depth_texture((128,128),z.tobytes())
        depth.compare_func = "<="
        for i,(name,texture) in enumerate((("shadowtex0",raw),("shadowtex0HW",depth))):
            texture.filter = (gl.LINEAR,gl.LINEAR)
            texture.use(i)
            if name in pg:
                pg[name].value = i
        fb = ctx.simple_framebuffer((384,1),components=4,dtype="f4")
        fb.use()
        vao = ctx.vertex_array(pg,[])
        vao.render(vertices=3)
        samples = np.frombuffer(fb.read(components=1,dtype="f4"),np.float32)
        for obj in (vao, fb, raw, depth, pg):
            obj.release()
        return samples

    def test_inclined_receivers(self):
        # The caster follows the receiver plane, 6 shadow texels nearer
        # to the sun. Steeper than 5:1 a pair can span that entire gap.
        for taps in (9,16):
            for slope in (2.0,3.0,4.0,5.0,-3.0,-5.0):
                v = self.profile(taps,0.375,slope=slope)
                with self.subTest(taps=taps, slope=slope):
                    np.testing.assert_allclose(v[:64],0.0,atol=1e-5)
                    np.testing.assert_allclose(v[-64:],1.0,atol=1e-5)

    def test_solar_edge(self):
        for taps in [9,16]:
            profiles = [self.profile(taps,gap) for gap in (0.25,3.0,7.5)]
            width = [np.count_nonzero((v>0.1)&(v<0.9))/32 for v in profiles]
            print(taps,"taps, 10-90% widths",width,"max step",max(np.diff(profiles[-1])))
            self.assertTrue(width[0]<width[1]<width[2])
            for v in profiles:
                self.assertEqual(v[0],0)
                self.assertAlmostEqual(float(v[-1]),1,places=5)
                self.assertGreaterEqual(v.min(),0)
                self.assertLessEqual(v.max(),1.00001)
                self.assertGreaterEqual(np.diff(v).min(),-0.003)
            self.assertLess(np.diff(profiles[-1]).max(),0.026)
            thin = 1.0-self.profile(taps,0.25,stripe=True)
            self.assertGreater(thin.max(),0.5)
            self.assertAlmostEqual(float(thin.sum()/32),1.0,delta=0.08)


if __name__ == "__main__":
    unittest.main(verbosity=2)
