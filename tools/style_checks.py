"""GPU checks for the Vanilla Ultra tile cap and the four style responses."""
from pathlib import Path
import re
import sys
import unittest

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl


class StyleChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.ctx = gl.create_standalone_context(require=330)
        cls.addClassCleanup(cls.ctx.release)
        cls.fb = cls.ctx.simple_framebuffer((256, 1), components=4, dtype="f4")
        cls.addClassCleanup(cls.fb.release)

    def render(self, style, grid):
        source = "#version 330 core\nuniform vec3 cameraPosition;\n"
        for name in ("settings","math","lab_flags","print"):
            source += expand(ROOT / f"shaders/lib/{name}.glsl") + "\n"
        for key, value in (("HN_STYLE",style),("HN_GRID",grid),("HN_GRAIN","0.0")):
            source = re.sub(rf"^#define {key} \S+", f"#define {key} {value}", source, flags=re.M)
        source += """
in vec2 texcoord;
out vec4 color;
void main() {
    // A 64px tile centered at 3/8 of a 256px atlas. The same UV selects
    // all authored channels. Check an adjacent negative world-space tile.
    vec2 p=0.25+texcoord*0.25;
    float u=hnStyleTexel(p,vec2(0.375),vec2(0.125),vec2(256.0)).x;
    float grid=hnEffectPos(vec3(texcoord.x-1.0,0.0,0.0)).x;
    vec3 mapped=hnPrint(vec3(0.018+texcoord.x),vec2(0.5),0.0,0.0);
    color=vec4(u,grid,mapped.rb);
}
"""
        pg=self.ctx.program(vertex_shader=TRIANGLE,fragment_shader=source)
        self.addCleanup(pg.release)
        vao=self.ctx.vertex_array(pg,[])
        self.addCleanup(vao.release)
        self.fb.use()
        vao.render(vertices=3)
        return np.frombuffer(self.fb.read(components=4,dtype="f4"),"f4").reshape(-1,4).T

    def test_tile_cap(self):
        for grid, count in ((0,16),(8,8),(16,16),(256,16)):
            atlas, water, *_ = self.render(0,grid)
            centers = 0.25 + (np.arange(16)+0.5)/64.0
            np.testing.assert_allclose(atlas,np.repeat(centers,16))
            self.assertEqual(len(np.unique(water)),count)
        atlas, water, *_ = self.render(1,0)
        self.assertEqual(len(np.unique(atlas)),256)
        self.assertEqual(len(np.unique(water)),256)

    def test_color(self):
        styles = [self.render(k,16)[2:] for k in range(4)]
        for i, look in enumerate(styles):
            self.assertTrue(np.isfinite(look).all())
            for prior in styles[:i]:
                self.assertGreater(np.max(np.abs(look-prior)),0.01)
        self.assertGreater(styles[2][1,5],styles[2][0,5])
        self.assertGreater(styles[3][0,-1],styles[3][1,-1])


if __name__ == "__main__":
    unittest.main(verbosity=2)
