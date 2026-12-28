"""GPU checks for brick courses, cobbled walls and nailed boards."""
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl
import numpy as np


# Include exact mortar centerlines at both positive and negative block coordinates.
SIZE = (513, 257)
PROBE = """
uniform int kind;
uniform float pixel;
uniform bool authored, checker;
uniform int axis;
layout(location=0) out vec4 stone;
layout(location=1) out vec4 slope;
layout(location=2) out vec4 optical;
layout(location=3) out vec4 properties;
void main() {
    vec2 p=(gl_FragCoord.xy-0.5)/256.0-vec2(1,0.5);
    vec3 world=axis==0 ? vec3(1,p.y,p.x) : (axis==1 ? vec3(p.x,1,p.y) : vec3(p,1));
    vec3 face=vec3(0);
    face[axis]=1.0;
    vec3 n=face;
    float ao=1.0;
    vec3 base=vec3(0.25);
    if(checker && mod(dot(floor(16.0*p),vec2(1)),2.0)==0.0) base=vec3(0.05);
    optical=vec4(0.10,0.12,0.15,authored ? 0.32 : -1.0);
    properties=vec4(1,0,0,0.5);
    hnCraftedMaterial(kind,world,face,pixel,base,n,ao,optical,properties);
    stone=vec4(base,ao);
    slope=vec4(n,hnSurfaceHeight(kind,hnDepthPlane(kind,world,face))*hnDepthScale(kind));
}
"""


class MasonryChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        ctx = gl.create_standalone_context(require=330)
        cls.addClassCleanup(ctx.release)
        source = "#version 330 core\nuniform vec3 cameraPosition;\n"
        for name in ("settings", "math", "relief", "height", "crafted"):
            source += expand(ROOT/f"shaders/lib/{name}.glsl") + "\n"
        cls.ctx, cls.source = ctx, source
        cls.pg = ctx.program(vertex_shader=TRIANGLE, fragment_shader=source+PROBE)
        cls.vao = ctx.vertex_array(cls.pg, [])
        cls.targets = [ctx.texture(SIZE, 4, dtype="f4") for _ in range(4)]
        cls.fb = ctx.framebuffer(cls.targets)
        for obj in (cls.pg, cls.vao, *cls.targets, cls.fb):
            cls.addClassCleanup(obj.release)

    def draw(self, kind=165, pixel=0.002, axis=2, authored=False, checker=False):
        for name, value in dict(kind=kind, pixel=pixel, axis=axis, authored=authored,
                                checker=checker).items():
            self.pg[name].value = value
        self.fb.use()
        self.vao.render(vertices=3)
        planes = [np.frombuffer(t.read(), "f4").reshape(*SIZE[::-1], 4) for t in self.targets]
        self.assertTrue(np.isfinite(planes).all())
        return planes

    def test_running_bond(self):
        for kind, row, depth in ((165, 128, 0.018), (168, 64, 0.009), (169, 128, 0.018)):
            with self.subTest(material=kind):
                color, surface, optical, props = self.draw(kind)
                h = surface[..., 3]
                # Zero mesh offset is the middle of the height range.
                signed=h-0.5*(0.043 if kind==168 else 0.068)
                self.assertGreater(np.percentile(signed,80), .009)
                self.assertLess(signed[128].max(), -.011)
                # Across each second course the old head joint becomes the
                # center of a brick. Each bed stays continuous along the wall.
                x, y = 256, 128+row//2
                self.assertGreater(h[y, x+row]-h[y, x], depth)
                self.assertGreater(h[y-row, x]-h[y-row, x+row], depth)
                self.assertGreater(h[y, x+row]-h[128].max(), depth)
                self.assertGreater(color[y, x+row, 3], color[y, x, 3])
                self.assertLess(optical[y, x+row, 3], optical[y, x, 3])
                self.assertLess(props[y, x+row, 1], props[y, x, 1])
                # Opposite arrises catch the key from opposite directions.
                self.assertGreater(surface[y, x-row//8:x, 0].max(), 0.42)
                self.assertLess(surface[y, x:x+row//8, 0].min(), -0.42)

    def test_families_and_filtering(self):
        samples = {}
        for kind in range(165,170):
            color, surface, optical, props = self.draw(kind)
            for plane in (color, optical, props):
                self.assertGreaterEqual(plane.min(), 0)
                self.assertLessEqual(plane.max(), 1)
            np.testing.assert_allclose(np.linalg.norm(surface[..., :3], axis=-1), 1, atol=2e-6)
            self.assertGreater(surface[..., 2].min(), 0)
            far = self.draw(kind, pixel=0.25)[1]
            self.assertLess(far[..., :2].std(), 0.01)
            samples[kind] = (color[..., :3].mean(axis=(0,1)), surface[..., 3])
        stone, height = samples[165]
        moss, moss_height = samples[166]
        clay = samples[168][0]
        self.assertGreater(moss[1]/moss[0], 1.07)
        self.assertGreater(clay[0], 1.8*clay[1])
        self.assertLess(samples[169][0].mean(), 0.55*stone.mean())
        np.testing.assert_array_equal(height, moss_height)
        self.assertGreater(np.mean(samples[167][1] < height-0.01), 0.005)

    def test_cobbles_and_moss(self):
        rock, normal, finish, props = self.draw(187)
        green, covered, moss_finish, moss_props = self.draw(188)
        slate, darker, _, _ = self.draw(189)
        # Identical underlying stones for the three faces. Moss can grow
        # across the joints without moving either side of the same edge.
        for other in (covered, darker):
            np.testing.assert_array_equal(normal[..., 3], other[..., 3])
        height = normal[..., 3]
        gaps = height < .017
        peaks = height > .055
        self.assertGreater(gaps.mean(), .05)
        self.assertGreater(peaks.mean(), .30)
        self.assertGreater(rock[peaks, 3].mean(), rock[gaps, 3].mean()+.28)
        self.assertLess(finish[peaks, 3].mean(), finish[gaps, 3].mean()-.12)
        self.assertLess(props[peaks, 1].mean(), props[gaps, 1].mean()-.20)
        self.assertLess(slate[..., :3].mean(), .5*rock[..., :3].mean())
        moss = green[..., 1] > green[..., 0]*1.25
        self.assertGreater(moss.mean(), .12)
        self.assertGreater(moss[gaps].mean(), moss[peaks].mean()+.15)
        self.assertGreater(moss_finish[moss, 3].mean(), finish[moss, 3].mean())
        self.assertGreater(moss_props[moss, 1].mean(), props[moss, 1].mean())
        # The pixel-sized color variation must not reproduce an atlas seam.
        np.testing.assert_array_equal(self.draw(187, checker=True)[0], rock)

    def test_board_atlas_isolation_and_fallback(self):
        probe = """
uniform sampler2D stock;
layout(location=0) out vec4 pigment;
void main() {
    vec2 center=vec2(gl_FragCoord.x<2.0 ? 0.5 : 0.01,0.5);
    vec3 base=hnBoardStock(stock,center,vec3(1),vec3(0.25));
    pigment=vec4(base,1);
}
"""
        pg = self.ctx.program(vertex_shader=TRIANGLE, fragment_shader=self.source+probe)
        self.addCleanup(pg.release)
        vao = self.ctx.vertex_array(pg, [])
        self.addCleanup(vao.release)
        image = np.full((32, 32, 4), [1, 0, 1, 1], dtype="f4")
        image[8:24, 8:24] = [0.5, 0.25, 0, 1]
        tex = self.ctx.texture((32, 32), 4, image.tobytes(), dtype="f4")
        self.addCleanup(tex.release)
        tex.use(0)
        self.fb.use()
        vao.render(vertices=3)
        pixels = np.frombuffer(self.targets[0].read(), "f4").reshape(-1, 4)
        np.testing.assert_allclose(pixels[0], [.21404114, .05087609, 0, 1], atol=2e-6)
        np.testing.assert_array_equal(pixels[2], [.25, .25, .25, 1])
        image[9, 11, 3] = 0
        tex.write(image.tobytes())
        vao.render(vertices=3)
        pixels = np.frombuffer(self.targets[0].read(), "f4").reshape(-1, 4)
        np.testing.assert_array_equal(pixels[0], [.25, .25, .25, 1])

    def test_staggered_boards_and_iron(self):
        color, normal, optical, props = self.draw(128)
        h = normal[..., 3]
        self.assertLess(h[::64].max(), .006)
        self.assertGreater(np.percentile(h[32::64], 70), .020)
        self.assertLess(h[160, 256], h[160, 384]-.012)
        self.assertLess(h[96, 384], h[96, 256]-.012)
        self.assertLess(color[::64, :, 3].mean(), .55)
        iron = props[..., 0] > .7
        self.assertGreater(iron.mean(), .0003)
        self.assertLess(iron.mean(), .012)
        self.assertGreater(optical[iron, 0].min(), .27)
        self.assertLess(optical[iron, 3].mean(), .45)
        self.assertGreater(props[~iron, 1].mean(), props[iron, 1].mean()+.26)
        # Tangent relief has more variation across the fibres than along.
        self.assertGreater(normal[..., 1].std(), 1.45*normal[..., 0].std())
        self.assertLess(self.draw(128, pixel=.08)[3][..., 0].max(), .001)

    def test_crafted_orientation_fade_and_authored_maps(self):
        for kind in (128, 187, 188, 189):
            with self.subTest(material=kind):
                color, surface, optical, props = self.draw(kind)
                for plane in (color, optical, props):
                    self.assertGreaterEqual(plane.min(), 0)
                    self.assertLessEqual(plane.max(), 1)
                np.testing.assert_allclose(np.linalg.norm(surface[..., :3], axis=-1), 1, atol=2e-6)
                for axis, order in ((0, [2,1,0,3]), (1, [0,2,1,3])):
                    other = self.draw(kind, axis=axis)
                    np.testing.assert_allclose(surface, other[1][..., order], atol=2e-6)
                far = self.draw(kind, pixel=.25)[1]
                np.testing.assert_array_equal(far[..., :2], 0)
                masked, unchanged, finish, _ = self.draw(kind, authored=True)
                np.testing.assert_array_equal(masked[..., :3], .25)
                np.testing.assert_array_equal(unchanged[..., :2], 0)
                np.testing.assert_array_equal(finish[..., 3], np.float32(.32))

    def test_projection_and_sprite_isolation(self):
        wall = self.draw()
        for axis, order in ((0, [2,1,0,3]), (1, [0,2,1,3])):
            other = self.draw(axis=axis)
            np.testing.assert_allclose(wall[1], other[1][..., order], atol=2e-6)
            np.testing.assert_allclose(wall[0], other[0], atol=2e-6)
        # Dark lines baked into vanilla sprites cannot create a second bond.
        np.testing.assert_allclose(self.draw(checker=True)[0], wall[0], atol=1e-6)
        for args in (dict(authored=True), dict(kind=164)):
            color, surface, optical, props = self.draw(**args)
            for plane, expected in ((color, [0.25,0.25,0.25,1]), (surface[..., :3], [0,0,1]),
                                    (optical, [0.1,0.12,0.15,0.32 if args.get("authored") else -1]),
                                    (props, [1,0,0,0.5])):
                np.testing.assert_array_equal(plane, np.broadcast_to(np.asarray(expected,"f4"),plane.shape))


if __name__ == "__main__":
    unittest.main(verbosity=2)
