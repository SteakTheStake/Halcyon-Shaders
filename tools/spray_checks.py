"""Run python -B tools/spray_checks.py to test spray from an isolated crest."""
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl
import numpy as np


class SprayChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.ctx = gl.create_standalone_context(require=330)
        cls.addClassCleanup(cls.ctx.release)

    def probe(self, foam=1.0, waves=1.0):
        src = f"""#version 330 core
#define HN_GRID 16
#define HN_FOAM {foam}
#define HN_WAVE_STRENGTH {waves}
uniform vec3 cameraPosition;
uniform float frameTimeCounter, rainStrength;
uniform int isEyeInWater;
uniform mat4 gbufferProjectionInverse, gbufferModelView, gbufferModelViewInverse;
uniform sampler2D depthtex0;
in vec2 texcoord;
out vec4 result;
vec3 hnSunWorld() {{ return vec3(0,1,0); }}
{expand(ROOT / 'shaders/lib/math.glsl')}
{expand(ROOT / 'shaders/lib/spindrift.glsl')}
void main() {{
    float z=texelFetch(depthtex0,ivec2(gl_FragCoord.xy),0).r;
    result=vec4(hnSpindrift(vec3(0),texcoord,z),1);
}}
"""
        ctx = self.ctx
        pg = ctx.program(vertex_shader=TRIANGLE, fragment_shader=src)
        vao = ctx.vertex_array(pg, [])
        out = ctx.texture((128, 128), 4, dtype="f4")
        target = ctx.framebuffer([out])
        textures = [ctx.texture((128, 128), c, dtype="f4") for c in (1, 1, 4)]
        for obj in (pg, vao, out, target, *textures):
            self.addCleanup(obj.release)
        # Inverse 90 degree perspective with near/far planes at 0.1 and 100.
        inv = np.array([[1,0,0,0], [0,1,0,0], [0,0,0,-1], [0,0,-4.995,5.005]], "f4")
        for name in ("gbufferProjectionInverse", "gbufferModelView", "gbufferModelViewInverse"):
            if name in pg:
                matrix = inv if name == "gbufferProjectionInverse" else np.eye(4, dtype="f4")
                pg[name].write(matrix.T.tobytes())

        def draw(marker=(1,0,1,1), row=64, distance=5, bed=100, blocked=False,
                 eye=0, altitude=64, rain=1, time=0):
            def depth(d):
                return (10 - 1/d) / 9.99

            visible = np.ones((128, 128), "f4")
            opaque = visible.copy()
            marks = np.zeros((128, 128, 4), "f4")
            marks[row, 26:100] = marker
            visible[row, 26:100] = depth(distance)
            opaque[row, 26:100] = depth(bed)
            if blocked:
                visible[row+1:] = opaque[row+1:] = depth(2)
            for i, name in enumerate(("depthtex0", "depthtex1", "colortex5")):
                if name in pg:
                    textures[i].write((visible, opaque, marks)[i])
                    textures[i].use(i)
                    pg[name].value = i
            for name, value in dict(cameraPosition=(0,altitude,0), rainStrength=rain,
                                    frameTimeCounter=time, isEyeInWater=eye).items():
                if name in pg:
                    pg[name].value = value
            target.use()
            vao.render(vertices=3)
            return np.frombuffer(out.read(), "f4").reshape(128, 128, 4)[:, :, :3]
        return draw

    def test_plume(self):
        draw = self.probe()
        storm = draw()
        self.assertTrue(np.isfinite(storm).all())
        self.assertTrue(0 <= storm.min() < storm.max() < 4)
        y, x = np.nonzero(storm.max(axis=2))
        self.assertTrue(65 <= y.min() < y.max() <= 69)
        self.assertTrue(26 <= x.min() < x.max() <= 103)
        self.assertGreater(len(y), np.count_nonzero(draw(rain=0).max(axis=2)))
        self.assertGreater(np.abs(storm - draw(time=0.5)).max(), 0.01)

    def test_mask_and_depth(self):
        draw = self.probe()
        for marker in [(0,0,1,1), (1,1,1,1), (1,0,0,1), (1,0,1,0)]:
            self.assertFalse(draw(marker=marker).any(), marker)
        for case in [dict(bed=5), dict(blocked=True), dict(distance=100),
                     dict(distance=1), dict(row=116), dict(eye=1),
                     dict(altitude=49), dict(altitude=76)]:
            self.assertFalse(draw(**case).any(), case)

    def test_disabled(self):
        self.assertFalse(self.probe(foam=0.0)().any())
        self.assertFalse(self.probe(waves=0.0)().any())


if __name__ == "__main__":
    unittest.main()
