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
        material_data = np.zeros((128, 128, 4), dtype="f4")
        material_data[..., 3] = 0.04  # tagged lamp
        materials = ctx.texture((128, 128), 4, material_data.tobytes(), dtype="f4")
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
        for excluded in (0.0, 0.065):
            material_data[..., 3] = excluded
            materials.write(material_data.tobytes())
            np.testing.assert_array_equal(evaluate(3)[:, :3], 0)

    def test_diffuse_exchange(self):
        for samples in (22, 40):
            with self.subTest(samples=samples):
                self.check_diffuse_exchange(samples)

    def check_diffuse_exchange(self, samples):
        # An emissive strip separated from a +Z wall by an optional pillar.
        # Control RGB, tags and geometry independently of camera exposure.
        ctx = gl.create_standalone_context(require=330)
        self.addCleanup(ctx.release)
        source = f"""#version 330 core
#define HN_INDIRECT_SAMPLES {samples}
#define HN_TRACE_GI 0
uniform sampler2D depthtex1, opaque;
uniform mat4 gbufferProjectionInverse, gbufferModelView;
out vec4 result;
float hnLuma(vec3 c) {{ return dot(c,vec3(0.2126,0.7152,0.0722)); }}
""" + expand(ROOT / "shaders/lib/indirect.glsl") + """
void main() {
    vec2 uv=vec2(128.5/256.0);
    vec3 bounce;
    float ao;
    hnIndirect(opaque,uv,texelFetch(depthtex1,ivec2(128),0).r,vec3(0.0),ao,bounce);
    result=vec4(bounce,ao);
}
"""
        pg = ctx.program(vertex_shader=TRIANGLE, fragment_shader=source)
        vao = ctx.vertex_array(pg, [])
        fb = ctx.simple_framebuffer((1, 1), components=4, dtype="f4")
        for obj in (pg, vao, fb):
            self.addCleanup(obj.release)
        for key in ("gbufferProjectionInverse", "gbufferModelView"):
            pg[key].write(np.eye(4, dtype="f4").tobytes())
        textures = {}
        for unit, (name, channels) in enumerate((("depthtex1", 1), ("opaque", 3), ("colortex5", 4))):
            tex = ctx.texture((256, 256), channels, dtype="f4")
            self.addCleanup(tex.release)
            tex.use(unit)
            pg[name].value = unit
            textures[name] = tex

        def evaluate(rgb=1, pigment=0.81, tag=0.04, blocked=False, gap=0.05):
            z = np.full((256, 256), 0.2, "f4")
            z[:, 135:142] += gap
            if blocked:
                z[:, 130:135] = 0.4
            base = np.zeros((256, 256, 4), "f4")
            base[128, 128, :3] = np.sqrt(pigment)
            base[128, 128, 3] = 5/6
            base[:, 135:142, 3] = tag
            lit = np.zeros((256, 256, 3), "f4")
            lit[:, 135:142] = rgb
            textures["depthtex1"].write(z.tobytes())
            textures["opaque"].write(lit.tobytes())
            textures["colortex5"].write(base.tobytes())
            fb.use()
            vao.render(vertices=3)
            result = np.frombuffer(fb.read(components=4, dtype="f4"), "f4")
            self.assertTrue(np.all(np.isfinite(result)))
            return result[:3]

        white = evaluate()
        self.assertGreater(white.min(), 0)
        self.assertLess(white.max(), 0.81)
        np.testing.assert_allclose(white, white[0])
        np.testing.assert_allclose(evaluate(rgb=(1, 0, 0)), white*[1, 0, 0], atol=1e-6)
        pigment = np.array([0.49, 0.16, 0.04])
        np.testing.assert_allclose(evaluate(pigment=pigment), white*pigment/0.81, atol=1e-6)
        np.testing.assert_array_equal(evaluate(pigment=0), 0)
        np.testing.assert_array_equal(evaluate(blocked=True), 0)
        self.assertLess(evaluate(gap=0.45).max(), white.max())
        for invalid in (0.0, 0.065, 5/6):
            np.testing.assert_array_equal(evaluate(tag=invalid), 0)
        self.assertGreater(evaluate(tag=1.0).min(), 0)


if __name__ == "__main__":
    unittest.main(verbosity=2)
