"""GPU checks for running bond, projected relief and the five native masonry finishes."""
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
    hnMasonryMaterial(kind,world,face,pixel,base,n,ao,optical,properties);
    stone=vec4(base,ao);
    slope=vec4(n,hnMasonryHeight(kind,p)*hnMasonryDepth(kind));
}
"""


class MasonryChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        ctx = gl.create_standalone_context(require=330)
        cls.addClassCleanup(ctx.release)
        source = "#version 330 core\nuniform vec3 cameraPosition;\n"
        for name in ("settings", "math", "masonry"):
            source += expand(ROOT/f"shaders/lib/{name}.glsl") + "\n"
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
