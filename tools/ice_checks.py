"""Offscreen tests for a frozen pane with known camera and opaque depth."""
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl
import numpy as np


class IceChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        ctx = gl.create_standalone_context(require=330)
        cls.addClassCleanup(ctx.release)
        shader = lambda name: expand(ROOT / "shaders/lib" / (name + ".glsl"))
        src = "\n".join(("#version 330 core", "#define HN_OVERWORLD 1",
                         shader("settings"), shader("environment"),
                         "uniform sampler2D colortex4, depthtex1;",
                         shader("reflection"), shader("ice"), """
in vec2 texcoord;
out vec4 result;
uniform bool pattern;
void main() {
    vec3 front=vec3(2.0*texcoord-1.0,-2.0);
    vec3 face=vec3(0,0,1);
    if(pattern) {
        vec2 slope;
        vec2 detail=hnIceDetail(front-cameraPosition,face,1.0/16.0,slope);
        result=vec4(detail,slope);
    } else {
        result=vec4(hnIce(front,face,vec3(0.9),vec3(0.0),texcoord),1.0);
    }
}
"""))
        p = ctx.program(vertex_shader=TRIANGLE, fragment_shader=src)
        cls.size = n = 256
        cls.vao = ctx.vertex_array(p, [])
        cls.depth = ctx.texture((n, n), 1, dtype="f4")
        cls.color = ctx.texture((n, n), 3, dtype="f4")
        cls.output = ctx.texture((n, n), 4, dtype="f4")
        cls.target = ctx.framebuffer([cls.output])
        for resource in (p, cls.vao, cls.depth, cls.color, cls.output, cls.target):
            cls.addClassCleanup(resource.release)
        cls.p = p
        cls.depth.use(0)
        cls.color.use(1)
        p["depthtex1"].value = 0
        p["colortex4"].value = 1
        p["gbufferModelView"].write(np.eye(4, dtype="f4"))
        # Infinite far plane and near=0.125. 1/depth in blocks = 8*(1-z).
        inv = np.array([[0.5,0,0,0],[0,0.5,0,0],[0,0,0,-1],[0,0,-4,4]], "f4")
        p["gbufferProjectionInverse"].write(inv.T.copy())

    def draw(self, distance=3.0, source=1.0, camera=None):
        self.p["pattern"].value = camera is not None
        self.p["cameraPosition"].value = camera or (0, 0, 0)
        self.depth.write(np.full((self.size, self.size), 1.0 - 0.125 / distance, "f4"))
        self.color.write(np.full((self.size, self.size, 3), source, "f4"))
        self.target.use()
        self.vao.render(vertices=3)
        frame = np.frombuffer(self.output.read(), "f4").reshape(self.size, self.size, 4)
        self.assertTrue(np.isfinite(frame).all())
        return frame

    def test_transmission(self):
        thin = self.draw(2.1)[:, :, :3].mean(axis=(0, 1))
        thick = self.draw(3.0)[:, :, :3].mean(axis=(0, 1))
        print("Thin and thick RGB transmission", thin.round(4), thick.round(4))
        self.assertTrue((thin > thick).all())
        self.assertTrue(0.1 < thick[0] < thick[1] < thick[2] < 0.92)
        self.assertEqual(float(self.draw(source=0.0)[:, :, :3].max()), 0.0)

    def test_occlusion(self):
        # Put a very bright stripe in front of the ice, then on the sky.
        # It must never enter a neighboring ray's transmitted color.
        n = self.size
        image = np.zeros((n, n, 3), "f4")
        stripe = np.s_[:, 60:63]
        image[stripe] = 50.0
        for depth in (1.0, np.inf):
            d = np.full((n, n), 3.0, "f4")
            d[stripe] = depth
            frame = self.draw(d, image)
            frame = frame.copy()
            frame[stripe] = 0.0
            self.assertEqual(float(frame[:, :, :3].max()), 0.0)
        # Put the same stripe behind ice to prove refracted samples contribute.
        behind = self.draw(3.0, image)[:, :, 0]
        self.assertGreater(float(behind[:, :60].max()), 0.5)
        self.assertGreater(np.count_nonzero(behind > 0.1), 3*n)

    def test_world_lock(self):
        detail = self.draw(camera=(0.0, 0.0, 0.0))
        moved = self.draw(camera=(-5.125, 8.375, -0.625))
        np.testing.assert_allclose(detail, moved, atol=1e-5)
        self.assertGreater(float(detail[:, :, 0].max()), 0.1)
        self.assertGreater(float(detail[:, :, 1].max()), 0.1)


if __name__ == "__main__":
    unittest.main(verbosity=2)
