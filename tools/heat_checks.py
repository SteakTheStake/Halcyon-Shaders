"""Isolate Nether rock and rising heat before fog, particles and film."""
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl
import numpy as np


SIZE = (256, 128)
HEADER = """#version 330 core
#define HN_NETHER 1
#define HN_GRID 16
#define HN_LAVA_INTENSITY 1.0
uniform vec3 cameraPosition;
uniform float frameTimeCounter;
uniform int isEyeInWater;
uniform mat4 gbufferProjectionInverse,gbufferModelViewInverse;
uniform sampler2D colortex0,depthtex0;
in vec2 texcoord;
out vec4 result;
"""


class HeatChecks(unittest.TestCase):
    def setUp(self):
        self.ctx = gl.create_standalone_context(require=330)
        self.addCleanup(self.ctx.release)

    def probe(self, libraries, body, thermal=1, film=0):
        source = HEADER + f"#define HN_THERMAL {thermal}\n#define HN_FILM {film}\n"
        source += "\n".join(expand(ROOT/"shaders/lib"/f"{name}.glsl")
                            for name in ["math", *libraries])
        pg = self.ctx.program(vertex_shader=TRIANGLE, fragment_shader=source + body)
        vao = self.ctx.vertex_array(pg, [])
        fb = self.ctx.simple_framebuffer(SIZE, components=4, dtype="f4")
        for obj in (pg, vao, fb):
            self.addCleanup(obj.release)

        def render(**inputs):
            for k, value in inputs.items():
                if k not in pg:
                    continue
                if isinstance(value, np.ndarray):
                    pg[k].write(value.astype("f4").tobytes())
                else:
                    pg[k].value = value
            fb.use()
            vao.render(vertices=3)
            out = np.frombuffer(fb.read(components=4, dtype="f4"), "f4")
            self.assertTrue(np.isfinite(out).all())
            return out.reshape(SIZE[1], SIZE[0], 4)
        return render

    def test_thermal_rock(self):
        body = """
uniform int kind;
uniform float heat,footprint,lift;
void main() {
    vec3 p=vec3((texcoord.x-0.5)*8.0,31.125,(texcoord.y-0.5)*4.0);
    vec3 base=vec3(0.17,0.13,0.10);
    vec3 n=vec3(0,lift,0);
    vec3 radiance=hnHeatSurface(kind,p-cameraPosition,vec3(0,lift,0),footprint,
                                heat,0.80,base,n);
    result=vec4(radiance,hnLuma(base));
}
"""
        for thermal in (0, 1, 2):
            draw = self.probe(["lava","heat"], body, thermal=thermal)
            hot = draw(kind=110, heat=1.0, lift=1.0, footprint=0.025)
            if thermal == 0:
                np.testing.assert_array_equal(hot[:,:,:3], 0)
                self.assertAlmostEqual(hot[:,:,3].std(), 0.0, places=5)
                continue
            moved = draw(cameraPosition=(-2.125,1.25,-0.375))
            np.testing.assert_allclose(hot, moved, atol=1e-5)
            self.assertGreater(hot[:,:,0].max(), 0.65)
            self.assertLess(hot[:,:,0].mean(), 0.5)
            self.assertTrue(np.all(hot[:,:,0] >= hot[:,:,1]))
            self.assertGreater(hot[:,:,1].max(), 0.10)
            cold = draw(heat=0.45)
            np.testing.assert_array_equal(cold[:,:,:3], 0)
            underside = draw(lift=-1.0)
            self.assertGreater(cold[:,:,3].mean(), underside[:,:,3].mean())
            coarse = draw(heat=1.0, footprint=0.6)
            np.testing.assert_array_equal(coarse[:,:,:3], 0)
            nether = draw(kind=126, footprint=0.025)
            self.assertGreater(nether[:,:,0].max(), 0.65)
            np.testing.assert_array_equal(draw(kind=115)[:,:,:3], 0)
            if thermal == 1:
                baseline = hot[:,:,0].mean()
            else:
                self.assertGreater(hot[:,:,0].mean(), 1.4*baseline)

    def test_rising_field(self):
        draw = self.probe(["refraction_heat"], """
void main() {
    vec3 p=vec3(gl_FragCoord.xy/32.0,-6.0);
    result=vec4(hnHeatEddy(p,0.0), hnHeatEddy(p,0.5/0.84));
}
""")
        flows = draw()
        np.testing.assert_allclose(flows[:-16,:,:2], flows[16:,:,2:], atol=1e-5)
        self.assertGreater(flows[:,:,0].std(), 0.10)

    def test_hot_strip_and_occlusion(self):
        w, h = SIZE
        y, x = np.indices((h,w))
        pixels = np.zeros((h,w,3), "f4")
        pixels[:] = (0.12+0.085*np.cos(0.91*x+0.52*y))[:,:,None]
        pixels[:32] = (4.0,0.4,0.03)
        # A closer shelf rises in front of the hot strip. The green pole
        # should neither bend nor contribute to the displaced background.
        pixels[32:,106:109] = (0,7,0)
        dist = np.full((h,w), 10.0, "f4")
        dist[:32] = 5.0
        dist[32:,:54] = 1.8
        dist[32:,106:109] = 2.0
        near, far = 0.1, 128.0
        a, b = 1/far, 1/near
        inverse = np.array([[1,0,0,0],[0,.5,0,0],[0,0,0,-1],
                            [0,0,(a-b)/2,(a+b)/2]], "f4")
        depth = self.ctx.texture(SIZE,1,((b-1/dist)/(b-a)).astype("f4").tobytes(),dtype="f4")
        depth.filter = (gl.NEAREST,gl.NEAREST)
        hdr = self.ctx.texture(SIZE,3,dtype="f4")
        for obj in (depth, hdr):
            self.addCleanup(obj.release)
        for thermal, film in ((0,0),(1,0),(2,1)):
            draw = self.probe(["refraction_heat"], """
void main() {
    ivec2 at=ivec2(gl_FragCoord.xy);
    vec3 src=texelFetch(colortex0,at,0).rgb;
    result=vec4(hnHeatRefraction(src,texcoord,texelFetch(depthtex0,at,0).r),1.0);
}
""", thermal, film)

            def render(image, time=0., immersed=0):
                hdr.write(image.tobytes())
                if film:
                    hdr.build_mipmaps()
                hdr.use(0)
                depth.use(1)
                return draw(colortex0=0, depthtex0=1, gbufferProjectionInverse=inverse.T,
                            gbufferModelViewInverse=np.eye(4), frameTimeCounter=time,
                            isEyeInWater=immersed)[:,:,:3]

            start = render(pixels)
            if not thermal:
                np.testing.assert_array_equal(start, pixels)
                continue
            np.testing.assert_array_equal(start[:32], pixels[:32])
            np.testing.assert_array_equal(start[:, :54], pixels[:, :54])
            np.testing.assert_array_equal(start[64:], pixels[64:])
            np.testing.assert_array_equal(start[:,106:109], pixels[:,106:109])
            self.assertLess(start[32:,109:,1].max(), 0.21)
            self.assertGreater(np.abs(start[32:48]-pixels[32:48]).mean(), 0.0005)
            self.assertGreater(np.abs(start-render(pixels,0.52)).max(), 0.002)
            np.testing.assert_array_equal(start, render(pixels,3600.0))
            np.testing.assert_array_equal(pixels, render(pixels,immersed=1))
            cool = pixels.copy()
            cool[:32] = (0.1,0.4,4.0)
            np.testing.assert_array_equal(cool, render(cool))


if __name__ == "__main__":
    unittest.main(verbosity=2)
