"""Offscreen tests for a frozen pane with known camera and opaque depth."""
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl
from tools.optics_checks import planar_settings
import numpy as np


class IceChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        ctx = gl.create_standalone_context(require=330)
        cls.addClassCleanup(ctx.release)
        shader = lambda name: expand(ROOT / "shaders/lib" / (name + ".glsl"))
        src = "\n".join(("#version 330 core", "#define HN_OVERWORLD 1",
                         planar_settings(), shader("environment"),
                         "uniform sampler2D colortex4, depthtex1;",
                         shader("reflection"), shader("ice"), shader("relief"), """
in vec2 texcoord;
out vec4 result;
uniform bool pattern;
uniform int glacier;
uniform float pixelWidth;
void main() {
    vec3 front=vec3(2.0*texcoord-1.0,-2.0);
    vec3 face=vec3(0,0,1);
    if(glacier>=4) {
        vec3 pos=front*6.0-cameraPosition;
        if(glacier<6) {
            vec3 base=vec3(0.84), n;
            vec4 optical;
            hnSnow(pos,face,pixelWidth,base,n,optical);
            result=glacier==4 ? vec4(base,optical.a) : vec4(n,optical.a);
        } else {
            result=vec4(hnStrata(pos,vec3(0.5),pixelWidth,glacier==7),1.0);
        }
    } else if(glacier!=0) {
        vec3 block=glacier==1 ? vec3(0,1,0) : face;
        vec3 base=vec3(0.33,0.47,0.79), n;
        vec4 optical;
        float through;
        hnGlacier(front*6.0-cameraPosition,block,pixelWidth,base,n,optical,through);
        result=glacier==3 ? vec4(n,through) : vec4(base,optical.a);
    } else if(pattern) {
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

    def draw(self, distance=3.0, source=1.0, camera=None, glacier=0, footprint=0.03):
        self.p["glacier"].value = glacier
        self.p["pixelWidth"].value = footprint
        self.p["pattern"].value = camera is not None
        self.p["cameraPosition"].value = camera or (0, 0, 0)
        self.depth.write(np.full((self.size, self.size), 1.0 - 0.125 / distance, "f4"))
        self.color.write(np.full((self.size, self.size, 3), source, "f4"))
        self.target.use()
        self.vao.render(vertices=3)
        frame = np.frombuffer(self.output.read(), "f4").reshape(self.size, self.size, 4)
        self.assertTrue(np.isfinite(frame).all())
        return frame

    def test_snow_grains(self):
        crust=self.draw(glacier=4)
        slopes=self.draw(glacier=5)
        moved=self.draw(glacier=4,camera=(-2.25,2.625,15.5))
        far=self.draw(glacier=5,footprint=0.3)
        np.testing.assert_allclose(crust,moved,atol=1e-5)
        np.testing.assert_allclose(np.linalg.norm(slopes[...,:3],axis=-1),1.0,atol=2e-6)
        self.assertGreater(crust[...,2].mean(),crust[...,0].mean())
        self.assertGreater(crust[...,3].std(),0.025)
        np.testing.assert_allclose(far[...,3],0.65,atol=1e-6)
        self.assertLess(far[...,0].std(),slopes[...,0].std())

    def test_layered_rock(self):
        rock=self.draw(glacier=6)
        sand=self.draw(glacier=7)
        moved=self.draw(glacier=6,camera=(8.25,-31.875,-12.25))
        np.testing.assert_allclose(rock,moved,atol=1e-5)
        self.assertGreater(rock[...,0].std(),0.05)
        self.assertLess(sand[...,0].std(),0.5*rock[...,0].std())
        self.assertGreater(rock.min(),0.0)
        self.assertLess(rock[...,:3].max(),1.0)

    def test_frozen_caps_and_faces(self):
        cap=self.draw(glacier=1)
        wall=self.draw(glacier=2)
        moved=self.draw(glacier=2,camera=(-16.125,8.375,42.5))
        np.testing.assert_allclose(wall,moved,atol=1e-5)
        self.assertGreater(cap[...,0].mean(),wall[...,0].mean()*2)
        self.assertGreater(wall[...,1].mean(),wall[...,0].mean()*2)
        self.assertGreater(cap[...,3].mean(),wall[...,3].mean()+0.1)
        self.assertGreater(wall[...,3].std(),0.03)
        for view in (cap,wall):
            self.assertGreaterEqual(view.min(),0.0)
            self.assertLessEqual(view.max(),1.0)

    def test_glacier_slope_fades_with_distance(self):
        near=self.draw(glacier=3)
        far=self.draw(glacier=3,footprint=0.45)
        np.testing.assert_allclose(np.linalg.norm(near[...,:3],axis=-1),1.0,atol=1e-6)
        self.assertGreater(near[...,0].std(),0.01)
        np.testing.assert_array_equal(far[...,:2],0.0)
        self.assertGreaterEqual(near[...,3].min(),0.0)
        self.assertLessEqual(near[...,3].max(),0.46+1e-6)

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
