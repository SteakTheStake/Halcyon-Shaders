"""Probe the terrain helpers against a synthetic camera-relative material volume."""
from pathlib import Path
import sys
import unittest
import numpy as np

ROOT=Path(__file__).resolve().parents[1]
sys.path[:0]=[str(ROOT),str(ROOT/"out"/"qa-deps")]
from tools.study import TRIANGLE, expand, gl

LIB=ROOT/"shaders/lib"
CAMERA="#version 330 core\nuniform vec3 cameraPosition;\nin vec2 texcoord;\nout vec4 result;\n"
GROUND=expand(LIB/"ground_edges.glsl")


class GroundEdgeChecks(unittest.TestCase):
    def setUp(self):
        self.ctx=gl.create_standalone_context(require=330)
        self.addCleanup(self.ctx.release)
        self.voxels=np.zeros((64,32,64),dtype="u4")

    def cell(self,x,y,z,material):
        self.voxels[z+32,y+16,x+32]=(material<<24)|(0xB47C48 if material==135 else 0)

    def draw(self,src,size,camera=(-7.75,0.375,-6.25)):
        ctx=self.ctx
        pg=ctx.program(vertex_shader=TRIANGLE,fragment_shader=src)
        grid=ctx.texture3d((64,32,64),1,self.voxels.tobytes(),dtype="u4")
        grid.filter=(gl.NEAREST,gl.NEAREST)
        grid.use(0)
        if "hnSoilMap" in pg:
            pg["hnSoilMap"].value=0
        if "cameraPosition" in pg:
            pg["cameraPosition"].value=camera
        fb=ctx.simple_framebuffer(size,components=4,dtype="f4")
        fb.use()
        vao=ctx.vertex_array(pg,[])
        vao.render(vertices=3)
        out=np.frombuffer(fb.read(components=4,dtype="f4"),"f4").reshape(size[1],size[0],4)
        for obj in (vao,fb,pg,grid):
            obj.release()
        self.assertTrue(np.isfinite(out).all())
        return out

    def edge(self,left,right,pixel=0.002,lab=0):
        self.cell(0,0,0,left)
        self.cell(1,0,0,right)
        src=CAMERA+f"#define HN_LABPBR {lab}\n#define HN_DEPTH_MODE 2\n"+expand(LIB/"math.glsl")+GROUND+"""
void main() {
    vec3 local=vec3(2.0*texcoord.x,1.0,texcoord.y);
    int id=local.x<1.0 ? LEFT_ID : RIGHT_ID;
    vec3 color=vec3(0.25), n=vec3(0,1,0);
    hnGroundEdges(id,local-fract(cameraPosition),n,PIXEL,color,n);
    result=vec4(color,length(n.xz));
}
"""
        src=src.replace("LEFT_ID",str(111 if left==112 else left)).replace("RIGHT_ID",str(right)).replace("PIXEL",str(pixel))
        return self.draw(src,(1024,128))

    def test_beach_continuity(self):
        for sand in (111,156):
            for a,b in ((135,sand),(sand,135)):
                rgb=self.edge(a,b)[:,:,:3]
                self.assertLess(np.mean(abs(rgb[:,511]-rgb[:,512])),0.026)
                self.assertGreater(rgb[:,511,0].std(),0.04)
                np.testing.assert_allclose(rgb[:,[310,715]],0.25)
        self.assertGreater(self.edge(111,135)[:,511,1].mean(),self.edge(156,135)[:,511,1].mean())

    def test_grass_fringe_and_guards(self):
        def coverage(values):
            return np.mean(values[:,:,3]>0.001,axis=0)
        fringe=self.edge(110,135)
        stone=coverage(fringe)
        # Vary the reach of the clumps, and darken the soil beneath them
        # even in gaps where the blade normal is absent.
        blades=fringe[:,:512,3]>0.002
        reach=np.max(blades*np.arange(512)[::-1],axis=1)
        self.assertGreater(reach.std(),10.0)
        gaps=fringe[:,506,:3][~blades[:,506]]
        self.assertGreater(len(gaps),6)
        self.assertLess(gaps.mean(),0.16)
        self.assertGreater(stone[492],0.20)
        self.assertLess(stone[421],stone[492])
        self.assertEqual(stone[:370].max(),0.0)
        self.assertEqual(stone[512:].max(),0.0)
        for a,b in ((135,136),(137,135),(110,110),(111,136),(112,135)):
            np.testing.assert_allclose(self.edge(a,b)[:,:,:3],0.25)
        np.testing.assert_allclose(self.edge(110,135,0.09)[:,:,:3],0.25)
        self.cell(1,1,0,110)
        np.testing.assert_allclose(self.edge(110,135)[:,:,:3],0.25)

    def test_grounded_roots(self):
        self.cell(1,1,0,115)
        roots=self.edge(135,136)
        self.assertLess(roots[:,467,:3].mean(),0.17)
        self.assertGreater(roots[:,410,3].max(),0.08)
        # A flared bark face hides the first 0.15 blocks. Keep the contact
        # outside that footprint and let branches cross the half-block mark.
        self.assertLess(roots[:,430,:3].mean(),0.14)
        self.assertGreater(roots[:,180:256,3].max(),0.06)
        self.assertGreater(roots[:,180:256,:3].mean(),0.20)
        np.testing.assert_allclose(self.edge(136,110)[:,:,:3],0.25)
        np.testing.assert_allclose(self.edge(135,136,lab=1),roots)
        self.voxels[32,17,33] |= 64  # authored log at (1,1,0)
        np.testing.assert_allclose(self.edge(135,136,lab=1)[:,:,:3],0.25)

    def test_buttress_coverage(self):
        # Sweep the entire side, including both corners and the fixed top.
        src=CAMERA+"#define HN_GROUND_VERTEX\n"+GROUND+"""
void main() {
    vec3 local=vec3(floor(gl_FragCoord.x)/256.0,floor(gl_FragCoord.y)/32.0,1.0);
    vec3 delta=hnRootOffset(local-fract(cameraPosition),vec3(0.5)-local);
    result=vec4(delta,length(delta.xz));
}
"""
        self.cell(0,0,0,115)
        self.cell(0,-1,0,136)
        samples=self.draw(src,(257,33))
        np.testing.assert_allclose(samples[-1],0.0,atol=1e-6)
        self.assertTrue(np.all(samples[0,:,1]<0.0))
        self.assertGreater(np.ptp(samples[0,:,3]),0.075)
        self.assertLess(np.abs(np.diff(samples[0,:,3])).max(),0.035)
        self.assertLess(np.max(np.diff(samples[:,:,3],axis=0)),1e-5)
        self.assertGreater(samples[0,:,3].mean(),3*samples[20,:,3].mean())
        # Even between ribs a recessed corner must still cover the
        # unmeshed top face of the support block at the soil level.
        u=np.linspace(-0.5,0.5,257)
        square=np.hypot(u,0.5)
        projection=0.20*(np.abs(u)+0.5)/square
        radius=np.where(np.abs(u)<=0.2,square,projection+np.sqrt(projection**2+0.01))
        self.assertTrue(np.all(radius+samples[0,:,3]>square+0.02))
        # Walk one cell farther into negative coordinates. Move the voxel
        # address one cell to compensate. The same trunk keeps its lobes.
        self.cell(1,0,0,115)
        self.cell(1,-1,0,136)
        self.cell(0,0,0,0)
        shifted=src.replace("local-fract(cameraPosition)","local+vec3(1,0,0)-fract(cameraPosition)")
        np.testing.assert_allclose(self.draw(shifted,(257,33),camera=(-8.125,0.375,-6.25)),samples,atol=1e-6)
        self.cell(0,0,0,115)
        self.cell(1,0,0,140)
        adjacent=self.draw(src,(257,33))
        np.testing.assert_allclose(adjacent[:,-1],0.0,atol=1e-6)
        np.testing.assert_allclose(adjacent[:,0],samples[:,0],atol=1e-6)
        self.cell(0,-1,0,110)
        np.testing.assert_allclose(self.draw(src,(257,33)),0.0,atol=1e-6)

    def test_bark_fringe(self):
        src=CAMERA+expand(LIB/"math.glsl")+GROUND+"""
void main() {
    vec3 local=vec3(texcoord.x,0.40*texcoord.y,1.0);
    vec3 point=local+vec3(0.0,-0.026,0.18);
    vec3 color=vec3(0.30,0.18,0.08),n=vec3(0,0,1);
    hnRootFringe(LOG_ID,point-fract(cameraPosition),local,n,0.002,color,n);
    result=vec4(color,abs(n.x));
}
"""
        self.cell(0,0,0,115)
        self.cell(0,-1,0,136)
        self.cell(0,-1,1,135)
        def draw(material):
            return self.draw(src.replace("LOG_ID",str(material)),(512,128))
        grass=draw(115)
        clean=draw(144)
        np.testing.assert_allclose(grass[87:],clean[87:])
        self.assertLess(grass[14,:,0].mean(),0.19)
        self.assertGreater(np.mean(grass[18:35,:,3]>0.001),0.012)
        self.voxels[32,16,32] |= 64
        mapped=src.replace(CAMERA,CAMERA+"#define HN_LABPBR 1\n#define HN_DEPTH_MODE 2\n")
        np.testing.assert_allclose(self.draw(mapped.replace("LOG_ID","115"),(512,128)),clean)
        self.cell(0,0,0,115)
        self.cell(0,-1,1,136)
        np.testing.assert_allclose(draw(115)[:,:,3],0.0)
        self.cell(0,-1,0,110)
        np.testing.assert_allclose(draw(115),clean)

    def test_corner_flare(self):
        src=CAMERA+"#define HN_GROUND_VERTEX\n"+GROUND+"""
void main() {
    vec3 corner=vec3(mod(floor(gl_FragCoord.x),2.0),floor(gl_FragCoord.y),floor(gl_FragCoord.x*0.5));
    vec3 delta=hnRootFlare(corner-fract(cameraPosition),vec3(0.5)-corner);
    result=vec4(delta,0.0);
}
"""
        def flare():
            return self.draw(src,(4,2))[:,:,:3]
        self.cell(0,0,0,115)
        self.cell(0,-1,0,135)
        out=flare()
        np.testing.assert_allclose(out[1],0.0)
        np.testing.assert_array_equal(np.sign(out[0,:,0]),[-1,1,-1,1])
        np.testing.assert_array_equal(np.sign(out[0,:,2]),[-1,-1,1,1])
        extent=np.abs(out[0,:,0])
        self.assertGreater(np.ptp(extent),0.025)
        self.assertTrue(np.all((extent>=0.089)&(extent<=0.168)))
        self.assertTrue(np.all(out[0,:,1]<0.0))
        self.cell(0,-1,0,110)
        np.testing.assert_allclose(flare(),0.0)
        self.cell(0,-1,0,0)
        np.testing.assert_allclose(flare(),0.0)
        self.cell(0,1,0,115)
        self.cell(1,-1,0,135)
        self.cell(0,-1,1,136)
        np.testing.assert_allclose(flare(),out)
        self.cell(1,0,0,140)
        np.testing.assert_allclose(flare()[0,[1,3],0],0.0)


if __name__=="__main__":
    unittest.main(verbosity=2)
