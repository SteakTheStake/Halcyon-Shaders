"""Probe capillary slopes and whitewater masks independently of lighting."""

from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import expand, gl
import numpy as np


class SurfChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.ctx = gl.create_standalone_context(require=330)
        cls.addClassCleanup(cls.ctx.release)
        target = cls.ctx.simple_framebuffer((1, 1))
        cls.addClassCleanup(target.release)
        target.use()

    def probe(self, layers=5, detail=1.0, foam=1.0, strength=1.0):
        source = f"""#version 330 core
#define HN_GRID 16
#define HN_WAVE_LAYERS {layers}
#define HN_WAVE_STRENGTH {strength}
#define HN_CAPILLARY {detail}
#define HN_FOAM {foam}
uniform vec3 cameraPosition;
uniform vec4 weather;
uniform vec4 surface;
{expand(ROOT / "shaders/lib/math.glsl")}
{expand(ROOT / "shaders/lib/surf.glsl")}
out vec2 ripple;
out vec3 whitewater;
void main() {{
    // Eight blocks square at the default 16 samples per block.
    vec2 p=(vec2(gl_VertexID%128,gl_VertexID/128)-63.5)/16.0;
    vec2 tilt=vec2(0.13,-0.23);
    ripple=hnCapillaries(p,weather.x,weather.y,tilt,weather.z);
    whitewater=hnSeaFoam(p,weather.x,weather.y,tilt,surface.x,surface.y,
                         surface.z,surface.w,weather.z,weather.w);
}}
"""
        pg = self.ctx.program(vertex_shader=source, varyings=["ripple", "whitewater"])
        vao = self.ctx.vertex_array(pg, [])
        output = self.ctx.buffer(reserve=128*128*5*4)
        for obj in (pg, vao, output):
            self.addCleanup(obj.release)

        def draw(time=1.25, footprint=0.03125, wind=1.0, rain=0.0,
                 head=0.56, curl=0.34, coast=0.0, sea=1.0):
            if "weather" in pg:
                pg["weather"].value = (time, footprint, wind, rain)
            if "surface" in pg:
                pg["surface"].value = (head, curl, coast, sea)
            vao.transform(output, mode=gl.POINTS, vertices=128*128)
            data = np.frombuffer(output.read(), "f4").reshape(-1, 5)
            self.assertTrue(np.isfinite(data).all())
            self.assertGreaterEqual(data[:, 2:].min(), 0.0)
            self.assertLessEqual(data[:, 2:].max(), 1.0)
            return data[:, :2], data[:, 2:]

        return draw

    def test_capillary_bands(self):
        previous = None
        for layers in (2, 3, 4, 5, 6):
            with self.subTest(layers=layers):
                draw = self.probe(layers=layers)
                near, _ = draw(footprint=0.005)
                far, _ = draw(footprint=0.5)
                self.assertGreater(near.std(axis=0).min(), 0.01)
                self.assertLess(far.std(), near.std()*0.1)
                if layers in (3, 5, 6):
                    self.assertGreater((near-previous).std(), 0.003)
                previous = near
        draw = self.probe()
        normal, _ = draw()
        self.assertGreater((normal-draw(time=1.6)[0]).std(), 0.01)
        np.testing.assert_allclose(draw(wind=0.5)[0], normal*0.5, atol=1e-6)
        np.testing.assert_array_equal(self.probe(detail=0.0)()[0], 0)
        print(f"Capillary slope RMS at six layers, near {np.sqrt((near**2).mean()):.5f}, "
              f"far {np.sqrt((far**2).mean()):.5f}")

    def test_whitewater(self):
        draw = self.probe()
        _, fair = draw()
        _, storm = draw(rain=1.0)
        _, crest = draw(head=0.98, curl=0.9)
        _, shore = draw(sea=0.0, coast=1.0, head=0.0, curl=0.0)
        self.assertGreater(shore[:, 0].mean(), 0.04)
        self.assertGreater(storm[:, 0].mean(), fair[:, 0].mean()+0.01)
        self.assertGreater(storm[:, 1].mean(), fair[:, 1].mean())
        self.assertGreater(crest[:, 2].mean(), storm[:, 2].mean())
        self.assertGreater(shore[:, 0].std(), 0.1)
        self.assertGreater(np.abs(storm-draw(time=2.0, rain=1.0)[1]).mean(), 0.02)
        for label, values in (("fair", fair), ("storm", storm), ("crest", crest), ("shore", shore)):
            print(f"{label} mean cover {values[:, 0].mean():.2%}, "
                  f"bubble mask {values[:, 1].mean():.2%}, breaker mask {values[:, 2].mean():.2%}")

    def test_calm_and_extreme_controls(self):
        draw = self.probe()
        for kwargs in (dict(sea=0.0), dict(head=0.0, curl=0.0), dict(wind=0.0),
                       dict(footprint=0.6, rain=1.0)):
            np.testing.assert_array_equal(draw(**kwargs)[1], 0)
        for switch in ("foam", "strength"):
            np.testing.assert_array_equal(self.probe(**{switch: 0.0})(coast=1.0, rain=1.0)[1], 0)
        _, peak = self.probe(layers=6, foam=2.0, strength=2.0, detail=2.0)(
            head=1.0, curl=1.0, coast=1.0, rain=1.0, footprint=0.0)
        self.assertGreater(peak[:, 0].max(), 0.9)


if __name__ == "__main__":
    unittest.main(verbosity=2)
