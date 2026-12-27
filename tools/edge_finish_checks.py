"""Check the native terrain edge normals against an independently populated soil map."""
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl
import numpy as np


PROBE = """
uniform int material;
uniform float pixel;
uniform vec3 origin;
out vec4 result;
void main() {
    // Scan from 0.5 mm to 63.5 mm inward on each edge, then at a corner.
    int side=int(gl_FragCoord.y);
    int a=side/2;
    int b=(a+1)%3;
    int c=(a+2)%3;
    vec3 face=vec3(0);
    face[a]=side%2==0 ? 1.0 : -1.0;
    vec3 pos=origin+0.5+0.5*face;
    pos[b]+=0.5-gl_FragCoord.x*0.001;
    pos[c]+=side%2==0 ? 0.0 : -0.4995;
    vec3 n=face;
    hnDressEdges(material,pos-fract(cameraPosition),face,pixel,n);
    result=vec4(dot(n,face),n[b],n[c],length(n));
}
"""


class EdgeFinishChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        ctx = gl.create_standalone_context(require=330)
        cls.addClassCleanup(ctx.release)
        src = "#version 330 core\nuniform vec3 cameraPosition;\n"
        for name in ("settings", "math", "ground_edges", "edge_finish"):
            src += expand(ROOT/f"shaders/lib/{name}.glsl")+"\n"
            if name == "settings":
                src += "#undef HN_FOUNDRY\n#define HN_FOUNDRY 0\n"
        cls.pg = ctx.program(vertex_shader=TRIANGLE, fragment_shader=src+PROBE)
        cls.vao = ctx.vertex_array(cls.pg, [])
        cls.grid = ctx.texture3d((64,32,64), 1, dtype="u4")
        cls.fb = ctx.simple_framebuffer((64,6), components=4, dtype="f4")
        for obj in (cls.pg, cls.vao, cls.fb, cls.grid):
            cls.addClassCleanup(obj.release)
        cls.pg["hnSoilMap"].value = 0
        cls.pg["cameraPosition"].value = (-8.25, 69.375, -99.5)

    def draw(self, material=110, pixel=0.001, adjacent=0, owner=1, offset=0):
        cells = np.full((64,32,64),adjacent<<24,"u4")
        cells[32,16,32] = owner<<24
        self.grid.write(cells.tobytes())
        self.grid.use(0)
        self.pg["material"].value = material
        self.pg["pixel"].value = pixel
        self.pg["origin"].value = (offset,0,0)
        self.fb.use()
        self.vao.render(vertices=3)
        data = np.frombuffer(self.fb.read(components=4,dtype="f4"),"f4").reshape(6,64,4)
        self.assertTrue(np.isfinite(data).all())
        np.testing.assert_allclose(data[...,3], 1, atol=1e-6)
        return data

    def test_edges_and_corners(self):
        patch = self.draw()
        np.testing.assert_allclose(patch[::2,0,0:2], np.sqrt(0.5), atol=0.004)
        np.testing.assert_allclose(np.abs(patch[1::2,0,:3]), np.sqrt(1/3), atol=0.004)
        self.assertTrue(np.all(patch[1::2,0,2]<0))
        self.assertTrue(np.all(np.diff(patch[::2,:,1],axis=1)<=0))
        np.testing.assert_array_equal(patch[::2,-1,1:3], 0)
        widths = [(self.draw(i)[0,:,1]>0.01).sum() for i in (151,128,165,150,110,135)]
        self.assertTrue(np.all(np.diff(widths)>0))

    def test_no_internal_bevel_or_unmapped_edges(self):
        for options in (dict(adjacent=1), dict(adjacent=135), dict(owner=0),
                        dict(pixel=0.06), dict(offset=37), dict(offset=-34),
                        dict(material=115), dict(material=145), dict(material=105)):
            with self.subTest(options=options):
                patch = self.draw(**options)
                np.testing.assert_array_equal(patch[...,1:3], 0)
                np.testing.assert_array_equal(patch[...,0], 1)


if __name__ == "__main__":
    unittest.main(verbosity=2)
