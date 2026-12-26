"""Focused GPU checks for the local diffuse ray marcher."""

from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl
import numpy as np


class TransportChecks(unittest.TestCase):
    def test_local_donor_and_screen_miss(self):
        ctx = gl.create_standalone_context(require=330)
        self.addCleanup(ctx.release)
        source = """#version 330 core
#define HN_INDIRECT_SAMPLES 0
#define HN_REFLECT_STEPS 16
uniform sampler2D depthtex1;
uniform sampler2D opaque;
uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferModelView;
uniform mat4 gbufferModelViewInverse;
uniform vec3 cameraPosition;
uniform int isEyeInWater;
in vec2 texcoord;
out vec4 sampleRGB;
float hnLuma(vec3 v) { return dot(v,vec3(0.2126,0.7152,0.0722)); }
float hnHash(vec2 v) { return fract(sin(dot(v,vec2(12.9,78.2)))*4317.0); }
"""
        for name in ("indirect", "reflection", "transport"):
            source += expand(ROOT / f"shaders/lib/{name}.glsl") + "\n"
        source += """
void main() {
    vec3 origin=vec3(0.0,0.0,-2.0);
    vec3 ray=texcoord.x<0.5 ? normalize(vec3(0.12,0.0,-1.0))
                           : normalize(vec3(1.0,0.0,0.43));
    sampleRGB=vec4(hnTransportRay(opaque,origin,ray,vec2(0.5),ivec2(128)),1.0);
}
"""
        pg = ctx.program(vertex_shader=TRIANGLE, fragment_shader=source)
        vao = ctx.vertex_array(pg, [])
        target = ctx.texture((2, 1), 4, dtype="f4")
        fb = ctx.framebuffer([target])
        a, b = 10, 1 / 128
        inv = np.array(
            [[1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 0, -1], [0, 0, (b-a)/2, (b+a)/2]],
            dtype="f4",
        )
        pg["gbufferProjectionInverse"].write(inv.T.tobytes())
        depth = ctx.texture((128, 128), 1, dtype="f4")
        donor = np.full((128, 128, 3), (0.8, 0.12, 0.03), dtype="f4")
        radiance = ctx.texture((128, 128), 3, donor.tobytes(), dtype="f4")
        materials = ctx.texture((128, 128), 4, np.zeros((128, 128, 4), dtype="f4").tobytes(), dtype="f4")
        for unit, (name, texture) in enumerate(
            (("depthtex1", depth), ("opaque", radiance), ("colortex5", materials))
        ):
            texture.use(unit)
            pg[name].value = unit
        for obj in (pg, vao, target, fb, depth, radiance, materials):
            self.addCleanup(obj.release)

        def evaluate(distance):
            depth.write(np.full((128, 128), (a-1/distance)/(a-b), dtype="f4").tobytes())
            fb.use()
            vao.render(vertices=3)
            return np.frombuffer(target.read(), dtype="f4").reshape(2, 4)

        wall = evaluate(3)
        self.assertTrue(np.isfinite(wall).all())
        self.assertGreater(wall[0, 0], 0.48)
        self.assertGreater(wall[0, 0], wall[0, 1])
        np.testing.assert_array_equal(wall[1, :3], 0)
        for skipped in (2, 128):
            np.testing.assert_array_equal(evaluate(skipped)[:, :3], 0)


if __name__ == "__main__":
    unittest.main(verbosity=2)
