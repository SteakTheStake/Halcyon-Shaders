"""Exercise the packed temporal pass on floating-point HDR pixels."""
from study import ROOT, gl, TRIANGLE, expand, np
import unittest

class TemporalTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.ctx=gl.create_standalone_context(require=330)
        cls.source=expand(ROOT/'shaders/program/temporal.frag.glsl').replace('gl_FragData[0]','screen').replace('gl_FragData[1]','record')
        cls.source='#version 330 core\nlayout(location=0)out vec4 screen; layout(location=1)out vec4 record;\n'+cls.source

    @classmethod
    def tearDownClass(cls):
        cls.ctx.release()

    def execute(self,source,history,shutter=2,dt=0.25,frame=10,motion=0.0,lens=1.0,depth=0.0,
                diagnostic=0,aa=1,both=False,trails=0,film=1):
        ctx=self.ctx
        src=self.source
        src=src.replace('#define HN_TRAILS 0',f'#define HN_TRAILS {trails}')
        src=src.replace('#define HN_FILM 1',f'#define HN_FILM {film}')
        for name,value in [('SHUTTER',shutter),('TEMPORAL_AA',aa),('DIAGNOSTIC',diagnostic)]:
            src=src.replace(f'#define HN_{name} 0',f'#define HN_{name} {value}')
        prog=ctx.program(vertex_shader=TRIANGLE,fragment_shader=src)
        size=(3,3)
        textures=[]
        for name,data in [('colortex0',source),('colortex15',history),('depthtex0',depth)]:
            if name not in prog: continue
            buf=np.zeros((3,3,4),np.float32)
            buf[:]=data
            t=ctx.texture(size,4,buf.tobytes(),dtype='f4')
            t.use(len(textures))
            prog[name]=len(textures)
            textures.append(t)
        for name in ('gbufferProjection','gbufferProjectionInverse','gbufferModelView','gbufferModelViewInverse','gbufferPreviousProjection','gbufferPreviousModelView'):
            if name in prog:
                m=np.eye(4,dtype='f4')
                if name=='gbufferPreviousProjection': m[0,0]=lens
                prog[name].write(m.tobytes())
        for name,value in [('cameraPosition',(motion,0,0)),('previousCameraPosition',(0,0,0)),('frameTime',dt),('frameCounter',frame)]:
            if name in prog: prog[name].value=value
        out=[ctx.texture(size,4,dtype='f4') for _ in range(2)]
        fbo=ctx.framebuffer(out)
        fbo.use()
        vao=ctx.vertex_array(prog,[])
        vao.render(vertices=3)
        screen,result=[np.frombuffer(t.read(),np.float32).reshape(3,3,4)[1,1].copy() for t in out]
        for resource in [vao,fbo,*out,*textures,prog]: resource.release()
        return (screen,result) if both else result

    def test_camera_motion_without_smoothing(self):
        for shutter in [0,2]:
            screen,record=self.execute(0.3,0.8,shutter=shutter,dt=0.25,motion=0.5,
                                       diagnostic=17,aa=0,both=True)
            # A half-unit camera translation maps to 0.75 pixels with identity matrices.
            np.testing.assert_allclose(screen,[0.5-0.75/32,0.5,0.5,1],atol=1e-6)
            np.testing.assert_allclose(record,[0.3,0.3,0.3,0.25 if shutter else 0])

    def test_shutter_weight_priority(self):
        for elapsed,expected in [(0,0),(0.75,0.75),(1.9,0.95),(2,1)]:
            old=[1,0.7,0.5,elapsed]
            screen,record=self.execute(0.4,old,diagnostic=18,both=True)
            np.testing.assert_allclose(screen,[expected]*3+[1],atol=1e-6)
            np.testing.assert_allclose(record,self.execute(0.4,old))
        screen,_=self.execute(0.4,0.75,motion=0.01,diagnostic=18,both=True)
        np.testing.assert_allclose(screen,[0,0,0,1])

    def test_smoothing_weight_matches_beauty(self):
        source=np.ones((3,3,4),np.float32)
        source[0,1]=1.25
        for aa,z,expected in [(0,1,0),(1,3,0),(1,1,0.81)]:
            old=[1.15,1.15,1.15,z]
            screen,record=self.execute(source,old,shutter=0,aa=aa,diagnostic=18,both=True)
            np.testing.assert_allclose(screen,[expected]*3+[1],atol=1e-6)
            np.testing.assert_allclose(record[:3],[1+0.15*expected]*3,atol=1e-6)
            np.testing.assert_allclose(record,self.execute(source,old,shutter=0,aa=aa))

    def test_extinction_stays_linear_with_light_trails(self):
        old = [0.0, 0.0, 0.0, 0.75]
        screen, record = self.execute(0.20, old, diagnostic=20, trails=1, both=True)
        np.testing.assert_allclose(screen, [0.20, 0.20, 0.20, 1.0], atol=1e-6)
        np.testing.assert_allclose(record, self.execute(0.20, old, trails=1))

    def test_light_trails(self):
        # A quarter-second pulse in a two-second exposure has half its
        # original brightness under the cubic response, one eighth normally.
        pulse=[0.6,1.2,3.0,1]
        dark=[0,0,0,1.75]
        screen,record=self.execute(pulse,dark,trails=1,both=True)
        np.testing.assert_allclose(screen[:3],np.array(pulse[:3])*0.5,rtol=2e-6)
        held,_=self.execute(0.0,record,trails=1,both=True)
        np.testing.assert_allclose(held,screen,rtol=1e-6)
        bypass,_=self.execute(pulse,dark,trails=1,film=0,both=True)
        np.testing.assert_allclose(bypass[:3],np.array(pulse[:3])/8,rtol=1e-6)
        for change in [dict(frame=0),dict(lens=1.1),dict(motion=0.002)]:
            reset,h=self.execute(0.33,record,trails=1,both=True,**change)
            np.testing.assert_allclose(reset[:3],0.33,rtol=2e-6)
            self.assertEqual(h[3],0.25)

    def test_trail_exposure_independent_of_subdivision(self):
        for gray in [0.0,0.024,0.055,0.65,12.0,4096.0]:
            first,h=self.execute(gray,0.0,trails=1,both=True)
            last,_=self.execute(gray,h,dt=1.9,trails=1,both=True)
            np.testing.assert_allclose(first[:3],gray,rtol=2e-6)
            np.testing.assert_allclose(last[:3],gray,rtol=2e-6)
        _,h=self.execute(1.0,0.0,trails=1,both=True,dt=0.125)
        _,h=self.execute(1.0,h,trails=1,both=True,dt=0.125)
        screen,_=self.execute(0.0,h,trails=1,both=True,dt=1.75)
        np.testing.assert_allclose(screen[:3],0.5,rtol=2e-6)

    def test_interval(self):
        old=[4,0,0,1.75]
        np.testing.assert_allclose(self.execute([0,0,8,1],old,dt=0.75),[3.5,0,1,2])
        np.testing.assert_allclose(self.execute(8,[1,2,3,2]),[1,2,3,2])
        np.testing.assert_allclose(self.execute(0.5,[0.5,0.5,0.5,23],shutter=30,dt=1/240),[0.5,0.5,0.5,23+1/240],rtol=1e-6)
    def test_tripod_resets(self):
        for change in [dict(frame=0),dict(lens=1.1),dict(motion=0.002)]:
            np.testing.assert_allclose(self.execute(0.33,[7,2,1,2],**change),[0.33]*3+[0.25])
        for h in [[np.nan,2,1,1],[0,0,0,0]]:
            np.testing.assert_allclose(self.execute(0.33,h),[0.33]*3+[0.25])
    def test_temporal_rejection(self):
        color=np.ones((3,3,4),np.float32)
        color[0,1]=1.25
        h=[1.15]*3+[1]
        valid=self.execute(color,h,shutter=0)
        self.assertGreater(valid[0],1.08)
        self.assertLess(valid[0],1.15)
        for bad in [[5,5,5,3],[1.15,1.15,1.15,0]]:
            np.testing.assert_allclose(self.execute(color,bad,shutter=0),[1]*4)
        np.testing.assert_allclose(self.execute(0.0,h,shutter=0),[0,0,0,1])

if __name__=='__main__': unittest.main(verbosity=2)
