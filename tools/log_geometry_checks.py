"""GPU transform-feedback checks for the production log deformation field."""
from pathlib import Path
import sys
import unittest
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import expand, gl

LIB = ROOT / "shaders/lib"
# Axis, log, stripped log, wood, stripped wood from block.properties.
TIMBER = ((1,115,144,140,147), (0,138,145,141,148), (2,139,146,142,149))
UNIT = np.eye(3,dtype=int)


class LogGeometryChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.ctx = gl.create_standalone_context(require=430)
        cls.addClassCleanup(cls.ctx.release)
        target = cls.ctx.simple_framebuffer((1,1))
        cls.addClassCleanup(target.release)
        target.use()
        cls.programs = {}
        for neighbors in (False, True):
            src = "#version 430 core\n#define HN_OVERWORLD 1\nuniform vec3 cameraPosition;\n"
            for name in ("settings", "math", "height"):
                src += expand(LIB/(name+".glsl"))+"\n"
            if neighbors:
                src += "#define HN_LOG_NEIGHBORS\n#define HN_GROUND_VERTEX\n"
                src += expand(LIB/"ground_edges.glsl")+"\n"
            src += expand(LIB/"log_geometry.glsl")+"""
in vec4 vertex;
in vec3 localPos;
in vec3 face;
out vec3 shift;
out vec3 surface;
void main() {
    shift=hnLogShift(int(vertex.w),vertex.xyz,localPos,face,surface);
}
"""
            pg = cls.ctx.program(vertex_shader=src,varyings=["shift","surface"])
            cls.addClassCleanup(pg.release)
            cls.programs[neighbors] = pg

    def probe(self,material,local,face,center=(0,0,0),cells=None,eye=(-3.5,64.5,17.5)):
        local,face,center=np.broadcast_arrays(np.atleast_2d(local),face,center)
        data=np.empty((len(local),10),dtype="f4")
        data[:,:3]=center+local
        data[:,3]=material
        data[:,4:7]=local
        data[:,7:]=face
        pg=self.programs[cells is not None]
        pg["cameraPosition"].value=eye
        if cells is not None:
            volume=np.zeros((64,32,64),dtype="u4")
            for (x,y,z),value in cells.items():
                # A zero adjacent cell may be air or unmeshed solid ground.
                # The owner records its actually submitted end caps in bits 0-1.
                block,caps=value if isinstance(value,tuple) else (value,0)
                volume[z+32,y+16,x+32]=(block<<24)|caps
            grid=self.ctx.texture3d((64,32,64),1,volume.tobytes(),dtype="u4")
            self.addCleanup(grid.release)
            grid.filter=(gl.NEAREST,gl.NEAREST)
            grid.use(0)
            pg["hnSoilMap"].value=0
        src=self.ctx.buffer(data.tobytes())
        dst=self.ctx.buffer(reserve=len(data)*24)
        vao=self.ctx.vertex_array(pg,[(src,"4f 3f 3f","vertex","localPos","face")])
        for obj in (src,dst,vao):
            self.addCleanup(obj.release)
        vao.transform(dst,mode=gl.POINTS,vertices=len(data))
        values=np.frombuffer(dst.read(),"f4").reshape(-1,6)
        self.assertTrue(np.isfinite(values).all())
        np.testing.assert_allclose(np.linalg.norm(values[:,3:],axis=1),1.0,atol=2e-6)
        return values[:,:3],values[:,3:]

    def test_shared_corners_and_caps(self):
        t=np.linspace(-0.5,0.5,65)[:,None]
        for axis,log,stripped,wood,bare in TIMBER:
            a,b,c=UNIT[[axis,(axis+1)%3,(axis+2)%3]]
            for material in (log,stripped,wood,bare):
                for sign in (-1,1):
                    with self.subTest(material=material,sign=sign):
                        corner=0.5*(b+sign*c)+t*a
                        first,n1=self.probe(material,corner,b)
                        other,n2=self.probe(material,corner,sign*c)
                        np.testing.assert_allclose(first,other,atol=1e-6)
                        np.testing.assert_allclose(n1,n2,atol=1e-6)
                        rim=0.5*(b+sign*a)+t*c
                        side,_=self.probe(material,rim,b)
                        cap,n=self.probe(material,rim,sign*a)
                        np.testing.assert_allclose(side,cap,atol=1e-6)
                        np.testing.assert_allclose(n,np.broadcast_to(sign*a,n.shape),atol=1e-6)

    def test_rounding_in_each_axis(self):
        for axis,_,stripped,_,bare in TIMBER:
            a,b,c=UNIT[[axis,(axis+1)%3,(axis+2)%3]]
            for material in (stripped,bare):
                points=0.5*b+np.array([0,0.16,0.30,0.40,0.50])[:,None]*c
                delta,n=self.probe(material,points,b)
                np.testing.assert_allclose(delta[:2],0,atol=1e-6)
                # The quarter-circle of radius 0.30 is tangent to the flat.
                corner=points[2:]+delta[2:]-0.20*(b+c)
                np.testing.assert_allclose(np.linalg.norm(corner,axis=1),0.30,atol=1e-6)
                np.testing.assert_allclose(n[-1],(b+c)/np.sqrt(2),atol=1e-6)
                np.testing.assert_allclose(delta@a,0,atol=1e-6)

    def test_bark_protrusions_and_grooves(self):
        t,h=np.meshgrid(np.linspace(-0.19,0.19,41),np.linspace(-0.5,0.5,65))
        for axis,log,stripped,wood,bare in TIMBER:
            a,b,c=UNIT[[axis,(axis+1)%3,(axis+2)%3]]
            points=0.5*b+t.reshape(-1,1)*c+h.reshape(-1,1)*a
            for bark,smooth in ((log,stripped),(wood,bare)):
                cells={tuple(a*i):bark for i in range(-3,4)}
                relief,_=self.probe(bark,np.tile(points,(7,1)),b,np.repeat(list(cells),len(points),axis=0),cells)
                flat,_=self.probe(smooth,points,b)
                depth=relief@b
                self.assertGreater(depth.max(),0.008)
                self.assertLess(depth.min(),-0.003)
                self.assertLess(np.max(abs(depth)),0.04)
                np.testing.assert_allclose(flat,0.0,atol=1e-6)
                np.testing.assert_allclose(relief@a,0.0,atol=1e-6)

    def test_join_with_asymmetric_clearance(self):
        # A wall touches only one of the two blocks at their shared joint.
        # Both blocks must see it, even midway through the clearance fade.
        t=np.linspace(-0.5,0.5,129)[:,None]
        for axis,log,*_ in TIMBER:
            a,b,c=UNIT[[axis,(axis+1)%3,(axis+2)%3]]
            cells={(0,0,0):log,tuple(a):log,tuple(a+c):110}
            lower,_=self.probe(log,0.5*(a+b)+t*c,b,cells=cells)
            upper,_=self.probe(log,0.5*(b-a)+t*c,b,a,cells)
            np.testing.assert_allclose(lower,upper,atol=2e-6)
            np.testing.assert_allclose(upper[-1],0,atol=1e-6)
            self.assertGreater(np.linalg.norm(upper[0]),0.06)

    def test_hidden_foundation_and_exposed_caps(self):
        # In particular an upright stripped log on fully hidden soil must
        # retain square bottom corners. A cap on the other end proves nothing.
        for axis,_,stripped,*_ in TIMBER:
            a,b,c=UNIT[[axis,(axis+1)%3,(axis+2)%3]]
            for end,cap in ((-1,1),(1,2)):
                p=0.5*(end*a+b+c)
                for flags in (0,1,2,3):
                    cells={(0,0,0):(stripped,flags)}
                    delta,_=self.probe(stripped,p,b,cells=cells)
                    if flags&cap:
                        self.assertGreater(np.linalg.norm(delta),0.10)
                        rim,_=self.probe(stripped,p,end*a,cells=cells)
                        np.testing.assert_allclose(delta,rim,atol=1e-6)
                    else:
                        np.testing.assert_allclose(delta,0.0,atol=1e-6)

    def test_bark_to_stripped_joint(self):
        for axis,log,stripped,*_ in TIMBER:
            a,b,c=UNIT[[axis,(axis+1)%3,(axis+2)%3]]
            cells={(0,0,0):log,tuple(a):stripped}
            rim=0.5*b+np.linspace(-0.5,0.5,97)[:,None]*c
            bark,_=self.probe(log,rim+0.5*a,b,cells=cells)
            smooth,_=self.probe(stripped,rim-0.5*a,b,a,cells)
            np.testing.assert_allclose(bark,smooth,atol=1e-6)

    def test_flare_fades_with_the_mesh(self):
        # Keep the same trunk in world space as the camera steps away.
        # A lingering offset at the tessellation cutoff would pop to zero.
        local=0.5*(UNIT[2]-UNIT[1])
        for d in (1,7,9,11,13,14,15,16):
            cells={(d,0,0):115,(d,-1,0):135}
            delta,normal=self.probe(115,local,UNIT[2],(d,0,0),cells,(-3.5-d,64.5,17.5))
            if d==1:
                near=delta.copy()
                self.assertGreater(near[0,2],0.08)
            t=np.clip((np.linalg.norm(local+d*UNIT[0])-7.5)/7.5,0.0,1.0)
            np.testing.assert_allclose(delta,near*(1-t*t*(3-2*t)),atol=2e-5)
            if d>=15:
                np.testing.assert_allclose(normal[0],UNIT[2],atol=1e-6)

    def test_root_matches_bottom_cap(self):
        cells={(0,0,0):115,(0,-1,0):135}
        p=np.linspace(-0.5,0.5,129)[:,None]*UNIT[0]+0.5*(UNIT[2]-UNIT[1])
        side,_=self.probe(115,p,UNIT[2],cells=cells)
        cap,_=self.probe(115,p,-UNIT[1],cells=cells)
        np.testing.assert_allclose(side,cap,atol=1e-6)
        self.assertGreater(side[:,2].max(),0.09)
        self.assertTrue(np.all(side[:,1]<0.0))
        cells[(0,0,0)]=144
        stripped,_=self.probe(144,p,UNIT[2],cells=cells)
        np.testing.assert_allclose(stripped,0,atol=1e-6)

    def test_distance_fade(self):
        # Translate the same corner through the fade along one world axis.
        point=np.linspace(1.0,18.0,273)[:,None]*UNIT[0]
        local=0.5*(UNIT[0]+UNIT[2])
        for cells in (None,{}):
            delta,_=self.probe(144,local,UNIT[0],point-local,cells)
            distance=np.linalg.norm(delta,axis=1)
            self.assertGreater(distance[0],0.10)
            self.assertEqual(distance[-1],0.0)
            self.assertLess(np.diff(distance).max(),1e-6)
            self.assertLess(abs(np.diff(distance)).max(),0.004)
            self.assertGreater(np.count_nonzero((distance>0.01)&(distance<0.1)),45)


if __name__=="__main__":
    unittest.main(verbosity=2)
