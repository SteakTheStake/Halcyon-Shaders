"""Compare depth ordering at the vanilla / DH overlap on synthetic cameras."""
import unittest
from study import ROOT, gl, TRIANGLE, expand, np

def inverse_perspective(near,far):
    return np.linalg.inv(np.array([
        [0.93,0,0,0],[0,1.72,0,0],
        [0,0,(near+far)/(near-far),2*near*far/(near-far)],
        [0,0,-1,0]],dtype=np.float64)).astype('f4')

def window_depth(near,far,distance):
    return min(1.0,far/(far-near)*(1.0-near/distance))

class HorizonChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        ctx=cls.ctx=gl.create_standalone_context(require=330)
        code=expand(ROOT/'shaders/lib/horizon_depth.glsl')
        shader="""#version 330 core
            uniform mat4 gbufferProjectionInverse;
            uniform float vanillaZ, horizonZ;
            uniform vec2 uv;
            out vec4 result;
        """+code+"""
            void main() {
                vec3 view;
                bool nearLod=hnDistantNearer(uv,vanillaZ,horizonZ,view);
                result=vec4(view,nearLod ? 1.0 : 0.0);
            }
        """
        cls.prog=ctx.program(vertex_shader=TRIANGLE,fragment_shader=shader)
        cls.prog['gbufferProjectionInverse'].write(inverse_perspective(0.05,256).T.copy().tobytes())
        cls.prog['dhProjectionInverse'].write(inverse_perspective(8,4096).T.copy().tobytes())
        cls.vao=ctx.vertex_array(cls.prog,[])
        cls.fbo=ctx.simple_framebuffer((1,1),components=4,dtype='f4')

    @classmethod
    def tearDownClass(cls):
        for obj in [cls.fbo,cls.vao,cls.prog,cls.ctx]: obj.release()

    def sample(self,close,far,uv):
        self.prog['uv'].value=uv
        self.prog['vanillaZ'].value=window_depth(.05,256,close)
        self.prog['horizonZ'].value=window_depth(8,4096,far)
        self.fbo.use()
        self.vao.render(vertices=3)
        return np.frombuffer(self.fbo.read(components=4,dtype='f4'),np.float32)

    def test_seams(self):
        for uv in [(0.5,0.5),(0.01,0.65),(0.99,0.01)]:
            for front,background in [(6,64),(64,128),(128,64),(160,161),(161,160),(200,150),(400,1024)]:
                point=self.sample(front,background,uv)
                self.assertEqual(bool(point[3]),front>=256 or background<front)
                self.assertAlmostEqual(-point[2],background,delta=0.02)
                self.assertAlmostEqual(point[0],(2*uv[0]-1)*background/0.93,delta=.02)

    def test_empty_and_near(self):
        for near,lod,expected in [(1000,9000,False),(100,9000,False),(1000,128,True),(3,65,False)]:
            self.assertEqual(bool(self.sample(near,lod,(.25,.3))[3]),expected)

if __name__=='__main__': unittest.main(verbosity=2)
