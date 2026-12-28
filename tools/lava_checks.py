"""Run the terrain fragment program on original flat receivers in a GL context."""
from pathlib import Path
import re
import sys
import unittest
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl
from tools.surface_fixture import foundry_texture


VERT = TRIANGLE.replace("void main()", """
uniform int block;
uniform bool wall;
uniform vec3 cameraPosition;
out vec2 atlas,illumination;
out vec4 tint;
out vec3 relativePos,faceNormal;
flat out int material;
flat out vec2 atlasMidpoint,atlasHalfTile;
void main()""").replace("gl_Position=", """
    atlas=texcoord;
    atlasMidpoint=atlasHalfTile=vec2(0.5);
    tint=vec4(1.0);
    material=block;
    illumination=vec2(1.0,0.0);
    vec2 uv=(texcoord-0.5)*vec2(16.0,8.0);
    relativePos=(wall ? vec3(uv,-4.0) : vec3(uv.x,-4.0,uv.y))-cameraPosition;
    faceNormal=wall ? vec3(0,0,1) : vec3(0,1,0);
    gl_Position=""")


class LavaChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.ctx=gl.create_standalone_context(require=430)
        cls.addClassCleanup(cls.ctx.release)
        cls.foundry=foundry_texture(cls.ctx)
        cls.addClassCleanup(cls.foundry.release)

    def fixture(self, detail=2, grid=16, diagnostic=0, intensity=1.0, surface=1):
        src=expand(ROOT/"shaders/program/scene.frag.glsl")
        settings=dict(HN_LAVA_DETAIL=detail,HN_GRID=grid,HN_LAVA_INTENSITY=intensity,
                      HN_DIAGNOSTIC=diagnostic,HN_LABPBR=0,HN_SURFACE_DETAIL=surface)
        for key,value in settings.items():
            src=re.sub(r"^#define "+key+r" \S+",f"#define {key} {value}",src,flags=re.M)
        src=src.replace("gl_FragData[0]","lit").replace("gl_FragData[1]","receiverOut")
        frag="""#version 330 core
#define HN_NETHER 1
#define HN_TERRAIN 1
layout(location=0) out vec4 lit;
layout(location=1) out vec4 receiverOut;
"""+src
        p=self.ctx.program(vertex_shader=VERT,fragment_shader=frag)
        vao=self.ctx.vertex_array(p,[])
        a,b=[self.ctx.texture((512,256),4,dtype="f4") for _ in range(2)]
        target=self.ctx.framebuffer((a,b))
        texture=self.ctx.texture((1,1),4,dtype="f4")
        texture.use(0)
        if "hnFoundry" in p:
            p["hnFoundry"].value=1
            self.foundry.use(1)
        for item in (p,vao,a,b,target,texture):
            self.addCleanup(item.release)

        def render(block=102,wall=False,time=0,eye=(0,0,0),rgb=(1.0,0.39,0.04)):
            texture.write(np.array([*rgb,1],dtype="f4").tobytes())
            for key,value in dict(block=block,wall=wall,cameraPosition=eye,
                                  frameTimeCounter=time).items():
                if key in p:
                    p[key].value=value
            target.use()
            vao.render(vertices=3)
            lit,tag=[np.frombuffer(t.read(),"f4").reshape(256,512,4) for t in (a,b)]
            self.assertTrue(np.isfinite(lit).all() and np.isfinite(tag).all())
            return lit[:,:,:3],tag
        return render

    def test_motion_and_crust(self):
        for detail in (1,2):
            render=self.fixture(detail=detail)
            lake,tag=render()
            low,high=np.percentile(lake[:,:,0],[5,95])
            self.assertLess(low,0.75)
            self.assertGreater(high,3.0)
            self.assertTrue(np.all(lake[:,:,0] > lake[:,:,1]))
            self.assertGreater(lake[:,:,1].max(),0.5)
            self.assertTrue(np.all(tag[:,:,3]==0))
            self.assertGreater(np.corrcoef(lake[:,:,0].ravel(),tag[:,:,0].ravel()**2)[0,1],0.999)
            moved,_=render(time=3)
            self.assertGreater(np.abs(moved-lake).mean(),0.06)
            print(f"Detail {detail} lake red 5th and 95th percentiles {low:.3f}, {high:.3f}")

    def test_thermal_range_and_clock_wrap(self):
        # Read linear source radiance directly from the molten GI tag.
        # Wall and lake should contain cold rafts, yellow channels and a
        # small population of fresh, pale ruptures without losing red detail.
        render=self.fixture(detail=1)
        for wall in (False,True):
            def source(t):
                return 8.0*render(wall=wall,time=t)[1][:,:,:3]**2
            start=source(0)
            red,green,blue=start.transpose(2,0,1)
            self.assertLess(red.max(),7.99)
            self.assertGreater((red<0.22).mean(),0.08)
            self.assertGreater((green>0.72).mean(),0.04)
            self.assertTrue(0.002<(blue>0.33).mean()<0.09)
            # Check both sides of Iris's hour reset. Individual folds travel
            # freely, while the whole pool's output stays roughly balanced.
            np.testing.assert_array_equal(start,source(3600))
            prev=source(3599.984375)
            nxt=source(0.015625)
            step=np.abs(start-nxt).mean()
            self.assertLess(np.abs(start-prev).mean(),1.5*step)
            moved=source(0.5)
            self.assertGreater(np.abs(start-moved).mean(),max(0.10,step*6.0))
            self.assertLess(abs(moved.mean()/start.mean()-1.0),0.08)

    def test_downward_fall(self):
        render=self.fixture(grid=0)
        start,_=render(wall=True)
        end,_=render(wall=True,time=0.5)
        # Y increases upward in the framebuffer. Compare a 0.68 block
        # downward translation with an equally fast upward translation.
        down=np.abs(start[22:]-end[:-22]).mean()
        up=np.abs(start[:-22]-end[22:]).mean()
        self.assertLess(down,up*0.45)

    def test_static_magma_and_world_lock(self):
        render=self.fixture()
        _,fixed=render(113)
        _,later=render(113,time=424,eye=(-2.125,1.5,-0.375))
        np.testing.assert_allclose(fixed,later,atol=1e-5)
        self.assertGreater(fixed[:,:,0].std(),0.01)
        _,lake=render()
        _,panned=render(eye=(-2.125,1.5,-0.375))
        np.testing.assert_allclose(lake,panned,atol=1e-5)
        self.assertGreater(np.mean(abs(lake[:,0::2]-lake[:,1::2])),0.001)
        # The original block grid is still available independently of lava complexity.
        _,gridded=self.fixture(surface=0)()
        np.testing.assert_allclose(gridded[:,0::2],gridded[:,1::2],atol=1e-5)

    def test_other_materials_and_atlas(self):
        render=self.fixture()
        # Lamps can donate to diffuse GI, but cannot receive it or be
        # mistaken for molten radiance (RGB with zero alpha).
        for block in (104,108,122,123):
            _,tag=render(block)
            np.testing.assert_array_equal(tag[:,:,:3],0.0)
            np.testing.assert_allclose(tag[:,:,3],0.04,atol=1e-6)
        _,stone=render(110)
        self.assertTrue(np.all(stone[:,:,3]==0.5))
        _,blue=render(rgb=(0.04,0.21,0.9))
        self.assertTrue(np.all(blue[:,:,2]>blue[:,:,0]))
        _,atlas=self.fixture(detail=0)()
        self.assertLess(atlas[:,:,0].std(),1e-5)
        _,normal=render()
        _,half=self.fixture(intensity=0.5)()
        np.testing.assert_allclose(half**2,0.5*normal**2,atol=1e-5)

    def test_direct_diagnostic_has_no_emission(self):
        lit,_=self.fixture(diagnostic=6)()
        self.assertTrue(np.all(lit==0))


if __name__=="__main__":
    unittest.main(verbosity=2)
