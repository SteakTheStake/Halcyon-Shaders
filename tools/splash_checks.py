"""Run `python -B tools/splash_checks.py` to test the rain and particle GLSL."""
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl
import numpy as np


class SplashChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.ctx = gl.create_standalone_context(require=330)
        cls.addClassCleanup(cls.ctx.release)

    def probe(self, grid):
        header = f"""#version 330 core
#define HN_GRID {grid}
uniform vec3 cameraPosition;
uniform vec3 origin;
uniform float frameTimeCounter;
uniform float density;
layout(location=0) out vec4 result;
"""
        source = header + "\n".join(expand(ROOT / f"shaders/lib/{name}.glsl")
                                   for name in ("math", "impacts", "splash"))
        source += """
void main() {
    vec2 p=(gl_FragCoord.xy-256.0)/density;
    vec3 pos=vec3(p.x,0.375,p.y)-origin;
    vec2 q=hnEffectPos(pos).xz;
    float flecks,distant;
    float width=1.0/density;
    #if HN_GRID > 0
        width=max(width,0.5/float(HN_GRID));
    #endif
    vec2 slope=hnRainImpact(q,frameTimeCounter,width,flecks);
    hnRainImpact(q,frameTimeCounter,0.15,distant);
    result=vec4(flecks,hnSplashGlint(0.29,pos),length(slope),distant);
}
"""
        program = self.ctx.program(vertex_shader=TRIANGLE,fragment_shader=source)
        vao = self.ctx.vertex_array(program, [])
        texture = self.ctx.texture((512,512),4,dtype="f4")
        target = self.ctx.framebuffer([texture])
        for resource in (program, vao, texture, target):
            self.addCleanup(resource.release)
        target.use()

        def draw(density=64, time=2.12, camera=(0,0,0)):
            program["frameTimeCounter"].value=time
            program["cameraPosition"].value=camera
            program["origin"].value=camera
            program["density"].value=density
            vao.render(vertices=3)
            values=np.frombuffer(texture.read(),"f4").reshape(512,512,4)
            self.assertTrue(np.isfinite(values).all())
            return values
        return draw

    def test_broken_crown(self):
        for grid in (0,8,16,256):
            with self.subTest(grid=grid):
                draw=self.probe(grid)
                drops=draw()
                spray=drops[:,:,0]
                self.assertLess(np.count_nonzero(spray)/spray.size,0.04)
                self.assertGreater(np.max(spray),0.25)
                self.assertGreaterEqual(np.min(spray),0.0)
                self.assertLessEqual(np.max(spray),0.87)
                self.assertEqual(np.max(drops[:,:,3]),0.0)
                self.assertGreater(np.abs(spray-draw(time=2.4)[:,:,0]).max(),0.2)
                np.testing.assert_allclose(drops,draw(camera=(-6.625,2.5,1.75)),atol=1e-6)

    def test_particle_and_surface_grid(self):
        for grid in (8,16,256):
            with self.subTest(grid=grid):
                density=max(64,grid*2)
                samples=self.probe(grid)(density=density)
                step=density//grid
                self.assertGreater(samples[:,:,1].std(),0.15)
                np.testing.assert_allclose(samples,samples[::step,::step].repeat(step,0).repeat(step,1),atol=1e-6)


if __name__=="__main__":
    unittest.main(verbosity=2)
