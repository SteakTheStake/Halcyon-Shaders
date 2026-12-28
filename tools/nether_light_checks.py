"""Exercise the Nether lighting before fog, screen-space transport or film."""
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools import optics_checks
from tools.study import gl, expand
import numpy as np


class NetherLightChecks(unittest.TestCase):
    probe = optics_checks.OpticsChecks.probe

    @classmethod
    def setUpClass(cls):
        cls.ctx = gl.create_standalone_context(require=430)
        cls.addClassCleanup(cls.ctx.release)
        cls.header = """#version 330 core
#define HN_NETHER 1
in vec2 texcoord;
layout(location=0) out vec4 rgb;
""" + expand(ROOT / 'shaders/lib/settings.glsl')

    def test_block_ramp(self):
        _, draw = self.probe((241, 2), ['environment', 'light'], """
void main() {
    float level=floor(gl_FragCoord.x)/240.0;
    vec3 flux=gl_FragCoord.y<1.0 ? hnNetherBlockLight(level) : hnBlockLight(level);
    rgb=vec4(flux,hnLuma(flux));
}
""")
        lamp, torch = draw()
        np.testing.assert_array_equal(lamp[0], 0)
        self.assertTrue((np.diff(lamp, axis=0) > 0).all())
        self.assertGreater(lamp[128, 3], 1.6 * torch[128, 3])
        self.assertLess(lamp[-1, 3], 0.85 * torch[-1, 3])
        self.assertGreater(lamp[-1, 3], 0.60 * torch[-1, 3])
        self.assertLess(np.diff(lamp[:, 3]).max(), 0.75 * np.diff(torch[:, 3]).max())

    def faces(self, diagnostic=0):
        self.header = type(self).header.replace('#define HN_DIAGNOSTIC 0',
                                               f'#define HN_DIAGNOSTIC {diagnostic}')
        p, draw = self.probe((4, 4), ['environment', 'light'], """
uniform float lamp;
void main() {
    vec3 faces[4]=vec3[4](vec3(0,1,0),vec3(0,-1,0),vec3(1,0,0),vec3(0,0,1));
    vec3 n=faces[int(gl_FragCoord.x)];
    int row=int(gl_FragCoord.y);
    vec3 key;
    vec4 optical=row==2 ? vec4(0.72,0.63,0.58,0.32) : vec4(0.035,0.035,0.035,0.8);
    vec4 props=vec4(float(row==2),0.0,float(row==3),0.0);
    vec3 result=hnShadeMaterial(vec3(0.18),n,-n*4.0,vec2(lamp,0.0),row==1 ? 0.0 : 1.0,
                    110,vec3(0,1,0),1.0,optical,props,key);
    rgb=vec4(result,hnLuma(key));
}
""")
        if 'fogColor' in p:
            p['fogColor'].value = (0.36, 0.05, 0.03)
        return p, draw

    def test_ambient_direction_and_material(self):
        p, draw = self.faces()
        p['lamp'].value = 0.0
        lit = draw()
        self.assertTrue((lit[:, :, 3] == 0.0).all(), 'No sun in the Nether')
        stone, occluded, metal, thin = lit[:, :, :3]
        self.assertGreater(stone.min(), 0.004)
        self.assertLess(stone.max(), 0.060)
        self.assertGreater(stone[0, 2], 1.45 * stone[0, 0])
        self.assertGreater(stone[1, 0], 1.8 * stone[1, 2])
        self.assertGreater(stone[3, 2], 1.3 * stone[2, 2])
        np.testing.assert_allclose(occluded, 0.16 * stone, atol=1e-6)
        self.assertGreater(metal[0, 2], metal[1, 2])
        self.assertLess(thin[0, 2], stone[0, 2])
        self.assertGreater(thin[1, 2], stone[1, 2])

    def test_lamp_diagnostic_isolates_local_light(self):
        p, draw = self.faces()
        p['lamp'].value = 0.0
        ambient = draw()
        p['lamp'].value = 0.72
        lit = draw()
        p, draw = self.faces(8)
        p['lamp'].value = 0.0
        np.testing.assert_array_equal(draw(), 0)
        p['lamp'].value = 0.72
        np.testing.assert_allclose(draw()[:2], (lit - ambient)[:2], atol=1e-6)


if __name__ == '__main__':
    unittest.main(verbosity=2)
