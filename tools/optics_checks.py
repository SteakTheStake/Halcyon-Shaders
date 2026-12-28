"""GPU invariants for the physical-lighting preview. No game assets required."""
from pathlib import Path
import sys
import re
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl
import numpy as np


def planar_settings():
    """No voxel textures are bound for these standalone water and ice planes."""
    source = expand(ROOT / "shaders/lib/settings.glsl")
    return re.sub(r"^(#define HN_(?:LOCAL_REFLECTIONS|LAMPLIGHT|FLOOD_GI) )\d+",
                  r"\g<1>0", source, flags=re.M)


class OpticsChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.ctx = gl.create_standalone_context(require=430)
        cls.addClassCleanup(cls.ctx.release)
        cls.header = "#version 330 core\n#define HN_OVERWORLD 1\n" + planar_settings() + "\n".join(
            expand(ROOT / "shaders/lib" / f"{name}.glsl") for name in ["environment", "light"])
        cls.header += "\nuniform sampler2D depthtex1, colortex4;\nin vec2 texcoord;\nlayout(location=0) out vec4 rgb;\n"

    def probe(self, size, libs, body):
        src = self.header + "\n".join(expand(ROOT / "shaders/lib" / f"{s}.glsl") for s in libs) + body
        p = self.ctx.program(vertex_shader=TRIANGLE, fragment_shader=src)
        vao = self.ctx.vertex_array(p, [])
        out = self.ctx.texture(size, 4, dtype="f4")
        target = self.ctx.framebuffer([out])
        for resource in (p, vao, out, target):
            self.addCleanup(resource.release)

        def draw():
            target.use()
            vao.render(vertices=3)
            values = np.frombuffer(out.read(), "f4").reshape(size[1], size[0], 4)
            self.assertTrue(np.isfinite(values).all())
            return values.copy()
        return p, draw

    def test_flood_transport_through_a_gap(self):
        ctx=self.ctx
        # Planar opaque dam at x=32. Open a one-cell aperture in the second draw.
        occupancy=np.zeros((64,32,64),dtype=np.uint32)
        occupancy[:,:,32]=3
        occupancy[32,16,30]=4
        occupancy[26,16,35]=5
        cell_map=ctx.texture3d((64,32,64),1,occupancy.tobytes(),dtype="u4")
        self.addCleanup(cell_map.release)
        cell_map.use(2)
        buffers=[ctx.texture3d((64,32,64),4,dtype="f2") for _ in range(2)]
        for texture in buffers:
            self.addCleanup(texture.release)
        source=expand(ROOT/"shaders/program/flood.comp.glsl").replace(
            "#define HN_FLOOD_GI 0","#define HN_FLOOD_GI 1")
        # Iris assigns separate units to the two custom images. In this
        # standalone context the wrapper leaves both image3D uniforms on
        # unit zero even after a .value write. Bind them explicitly so
        # neighboring invocations can never read their own dispatch.
        source, declarations = re.subn(
            r"layout\(rgba16f\)(\s+(?:readonly|writeonly) uniform image3D hnFlood([AB]);)",
            lambda m: "layout(rgba16f,binding="+("0" if m[2]=="A" else "1")+")"+m[1],
            source)
        self.assertEqual(declarations,4)
        programs=[]
        for i in range(7):
            program=ctx.compute_shader("#version 430 core\n#define HN_FLOOD_STEP "+str(i)+"\n"+source)
            self.addCleanup(program.release)
            program["hnMap"].value=2
            programs.append(program)

        def propagate():
            for i,program in enumerate(programs):
                if "hnFloodA" in program:
                    buffers[0].bind_to_image(0,read=bool(i%2),write=not bool(i%2))
                if "hnFloodB" in program:
                    buffers[1].bind_to_image(1,read=not bool(i%2),write=bool(i%2))
                program.run(16,8,16)
                ctx.memory_barrier()
            return np.frombuffer(buffers[0].read(),"f2").reshape(64,32,64,4)

        closed=propagate()
        self.assertEqual(float(closed[32,16,33,0]),0.0)
        self.assertGreater(float(closed[32,16,31,0]),0.3)
        self.assertGreater(float(closed[26,16,36,2]),0.3)
        occupancy[32,16,32]=0
        cell_map.write(occupancy.tobytes())
        opened=propagate()
        # Six face-neighbor steps cannot carry light seven cells.
        # The distant cool emitter also cannot reach this point.
        self.assertEqual(float(opened[32,16,37,0]),0.0)
        self.assertGreater(float(opened[32,16,33,0]),0.09)
        self.assertEqual(float(opened[31,16,32,0]),0.0)
        self.assertTrue(np.isfinite(opened).all())

    def test_labpbr_atlas_inputs(self):
        program, draw=self.probe((4,2),["labpbr"],"""
void main() {
    vec3 n=vec3(0.0,0.0,1.0);
    float ao=0.8;
    vec4 optical, properties;
    vec2 uv=vec2(texcoord.x,0.5);
    hnLabMaterial(uv,vec2(0.0),vec2(0.0),vec3(0.4),mat3(1.0),n,ao,optical,properties);
    rgb=gl_FragCoord.y<1.0 ? vec4(ao,optical.a,properties.x,properties.w)
                           : vec4(n,properties.z);
}
""")
        texels=(
            ("normals",3,[192,128,128,255,192,128,128,255]),
            ("specular",4,[128,231,0,255,128,8,255,127]),
        )
        for sampler,unit,rgba in texels:
            texture=self.ctx.texture((2,1),4,bytes(rgba))
            self.addCleanup(texture.release)
            texture.filter=(gl.NEAREST,gl.NEAREST)
            texture.use(unit)
            program[sampler].value=unit
        values=draw()
        np.testing.assert_allclose(values[0,0],[0.8*128/255,1-128/255,1,0],atol=2e-6)
        np.testing.assert_allclose(values[0,3],[0.8*128/255,1-128/255,0,0.5],atol=2e-6)
        self.assertAlmostEqual(float(np.linalg.norm(values[1,0,:3])),1.0,places=5)
        self.assertAlmostEqual(float(values[1,3,3]),1.0,places=5)

    def test_labpbr_conductor_channels(self):
        _, draw=self.probe((8,2),["labpbr"],"""
void main() {
    rgb=vec4(hnConductorF0(230+int(gl_FragCoord.x),vec3(0.5)),1.0);
}
""")
        f0=draw()[0,:,:3]
        n=np.array([0.18299,0.42108,1.3734])
        k=np.array([3.4242,2.3459,1.7704])
        np.testing.assert_allclose(f0[1],((n-1)**2+k*k)/((n+1)**2+k*k),atol=1e-6)
        self.assertGreater(f0[1,0],f0[1,2])
        self.assertTrue(np.all((f0>0)&(f0<1)))

    def test_water_mesh_respects_shore(self):
        original=self.header
        self.header=original.replace("#define HN_WAVE_MESH 0","#define HN_WAVE_MESH 100")
        try:
            program,draw=self.probe((8,2),["water_mesh"],"""
void main() {
    vec3 p=vec3(gl_FragCoord.x<4.0 ? 0.0 : 1.0,0.89,0.0);
    float valid=hnWetCorner(p);
    vec2 world=texcoord*13.0;
    vec3 wave=hnMeshWave(world,1.5,0.7);
    const float h=1.0/64.0;
    float dx=(hnMeshWave(world+vec2(h,0),1.5,0.7).z-
              hnMeshWave(world-vec2(h,0),1.5,0.7).z)/(2.0*h);
    rgb=vec4(valid,wave.z,dx-wave.x,valid*wave.z);
}
""")
        finally:
            self.header=original
        occupancy=np.zeros((64,32,64),dtype=np.uint32)
        occupancy[31:33,16,31:33]=185
        tex=self.ctx.texture3d((64,32,64),1,occupancy.tobytes(),dtype="u4")
        self.addCleanup(tex.release)
        tex.use(3)
        program["hnMap"].value=3
        values=draw()
        np.testing.assert_allclose(values[:,:4,0],1.0)
        np.testing.assert_allclose(values[:,4:,0],0.0)
        np.testing.assert_allclose(values[:,4:,3],0.0)
        self.assertGreater(float(np.max(np.abs(values[:,:4,3]))),0.035)
        np.testing.assert_allclose(values[:,:,2],0.0,atol=0.0001)

    def test_photographic_focus_plane(self):
        previous=self.header
        self.header=previous.replace("#define HN_APERTURE 0.0","#define HN_APERTURE 1.0")
        try:
            _,draw=self.probe((6,2),["focus"],"""
void main() {
    const float distances[6]=float[6](0.3,4.0,8.0,16.0,100.0,1000.0);
    float d=distances[int(gl_FragCoord.x)];
    rgb=vec4(hnCircleOfConfusion(d,1440.0),0,0,1);
}
""")
        finally:
            self.header=previous
        coc=draw()[0,:,0]
        self.assertAlmostEqual(float(coc[2]),0.0,places=6)
        self.assertLess(coc[0],coc[1])
        self.assertGreater(coc[4],coc[3])
        self.assertTrue(np.all(abs(coc)<=23.0))

    def test_height_fog_column(self):
        _,draw=self.probe((32,2),[],"""
void main() {
    float rise=gl_FragCoord.x*2.0;
    float a=hnHeightColumn(71.0,71.0+rise,71.0,12.0);
    float b=hnHeightColumn(71.0+rise,71.0,71.0,12.0);
    rgb=vec4(a,b,hnHeightColumn(71.0,71.0,71.0,12.0),1.0);
}
""")
        values=draw()[0]
        np.testing.assert_allclose(values[:,0],values[:,1],atol=1e-6)
        np.testing.assert_allclose(values[:,2],1.0,atol=1e-6)
        self.assertTrue(np.all(np.diff(values[:,0])<0.0))

    def test_variable_penumbra(self):
        _,draw=self.probe((16,2),["shadow"],"""
void main() {
    float distance=gl_FragCoord.x-0.5;
    float width=hnPenumbra(distance*0.0008,0.0625,0.02);
    rgb=vec4(width,0.0,0.0,1.0);
}
""")
        widths=draw()[0,:,0]
        self.assertAlmostEqual(float(widths[0]),0.88,places=5)
        self.assertTrue(np.all(np.diff(widths)>0.0))
        self.assertLessEqual(float(widths[-1]),5.5)

    def test_crossing_wave_packets(self):
        _,draw=self.probe((128,128),["reflection","water"],"""
void main() {
    vec2 p=texcoord*48.0-24.0;
    float crest, filteredCrest;
    vec2 slope=hnWaterSlope(p,3.7,0.034,crest);
    vec2 filtered=hnWaterSlope(p,3.7,0.65,filteredCrest);
    rgb=vec4(slope,crest,length(filtered));
}
""")
        fields=draw()
        slopes=fields[:,:,:2].reshape(-1,2)
        eigenvalues=np.linalg.eigvalsh(np.cov(slopes.T))
        self.assertGreater(eigenvalues[0],0.21*eigenvalues[1])
        self.assertLess(fields[:,:,3].mean(),0.75*np.linalg.norm(slopes,axis=-1).mean())
        self.assertGreater(float(fields[:,:,2].max()),0.20)

    def test_wave_budget_extremes(self):
        original=self.header
        self.addCleanup(setattr,self,"header",original)
        fields={}
        for layers in (1,2,6,7,8):
            self.header=re.sub(r"#define HN_WAVE_LAYERS \d+",f"#define HN_WAVE_LAYERS {layers}",original)
            _,draw=self.probe((128,128),["reflection","water"],"""
void main() {
    vec2 p=texcoord*4.0-2.0;
    float crest;
    vec2 nearSlope=hnWaterSlope(p,1.35,0.01,crest);
    vec2 farSlope=hnWaterSlope(p,1.35,0.10,crest);
    rgb=vec4(nearSlope,farSlope);
}
""")
            fields[layers]=draw()
            self.assertTrue(np.isfinite(fields[layers]).all())
            self.assertGreater(fields[layers][:,:,:2].std(),0.003)
        self.assertGreater((fields[2]-fields[1]).std(),0.005)
        for layers in (7,8):
            change=fields[layers]-fields[layers-1]
            self.assertGreater(change[:,:,:2].std(),0.002)
            np.testing.assert_allclose(change[:,:,2:],0,atol=1e-6)

    def test_exposure_meter(self):
        _, draw = self.probe((12, 2), ["print"], """
void main() {
    float sampleLevel=exp2(gl_FragCoord.x-7.0)*0.39;
    float ev=hnMeterEV(sampleLevel,sampleLevel);
    float focused=hnMeterEV(sampleLevel,0.39);
    vec3 color=hnPrint(vec3(0.39),gl_FragCoord.xy,0.0,ev);
    rgb=vec4(ev,focused,color.g,1.0);
}
""")
        result = draw()[0]
        self.assertTrue(np.all(np.diff(result[:,0]) <= 0))
        self.assertTrue(np.all(np.diff(result[:,1]) <= 0))
        self.assertEqual(float(result[0,0]),1.0)
        self.assertEqual(float(result[-1,0]),-1.25)
        self.assertTrue(np.all((result[:,2] >= 0) & (result[:,2] <= 1)))

    def test_voxel_lamp_visibility(self):
        program, draw = self.probe((8, 2), ["local_light"], """
void main() {
    vec3 receiver = vec3(0.5,0.5,gl_FragCoord.x);
    vec3 emitter = vec3(6.5,0.5,gl_FragCoord.x);
    bool clear = hnLampRay(receiver,emitter);
    bool reverse = hnLampRay(emitter,receiver);
    bool diagonal = hnLampRay(receiver,emitter+vec3(0.0,0.0,1.0));
    rgb = vec4(float(clear),float(reverse),float(diagonal),1.0);
}
""")
        # Eight rays cross the wall at x=3. The slit occupies two z cells.
        occupancy = np.zeros((64,32,64),dtype=np.uint32)
        occupancy[32:41,16,35] = 3
        occupancy[35:37,16,35] = 0
        texture = self.ctx.texture3d((64,32,64),1,occupancy.tobytes(),dtype="u4")
        self.addCleanup(texture.release)
        texture.use(3)
        program["hnMap"].value = 3
        result = draw()[0,:,:3]
        expected = np.array([0,0,0,1,1,0,0,0])
        np.testing.assert_array_equal(result[:,0],expected)
        np.testing.assert_array_equal(result[:,1],expected)
        self.assertEqual(result[0,2],0.0)
        self.assertEqual(result[3,2],1.0)

    def test_water_current_direction(self):
        _, draw = self.probe((32, 12), ["reflection", "water"], """
void main() {
    vec2 xz = texcoord;
    // Mirror and rotate the projected surface while keeping its world slope.
    if (gl_FragCoord.y >= 4.0) xz.x = 1.0-xz.x;
    if (gl_FragCoord.y >= 8.0) xz = xz.yx;
    float h = gl_FragCoord.x < 16.0 ? -0.3*xz.x+0.2*xz.y : 0.4;
    vec2 direction = hnSurfaceCurrent(vec3(xz.x,h,xz.y));
    rgb = vec4(direction,0.0,1.0);
}
""")
        fields = draw()
        downhill = np.array([0.3,-0.2])/np.sqrt(1.13)
        expected = np.broadcast_to(downhill, fields[:,2:14,:2].shape)
        np.testing.assert_allclose(fields[:,2:14,:2], expected, atol=1e-5)
        np.testing.assert_allclose(fields[:,18:30,:2], 0.0, atol=1e-5)

    def test_interface(self):
        n = 2049
        _, draw = self.probe((n, 2), ["reflection", "water"], """
void main() {
    float t;
    float eta=gl_FragCoord.y<1.0 ? 1.0/1.333 : 1.333;
    float c=(gl_FragCoord.x-0.5)/2048.0;
    float f=hnLiquidFresnel(c,eta,t);
    rgb=vec4(f,t,c,eta);
}
""")
        result = draw()
        c = np.linspace(0, 1, n)
        for row, eta in enumerate((1/1.333, 1.333)):
            t = np.sqrt(np.maximum(0, 1-eta**2*(1-c*c)))
            expected = np.ones_like(c)
            # The total-reflection branch includes grazing incidence, where
            # the polarization fractions alone would produce 0 / 0.
            mask = t > 0
            x, y = c[mask], t[mask]
            expected[mask] = 0.5*(((eta*x-y)/(eta*x+y))**2 + ((x-eta*y)/(x+eta*y))**2)
            np.testing.assert_allclose(result[row,:,0], expected, atol=0.00003)
            np.testing.assert_allclose(result[row,:,1], t, atol=0.00003)
        self.assertEqual(float(result[1, 1024, 0]), 1.0)
        print("Normal incidence reflectance", result[0, -1, 0])

    def test_roughness_and_light(self):
        _, draw = self.probe((128, 1), [], """
void main() {
    vec3 n=vec3(0,1,0);
    float roughness=mix(0.20,0.90,texcoord.x);
    vec3 gloss=hnSpecular(n,n,n,roughness,vec3(0.035));
    float h=texcoord.x;
    vec3 sun=vec3(sqrt(1.0-h*h),h,0);
    vec3 key=hnDirectLight(sun,0.0);
    rgb=vec4(gloss.r,hnLuma(hnBlockLight(h)),key.r,key.b);
}
""")
        line = draw()[0]
        self.assertTrue(np.all(np.diff(line[:, 0]) < 0))
        self.assertTrue(np.all(np.diff(line[:, 1]) > 0))
        self.assertTrue(np.all(line[:, 2:] > 0))
        self.assertGreater(line[5,2]/line[5,3], 2.5)
        self.assertLess(line[-1,2]/line[-1,3], 1.3)

    def test_beam_access(self):
        # An orthographic test shadow camera puts a uniform depth barrier
        # in front of the air samples, then moves it behind them.
        old = self.header
        self.header = old.replace("#define HN_OVERWORLD 1", "#define HN_OVERWORLD 1\n#define HN_LENS 1")
        try:
            p, draw = self.probe((16, 16), [], """
void main() {
    float a=hnBeamAccess(vec3((texcoord-0.5)*0.2,-10.0));
    rgb=vec4(a,0.0,0.0,1.0);
}
""")
        finally:
            self.header = old
        p["shadowModelView"].write(np.eye(4, dtype='f4').tobytes())
        p["shadowProjection"].write(np.diag([1,1,0.02,1]).astype("f4").tobytes())
        p["shadowtex0"].value = 0
        p["eyeBrightnessSmooth"].value = (0,240)
        tex = self.ctx.depth_texture((16, 16))
        self.addCleanup(tex.release)
        tex.compare_func = "<="
        tex.use(0)
        for depth, expected in [(0.15, 0.01), (0.9, 1.0)]:
            tex.write(np.full((16,16), depth, "f4"))
            np.testing.assert_allclose(draw()[:,:,0], expected, atol=1e-4)

    def test_grazing_waves(self):
        # Opposite signs on the two sides of the water surface. Sweep
        # shallow incidence and include steep facets directed away from us.
        _, draw = self.probe((1024,256), ["reflection","water"], """
void main() {
    vec3 face=vec3(0.0,gl_FragCoord.y>128.0 ? 1.0 : -1.0,0.0);
    float c=0.36*texcoord.x;
    vec3 eye=face*c+vec3(sqrt(1.0-c*c),0.0,0.0);
    vec3 r=vec3(0.75*(fract(texcoord.y*2.0)-0.5),0.0,0.12);
    vec3 n=hnLiquidNormal(face,eye,r);
    vec3 old=normalize(face+r*smoothstep(0.0,0.15,c));
    rgb=vec4(dot(face,reflect(-eye,n)),dot(face,reflect(-eye,old)),dot(eye,n),1.0);
}
""")
        a=draw()
        print("Below-surface rays, old and revised", *(int((a[:,:,i]<0).sum()) for i in (1,0)))
        self.assertTrue((a[:,:,1]<0).any())
        self.assertTrue((a[:,:,0]>=0).all())
        self.assertTrue((a[:,:,2]>0).all())
        np.testing.assert_allclose(a[:128],a[128:],atol=1e-6)

    def test_rain_impact(self):
        # Revisit the same negative and positive world positions from a
        # shifted origin. Samples on either side of a cell edge must vanish.
        p, draw = self.probe((256,256), ["impacts"], """
uniform vec2 shift;
void main() {
    vec2 q=(gl_FragCoord.xy-128.0)/64.0;
    vec3 point=hnEffectPos(vec3(q.x-shift.x,0.0,q.y-shift.y));
    vec2 r=hnRainSlope(point.xz,frameTimeCounter,0.03125);
    vec2 distant=hnRainSlope(point.xz,frameTimeCounter,0.15);
    vec2 edge=hnDrop(vec2(floor(point.x),point.z),frameTimeCounter,0.055);
    rgb=vec4(r,length(distant),length(edge));
}
""")
        p["frameTimeCounter"].value=2.12
        p["cameraPosition"].value=(0,0,0)
        a=draw()
        self.assertGreater(a[:,:,:2].std(),0.005)
        self.assertLess(np.abs(a[:,:,:2]).max(),0.23)
        self.assertEqual(np.abs(a[:,:,2:]).max(),0)
        np.testing.assert_allclose(a,a[::4,::4].repeat(4,0).repeat(4,1),atol=1e-6)
        p["cameraPosition"].value=(-0.625,0,1.75)
        p["shift"].value=(-0.625,1.75)
        np.testing.assert_allclose(a,draw(),atol=1e-6)
        p["frameTimeCounter"].value=2.30
        self.assertGreater(np.abs(draw()-a).max(),0.05)

    def test_droplet_selection(self):
        # The legacy path recognizes three opaque, untinted atlas colors.
        # A tinted gray particle, a bubble and a near match must pass through.
        for supports_ids in (False, True):
            original = self.header
            if supports_ids:
                self.header += "#define IRIS_PARTICLE_PROPERTIES_SUPPORT 1\n"
            try:
                _, draw = self.probe((7,1), ["splash"], """
void main() {
    int i=int(gl_FragCoord.x);
    vec3 colors[7]=vec3[7](vec3(0,54,204),vec3(24,72,204),vec3(71,106,204),
        vec3(33,181,255),vec3(24,72,205),vec3(255),vec3(24,72,204));
    vec4 sampleColor=vec4(colors[i]/255.0,1.0);
    vec4 tint=i>=5 ? vec4(0.0,0.2,0.8,1.0) : vec4(1.0);
    bool selected=hnSplash(i==5 ? 201 : 0,sampleColor,tint);
    rgb=vec4(selected ? 1.0 : 0.0);
}
""")
                expected=[0,0,0,0,0,1,0] if supports_ids else [1,1,1,0,0,0,0]
                np.testing.assert_array_equal(draw()[0,:,0],expected)
            finally:
                self.header = original

    def test_silhouette(self):
        # Sweep a diagonal silhouette through subpixel phases. Compare the
        # coverage error against a 32 x 32 subpixel box reference.
        n = 48
        p, draw = self.probe((n,n), ["edges"], """
uniform float strength;
void main() {
    vec3 c=texture(colortex4,texcoord).rgb;
    rgb=vec4(hnEdgeResolve(colortex4,depthtex1,texcoord,c,strength),1.0);
}
""")
        z = self.ctx.texture((n,n), 1, dtype="f4")
        rgb = self.ctx.texture((n,n), 3, dtype="f4")
        for i,(name,t) in enumerate([("depthtex1",z), ("colortex4",rgb)]):
            self.addCleanup(t.release)
            t.use(i)
            p[name].value = i
        def render(mask, depth, strength=0.75, white=0.6):
            color = np.where(mask, white, 0.08).astype("f4")
            z.write(depth.astype("f4"))
            rgb.write(np.repeat(color[:,:,None], 3, axis=2))
            p["strength"].value = strength
            return draw()[:,:,0], color

        y,x = np.indices((n,n))
        # Uneven albedo on a continuous tilted face must be identical.
        original, target = render((x+y)%2, 0.78+0.004*x)
        np.testing.assert_array_equal(original,target)
        original, target = render(x>20, np.where(x>20, 0.9, 1.0))
        np.testing.assert_array_equal(original,target)
        grid=(np.arange(32)+0.5)/32-0.5
        offsets=np.sort((grid[:,None]+grid[None,:]*0.58).reshape(-1))
        error = np.zeros(2)
        for phase in np.arange(16)/16:
            line=x-10+y*0.58-12-phase
            d=np.where(line>0,1.0,0.93)
            smooth, raw=render(line>0,d)
            off,_=render(line>0,d,0)
            np.testing.assert_array_equal(off,raw)
            area=np.searchsorted(offsets,line)/len(offsets)
            ideal=0.08+0.52*area
            error += [np.square(img-ideal).sum() for img in (raw,smooth)]
        print("Diagonal coverage squared error, raw and smoothed",error.round(3))
        self.assertLess(error[1], 0.8*error[0])
        bright,_=render(line>0,d,white=500.0)
        self.assertLess(bright[line<=0].max(),0.6)
        self.assertGreater(bright.max(),499.0)

    def test_local_exchange(self):
        # A wall facing the +Z camera with a raised step on its right.
        # Dark step -> contact shade. Illuminated red step -> diffuse red.
        n = 96
        p, draw = self.probe((n, n), ["indirect"], """
void main() {
    vec3 lit=texture(colortex4,texcoord).rgb;
    rgb=vec4(hnIndirect(colortex4,texcoord,texture(depthtex1,texcoord).x,lit),1.0);
}
""")
        p["gbufferModelView"].write(np.eye(4, dtype="f4").tobytes())
        p["gbufferProjectionInverse"].write(np.eye(4, dtype="f4").tobytes())
        textures = {}
        for i, (name, channels) in enumerate([("depthtex1", 1), ("colortex4", 3), ("colortex5", 4)]):
            tex = self.ctx.texture((n,n),channels,dtype="f4")
            self.addCleanup(tex.release)
            tex.use(i)
            p[name].value = i
            textures[name] = tex
        a = np.full((n,n,4), (0.65,0.65,0.65,5/6), 'f4')
        a[:,48:,3] = 0
        textures["colortex5"].write(a)
        c = np.full((n,n,3),0.3,'f4')
        c[:,48:,:] = 0
        textures["colortex4"].write(c)
        z = np.full((n,n),0.2,'f4')
        textures["depthtex1"].write(z)
        np.testing.assert_allclose(draw()[:,:,0:3], c, atol=1e-5)
        z[:,48:] += 0.045
        textures["depthtex1"].write(z)
        dark = draw()[48,47,:3]
        c[:,48:,0] = 1.5
        textures["colortex4"].write(c)
        bright = draw()[48,47,:3]
        print("Contact, then red bounce", dark.round(4), bright.round(4))
        self.assertLess(dark.max(), 0.29)
        self.assertGreater(bright[0], dark[0] + 0.04)
        np.testing.assert_allclose(bright[1:], dark[1:], atol=1e-5)


if __name__ == "__main__":
    unittest.main(verbosity=2)
