"""Synthetic LabPBR texture and geometry tests for the real fragment libraries."""
from pathlib import Path
import sys
import unittest
import numpy as np

ROOT=Path(__file__).resolve().parents[1]
sys.path[:0]=[str(ROOT),str(ROOT/"out"/"qa-deps")]
from tools import optics_checks
from tools.study import gl


class MaterialChecks(unittest.TestCase):
    probe=optics_checks.OpticsChecks.probe

    @classmethod
    def setUpClass(cls):
        cls.ctx=gl.create_standalone_context(require=430)
        cls.addClassCleanup(cls.ctx.release)
        cls.header="""#version 330 core
in vec2 texcoord;
layout(location=0) out vec4 rgb;
"""

    def bind(self,p,key,data,slot):
        data=np.asarray(data,dtype=np.uint8)
        tex=self.ctx.texture((len(data),1),4,data.tobytes())
        self.addCleanup(tex.release)
        tex.filter=(gl.NEAREST,gl.NEAREST)
        tex.use(slot)
        p[key].value=slot

    def test_each_packed_code(self):
        p,draw=self.probe((256,3),["labpbr"],"""
void main(){
    vec3 n=vec3(0,0,1);
    float ao=1.0;
    vec4 optical, props;
    bool authored=hnLabMaterial(texcoord,vec2(0),vec2(0),vec3(0.4,0.2,0.1),
                                mat3(1),n,ao,optical,props);
    rgb=gl_FragCoord.y<1.0 ? optical : gl_FragCoord.y<2.0 ? props : vec4(n,ao);
}
""")
        self.bind(p,"normals",[[128,128,255,255]],0)
        self.bind(p,"specular",[[i,i,i,i] for i in range(256)],1)
        optical,props,n=draw()
        np.testing.assert_allclose(optical[0],[-1]*4)
        code=np.arange(256)
        np.testing.assert_allclose(optical[1:230,0],code[1:230]/255,atol=1e-6)
        np.testing.assert_allclose(optical[1:,3],np.maximum(0.065,1-code[1:]/255),atol=1e-6)
        self.assertTrue(np.all((optical[230:238,:3]>0)&(optical[230:238,:3]<1)))
        self.assertEqual(len(np.unique(optical[230:238,:3],axis=0)),8)
        np.testing.assert_allclose(optical[255,:3],[0.4,0.2,0.1])
        np.testing.assert_equal(props[:,0],code>=230)
        np.testing.assert_allclose(props[:,1],np.where(code<=64,code/64,0),atol=1e-6)
        np.testing.assert_allclose(props[:,2],np.maximum(code-65,0)/190,atol=1e-6)
        np.testing.assert_allclose(props[:,3],np.where(code<255,code/254,0),atol=1e-6)
        np.testing.assert_allclose(n,np.tile([0,0,1,1],(256,1)),atol=1e-6)

    def test_flat_missing_and_normal_only(self):
        p,draw=self.probe((4,2),["labpbr"],"""
void main(){
    vec3 n=vec3(0,0,1);
    float ao=0.6;
    vec4 optical, props;
    bool authored=hnLabMaterial(texcoord,vec2(0),vec2(0),vec3(0.4),
                                mat3(1),n,ao,optical,props);
    rgb=gl_FragCoord.y<1.0 ? vec4(n,ao) : vec4(float(authored),optical.a,props.x,props.w);
}
""")
        self.bind(p,"normals",[[0,0,0,0],[127,128,255,255],[128,192,128,255],[255,255,255,255]],0)
        self.bind(p,"specular",[[0,0,0,255]],1)
        n,mode=draw()
        np.testing.assert_allclose(n[:2],[[0,0,1,0.6]]*2,atol=1e-6)
        np.testing.assert_allclose(mode[:,0],[0,0,1,1])
        np.testing.assert_allclose(mode[:,1],-1)
        np.testing.assert_allclose(n[2,3],0.6*128/255,atol=1e-6)
        self.assertGreater(n[2,1],0.4)
        np.testing.assert_allclose(np.linalg.norm(n[:,:3],axis=1),1,atol=1e-6)

    def test_incomplete_materials_and_fallback(self):
        self.header+="#define HN_OVERWORLD 1\nuniform vec3 cameraPosition;\n"
        p,draw=self.probe((8,4),["settings","math","relief","height","generated","labpbr"],"""
void main() {
    int i=int(gl_FragCoord.x);
    int kind=i<2 ? 115 : i==2 ? 134 : i==3 ? 170 : i==4 ? 151 : i==5 ? 165 : -1;
    vec3 n=vec3(0,0,1), base=vec3(0.37,0.21,0.15);
    vec4 optical, properties;
    float ao=0.8;
    bool mapped=hnLabMaterial(texcoord,vec2(0),vec2(0),base,mat3(1),n,ao,optical,properties);
    bool bare=hnLabNeutralAt(normals,specular,texcoord);
    hnMissingFinish(kind,vec3(0.245,0.392,-2.0),vec3(0,0,1),0.004,base,mapped,
                    i==7 ? 0.5 : 1.0,n,ao,optical,properties);
    rgb=gl_FragCoord.y<1.0 ? optical : gl_FragCoord.y<2.0 ? properties :
        gl_FragCoord.y<3.0 ? vec4(n,ao) : vec4(float(mapped),float(bare),0,0);
}
""")
        neutral=[128,128,255,255]
        self.bind(p,"normals",[[128,192,96,128],neutral,neutral,neutral,[128,128,255,64],
                                neutral,neutral,neutral],0)
        self.bind(p,"specular",[[0,0,0,255],[178,231,0,127]]+[[0,0,0,255]]*6,1)
        optical,props,normal,flags=draw()
        self.assertTrue(np.all((optical>0)&(optical<=1)))
        np.testing.assert_array_equal(flags[:,0],[1,1,0,0,1,0,0,0])
        np.testing.assert_array_equal(flags[:,1],1-flags[:,0])
        # Normal-only bark keeps its exact mapped slope and AO, but obtains a
        # dry bark finish. Height-only polished stone gets no fake pore slope.
        np.testing.assert_allclose(normal[0,[0,1,3]],[0,129/255,0.8*96/255],atol=1e-6)
        np.testing.assert_allclose(normal[4],[0,0,1,0.8],atol=1e-6)
        self.assertGreater(optical[0,3],optical[4,3]+0.3)
        self.assertGreater(props[0,1],props[4,1])
        np.testing.assert_allclose(props[1],[1,0,0,0.5],atol=1e-6)
        np.testing.assert_allclose(optical[1,3],1-178/255,atol=1e-6)
        self.assertEqual(props[2,0],1)
        self.assertGreater(props[3,2],0.3)
        self.assertGreater(props[5,1],0.5)
        self.assertGreater(np.linalg.norm(normal[6,:2]),0.001)
        np.testing.assert_allclose(normal[7],[0,0,1,0.8],atol=1e-6)

    def test_dimensional_conductors_and_authored_emission(self):
        for dimension in ("HN_OVERWORLD","HN_END","HN_NETHER"):
            with self.subTest(dimension=dimension):
                self.header=type(self).header+"#define "+dimension+" 1\n"
                _,draw=self.probe((3,1),["settings","environment","light"],"""
void main() {
    vec3 key;
    bool conductor=gl_FragCoord.x<1.0;
    vec4 props=conductor ? vec4(1,0,0,0) : vec4(0,0,0,0.5);
    vec3 color=hnShadeMaterial(vec3(0.75),vec3(0,0,1),vec3(0,0,-1),vec2(0.45,0.0),
                0.8,gl_FragCoord.x<2.0 ? 110 : 104,vec3(0,1,0),vec3(0),
                vec4(0.84,0.63,0.48,0.39),props,key);
    rgb=vec4(color,1);
}
""")
                metal,ordinary,fixture=draw()[0]
                self.assertGreater(metal[:3].min(),0.001)
                np.testing.assert_allclose(ordinary,fixture,atol=1e-6)

    def test_mirrored_hand_and_tiny_uv(self):
        _,draw=self.probe((8,4),["labpbr"],"""
void main(){
    vec2 uv=vec2(abs(texcoord.x-0.5),texcoord.y)*0.00001;
    vec3 pos=vec3(texcoord*0.02,0.0);
    mat3 frame=hnSurfaceFrame(vec3(0,0,1),pos,uv);
    rgb=vec4(frame[0].x,frame[1].y,frame[2].z,determinant(frame));
}
""")
        data=draw()
        np.testing.assert_allclose(data[:,:4,0],-1)
        np.testing.assert_allclose(data[:,4:,0],1)
        np.testing.assert_allclose(data[:,:,1:3],1)
        np.testing.assert_allclose(data[:,:,3],data[:,:,0])

    def test_atlas_clamp_and_view_fade(self):
        p,draw=self.probe((128,3),["labpbr"],"""
void main(){
    vec2 uv=vec2(texcoord.x*0.5,0.5);
    vec3 eye=gl_FragCoord.y<1.0 ? vec3(0,0,1) :
             gl_FragCoord.y<2.0 ? vec3(0.8,0,0.6) : vec3(1,0,0.01);
    vec2 shifted=hnRelief(uv,vec2(0.25,0.5),vec2(0.25,0.5),eye,vec2(0),vec2(0));
    rgb=vec4(uv,shifted);
}
""")
        # Duplicate rows avoid the half-texel guard of a 1px-high sprite.
        data=np.tile(np.array([[128,128,255,128]]*32+[[0,0,0,0]]*32,dtype="u1"),(32,1,1))
        tex=self.ctx.texture((64,32),4,data.tobytes())
        self.addCleanup(tex.release)
        tex.filter=(gl.LINEAR,gl.LINEAR)
        tex.use(0)
        p["normals"].value=0
        direct,slant,grazing=draw()
        np.testing.assert_allclose(direct[:,0],direct[:,2],atol=1e-6)
        np.testing.assert_allclose(grazing[:,0],grazing[:,2],atol=1e-6)
        self.assertTrue(np.all((slant[:,2]>=0)&(slant[:,2]<0.5)))
        self.assertLess(slant[64,2],slant[64,0]-0.06)
        tex.write(bytes(data.nbytes))
        missing=draw()
        np.testing.assert_allclose(missing[:,:,0],missing[:,:,2],atol=1e-6)


if __name__=="__main__":
    unittest.main(verbosity=2)
