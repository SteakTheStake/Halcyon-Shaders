"""GPU probes for the shared procedural height field and generated LabPBR inputs."""
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl
import numpy as np


SIZE = 65  # include both exact tile borders and the optical axis
PROBE = """
uniform int kind;
uniform vec3 origin, pigment;
uniform float footprint, authored;
uniform bool singular;
layout(location=0) out vec4 offsetUV;
layout(location=1) out vec4 reference;
layout(location=2) out vec4 optical;
layout(location=3) out vec4 properties;
layout(location=4) out vec4 normalAO;
layout(location=5) out vec4 color;

float heightAt(vec3 p) {
    return hnSurfaceHeight(kind,hnDepthPlane(kind,p,vec3(0,0,1)));
}
void main() {
    const vec3 face=vec3(0,0,1);
    const vec2 mid=vec2(0.21875,0.59375), radius=vec2(0.03125,0.015625);
    vec2 local=(gl_FragCoord.xy-0.5)/64.0-0.5;
    vec3 point=origin+vec3(local,0.0);
    // Anisotropic, mirrored UVs on a skewed screen-space basis.
    vec2 tile=2.0*radius*vec2(-1,1);
    vec2 start=mid+local*tile, uv=start;
    vec3 dx=vec3(0.003,0.001,0);
    vec3 dy=singular ? dx : vec3(-0.0005,0.002,0);
    vec3 hit=hnParallax(kind,point,face,footprint,mid,radius,
                        dx,dy,tile*dx.xy,tile*dy.xy,uv);
    offsetUV=vec4((hit-point).xy,(uv-start)/tile);

    // Compare to the displaced mesh at this hit, independent of the
    // parallax loop. This projection assumes an oblique +Z wall in focus.
    vec3 world=hnDepthWorld(hit);
    float depth=(heightAt(world)-0.5)*hnDepthScale(kind)*hnDepthFade(point,start,mid,radius);
    // Take a binary-exact finite difference after the large-coordinate rebase.
    const vec3 stepU=vec3(1,0,0)/1024.0, stepV=vec3(0,1,0)/1024.0;
    vec2 slope=vec2(heightAt(world+stepU)-heightAt(world-stepU),
                    heightAt(world+stepV)-heightAt(world-stepV))*512.0;
    reference=vec4(point.xy*(depth/point.z),slope*hnDepthScale(kind));

    vec3 n=face, base=pigment;
    float ao=0.83;
    optical=vec4(0.33,0.17,0.24,authored);
    properties=vec4(0.83,0.26,0.31,0.68);
    hnGeneratedMaterial(kind,hit,face,footprint,base,n,ao,optical,properties);
    normalAO=vec4(n,ao);
    color=vec4(base,1);
}
"""


class GeneratedChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        ctx = gl.create_standalone_context(require=330)
        cls.addClassCleanup(ctx.release)
        src = "#version 330 core\nuniform vec3 cameraPosition;\n"
        for name in ("settings", "math", "relief", "height", "generated"):
            src += expand(ROOT / f"shaders/lib/{name}.glsl") + "\n"
        cls.pg = ctx.program(vertex_shader=TRIANGLE, fragment_shader=src + PROBE)
        cls.vao = ctx.vertex_array(cls.pg, [])
        cls.targets = [ctx.texture((SIZE, SIZE), 4, dtype="f4") for _ in range(6)]
        cls.fb = ctx.framebuffer(cls.targets)
        for obj in (cls.pg, cls.vao, *cls.targets, cls.fb):
            cls.addClassCleanup(obj.release)

    def sample(self, kind=115, origin=(1.8, 0.25, -2), footprint=0.002,
               pigment=(0.27, 0.27, 0.27), authored=-1.0, singular=False):
        self.pg["cameraPosition"].value = (3.5, 69.125, -2.75)
        self.pg["kind"].value = kind
        self.pg["origin"].value = origin
        self.pg["footprint"].value = footprint
        self.pg["pigment"].value = pigment
        self.pg["authored"].value = authored
        self.pg["singular"].value = singular
        self.fb.use()
        self.vao.render(vertices=3)
        planes = [np.frombuffer(t.read(), "f4").reshape(SIZE, SIZE, 4) for t in self.targets]
        self.assertTrue(np.isfinite(planes).all())
        return planes

    def test_pom_and_mesh_agree(self):
        for kind in (110, 111, 115, 138, 151):
            with self.subTest(material=kind):
                shift, expected, _, _, normals, _ = self.sample(kind)
                self.assertGreater(np.abs(shift[..., :2]).max(), 0.001)
                np.testing.assert_allclose(shift[..., :2], shift[..., 2:], atol=3e-6)
                error = np.linalg.norm(shift[..., :2]-expected[..., :2], axis=-1)
                self.assertLess(np.percentile(error, 99), 0.0005)
                # The tangent slope of the mesh should match the procedural normal.
                slope = -normals[..., :2]/normals[..., 2:3]
                self.assertLess(np.percentile(np.abs(slope-expected[..., 2:]), 99), 0.004)

    def test_course_ray_matches_shared_mesh(self):
        for kind in (128, 187, 188, 189):
            with self.subTest(material=kind):
                shift, target, *_ = self.sample(kind, origin=(.84, .12, -2.))
                np.testing.assert_allclose(shift[..., :2], shift[..., 2:], atol=3e-6)
                error = np.linalg.norm(shift[..., :2]-target[..., :2], axis=-1)
                self.assertLess(np.percentile(error, 98), .001)
                self.assertGreater(np.max(np.abs(shift)), .003)

    def test_tile_seams_and_fades(self):
        shift = self.sample()[0]
        np.testing.assert_array_equal(shift[[0, -1], :, :], 0)
        np.testing.assert_array_equal(shift[:, [0, -1], :], 0)
        local = np.arange(SIZE)/(SIZE-1)
        uv = np.stack(np.meshgrid(local, local), axis=-1)+shift[..., 2:]
        self.assertGreaterEqual(uv.min(), 0)
        self.assertLessEqual(uv.max(), 1)
        normal = self.sample(origin=(0, 0, -1))[0]
        np.testing.assert_array_equal(normal[SIZE//2, SIZE//2], 0)
        self.assertGreater(abs(self.sample(origin=(5, 1, -11))[0]).max(), 0.001)
        for args in (dict(origin=(5, 1, -18)), dict(footprint=0.022), dict(singular=True),
                     dict(origin=(2, 0, -0.04)), dict(origin=(1.5, 0, 2))):
            with self.subTest(args=args):
                np.testing.assert_array_equal(self.sample(**args)[0], 0)

    def test_optical_families(self):
        samples = {}
        for kind in (110, 111, 112, 114, 115, 126, 128, 135, 136, 138, 139, 140, 144, *range(150, 165)):
            with self.subTest(material=kind):
                _, _, optical, props, normals, base = self.sample(kind)
                self.assertGreater(optical.min(), 0)
                self.assertLessEqual(optical.max(), 1)
                self.assertGreaterEqual(props.min(), 0)
                self.assertLessEqual(props.max(), 1)
                np.testing.assert_array_equal(props[..., [0, 3]], 0)
                np.testing.assert_allclose(np.linalg.norm(normals[..., :3], axis=-1), 1, atol=2e-6)
                self.assertGreater(normals[..., 2:].min(), 0)
                self.assertLessEqual(normals[..., 3].max(), np.float32(0.83))
                self.assertGreater(base.min(), 0)
                samples[kind] = np.r_[optical[..., 3].mean(), props[0, 0, 1:3]]
        # Rough bark, smooth stripped timber, polished quartz and fibrous wool.
        self.assertGreater(samples[115][0], samples[144][0]+0.15)
        self.assertGreater(samples[115][1], samples[139][1])
        self.assertGreater(samples[110][0], samples[151][0]+0.2)
        self.assertGreater(samples[111][1], samples[158][1])
        self.assertGreater(samples[153][2], samples[111][2])
        ore = self.sample(150, pigment=(0.52, 0.18, 0.05))[2]
        self.assertLess(ore[..., 3].mean(), samples[150][0]-0.2)

    def test_preserve_authored(self):
        for alpha in (0.0, 0.71):
            # Use wool, which would also affect albedo and the fine normal.
            _, _, optical, props, normals, base = self.sample(153, authored=alpha)
            for plane, expected in ((optical, [0.33, 0.17, 0.24, alpha]),
                                    (props, [0.83, 0.26, 0.31, 0.68]),
                                    (normals, [0, 0, 1, 0.83]),
                                    (base, [0.27, 0.27, 0.27, 1])):
                np.testing.assert_array_equal(plane, np.broadcast_to(np.array(expected, "f4"), plane.shape))


if __name__ == "__main__":
    unittest.main(verbosity=2)
