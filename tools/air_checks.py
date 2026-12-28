"""Offscreen tests for Overworld celestial and participating-media shaders."""
from pathlib import Path
import re
import sys
import unittest

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT/"out"/"qa-deps")]
from tools.study import TRIANGLE, expand, gl


class AirProfileChecks(unittest.TestCase):
    def test_disjoint_overworld_profiles(self):
        props = (ROOT/"shaders/shaders.properties").read_text(encoding="utf8")
        profiles = re.findall(r"^uniform\.float\.hn(\w+)Raw=(.+)$", props, re.M)
        counts = dict(Sea=9, Reef=3, Dust=7, Marsh=7, Pine=13, Alpine=7)
        self.assertCountEqual([family for family, _ in profiles], counts.keys())
        named = set()
        for family, expr in profiles:
            ids = re.findall(r"\bBIOME_([A-Z_]+)\b", expr)
            self.assertEqual(len(ids), counts[family], family)
            self.assertRegex(expr, r",\s*0\.0\)+$", family)
            weights = re.findall(r",\s*([0-9.]+)\s*,", expr)
            self.assertEqual(len(weights), expr.count("if("), family)
            self.assertTrue(all(0.0 < float(w) <= 1.0 for w in weights), family)
            for biome in ids:
                self.assertNotIn(biome, named)
                named.add(biome)
        self.assertEqual(len(named), 46)
        neutral = {"PLAINS", "SUNFLOWER_PLAINS", "OCEAN", "DEEP_OCEAN", "BEACH",
                   "LUSH_CAVES", "DRIPSTONE_CAVES", "DEEP_DARK", "THE_VOID"}
        self.assertFalse(named & neutral)


class AirChecks(unittest.TestCase):
    def setUp(self):
        self.ctx = gl.create_standalone_context(require=330)
        self.addCleanup(self.ctx.release)
        self.fb = self.ctx.simple_framebuffer((144, 144), components=4, dtype="f4")
        self.addCleanup(self.fb.release)
        self.fb.use()

    def render(self, code, *, cube=1, size=1.0, phase=0, time=0.0, wet=0.0,
               sky=240, flood=None, curtains=1, climate=None, enabled=1, medium=0,
               camera=(0.75,67.0,0.25), hit=None):
        settings = expand(ROOT/"shaders/lib/settings.glsl")
        overrides = dict(HN_SKY_SHAPE=cube, HN_ORB_SIZE=size, HN_RAIN_CURTAINS=curtains,
                         HN_FLOOD_GI=int(flood is not None), HN_BIOME_AIR=enabled)
        src = "#version 330 core\n#define HN_OVERWORLD 1\n"+settings+"\n"
        if flood is not None:
            src += "#define HN_LENS 1\n"
        for name, value in overrides.items():
            src += f"#undef {name}\n#define {name} {value}\n"
        src += expand(ROOT/"shaders/lib/environment.glsl")
        src += """
in vec2 texcoord;
uniform vec3 testWaterHit;
out vec4 color;
void main() {
    vec2 p = 2.0*texcoord-1.0;
    vec3 ray = normalize(vec3(p.x, 0.35*p.y, -1.0));
    vec3 sun = normalize(vec3(-0.3, 0.8, 0.4));
""" + code + "\n}"
        pg = self.ctx.program(vertex_shader=TRIANGLE, fragment_shader=src)
        values = dict(cameraPosition=camera, viewHeight=1440.0, far=256.0,
                      frameTimeCounter=time, rainStrength=wet, moonPhase=phase,
                      eyeBrightnessSmooth=(0,sky),isEyeInWater=medium)
        if hit is not None:
            values["testWaterHit"]=hit
        for family, weight in (climate or {}).items():
            values["hn"+family+"Air"]=weight
        for name, val in values.items():
            if name in pg:
                pg[name].value = val
        if flood is not None:
            volume = self.ctx.texture3d((64,32,64),3,flood.tobytes(),dtype='f4')
            volume.use(1)
            pg["hnFloodMap"].value=1
        vao = self.ctx.vertex_array(pg, [])
        vao.render(vertices=3)
        pixels = np.frombuffer(self.fb.read(components=4, dtype="f4"), np.float32)
        vao.release()
        pg.release()
        if flood is not None:
            volume.release()
        self.assertTrue(np.isfinite(pixels).all())
        self.assertGreaterEqual(pixels.min(), 0.0)
        return pixels.reshape(144,144,4)

    def test_shaft_strength_and_extinction(self):
        # Place a wall in front of the air, then behind it. The volume may
        # brighten through the opening but must keep the same transmission.
        shadow = self.ctx.depth_texture((16,16))
        self.addCleanup(shadow.release)
        shadow.compare_func = "<="
        shadow.use(0)
        settings = expand(ROOT/"shaders/lib/settings.glsl")
        atmosphere = expand(ROOT/"shaders/lib/environment.glsl")
        def trace(count, gain):
            src = "#version 330 core\n#define HN_OVERWORLD 1\n#define HN_LENS 1\n"+settings
            src += f"""
#undef HN_AIR_SAMPLES
#define HN_AIR_SAMPLES {count}
#undef HN_SHAFT_STRENGTH
#define HN_SHAFT_STRENGTH {gain}
""" + atmosphere + """
out vec4 color;
void main() {
    vec3 p=vec3(0,0,-48);
    vec3 sun=normalize(vec3(0.0,0.4,-1.0));
    vec3 black=hnAtmosphere(vec3(0),p,sun);
    vec3 white=hnAtmosphere(vec3(1),p,sun);
    color=vec4(white-black,hnLuma(black));
}
"""
            pg = self.ctx.program(vertex_shader=TRIANGLE, fragment_shader=src)
            self.addCleanup(pg.release)
            pg["eyeBrightnessSmooth"].value=(0,240)
            pg["cameraPosition"].value=(0,67,0)
            pg["far"].value=256.0
            if "shadowtex0" in pg:
                pg["shadowModelView"].write(np.eye(4,dtype="f4").tobytes())
                pg["shadowProjection"].write(np.diag([1,1,0.01,1]).astype("f4").tobytes())
                pg["shadowtex0"].value=0
            vao = self.ctx.vertex_array(pg, [])
            self.addCleanup(vao.release)
            samples=[]
            for depth in (0.1,0.9):
                shadow.write(np.full((16,16),depth,"f4"))
                vao.render(vertices=3)
                samples.append(np.frombuffer(self.fb.read(components=4,dtype="f4"),np.float32)[:4])
            return np.array(samples)
        disabled = trace(0,1.0)
        off = trace(32,0.0)
        standard = trace(10,1.0)
        bright = trace(32,2.0)
        np.testing.assert_allclose(disabled[0], disabled[1], atol=1e-6)
        np.testing.assert_allclose(off[0], off[1], atol=1e-6)
        for mode in (off, standard, bright):
            np.testing.assert_allclose(mode[:,:3], disabled[:,:3], atol=2e-6)
        self.assertGreater(standard[1,3],standard[0,3]+0.01)
        self.assertGreater(bright[1,3],standard[1,3]+0.01)
        self.assertLess(abs(bright[0,3]-standard[0,3]),0.001)

    MOON = """
    vec3 moonRay=normalize(vec3(p.x*0.064,1.0,-p.y*0.064));
    color=hnOrb(moonRay,vec3(0.0,-1.0,0.0),-moonRay.y,0.0);
    """

    def test_eight_phases(self):
        for cube in (0,1):
            shots = [self.render(self.MOON,cube=cube,phase=n)[...,0] for n in range(8)]
            energy = np.array([m.mean() for m in shots])
            self.assertTrue((np.diff(energy[:5])<0.0).all(),energy)
            self.assertTrue((np.diff(energy[4:])>0.0).all(),energy)
            self.assertGreater(energy[0],11.0*energy[4])
            self.assertGreater(shots[2][:,:72].mean(),9.0*shots[2][:,72:].mean())
            self.assertGreater(shots[6][:,72:].mean(),9.0*shots[6][:,:72].mean())

    def test_orb_size(self):
        for cube in (0,1):
            for sign in (-1,1):
                code = self.MOON.replace("-1.0,0.0),-moonRay",f"{sign}.0,0.0),{sign}.0*moonRay")
                small = self.render(code,cube=cube,size=0.65)[...,3].sum()
                wide = self.render(code,cube=cube,size=1.25)[...,3].sum()
                self.assertAlmostEqual(wide/small,(1.25/0.65)**2,delta=0.08)

    def test_rain_curtains(self):
        code = """
        color=vec4(hnCurtain(vec3(1.0),ray,230.0,sun,rainStrength,
                    frameTimeCounter,cameraPosition,false),1.0);
        """
        np.testing.assert_array_equal(self.render(code),1.0)
        np.testing.assert_array_equal(self.render(code,wet=1.0,curtains=0),1.0)
        storm = self.render(code,wet=1.0)
        self.assertGreater(storm[...,0].std(),0.018)
        self.assertGreater(np.abs(storm-self.render(code,wet=1.0,time=19.0)).mean(),0.005)
        wrap = self.render(code,wet=1.0,time=3600.0)
        self.assertLess(np.abs(storm-wrap).mean(),0.0001)
        code = "color=vec4(hnAtmosphere(vec3(0.05),ray*105.0,sun),1.0);"
        dark = self.render(code,wet=1.0,sky=0)
        np.testing.assert_array_equal(dark,self.render(code,wet=1.0,sky=0,curtains=0))

    def test_air_transmission(self):
        code = """
        vec3 end=vec3(1.0,0.0,0.0)*(0.1+160.0*texcoord.x);
        vec3 white=hnAtmosphere(vec3(1.0),end,sun);
        vec3 black=hnAtmosphere(vec3(0.0),end,sun);
        color=vec4(white-black,1.0);
        """
        clear = self.render(code)[0,:,:3]
        self.assertTrue((np.diff(clear,axis=0)<=1e-5).all())
        self.assertTrue((np.diff(clear[-1])<0.0).all())
        self.assertLess(self.render(code,wet=1.0)[0,-1,0],clear[-1,0])
        self.assertGreater(self.render(code,sky=0)[0,-1,0],clear[-1,0])

    def test_cloud_wind_and_horizon(self):
        code = """
        color=vec4(hnSky(ray,sun,rainStrength,frameTimeCounter,cameraPosition,false),1.0);
        """
        sky = self.render(code,wet=1.0)
        wrap = self.render(code,wet=1.0,time=3600.0)
        self.assertLess(np.abs(sky-wrap).mean(),0.0001)
        land = self.render("color=vec4(hnAtmosphere(vec3(0.3),ray*300.0,sun),1.0);", wet=1.0)
        np.testing.assert_allclose(land[71:74],sky[71:74],atol=1e-5)
        code = """
        vec2 a=hnBankOrigin(cameraPosition.xz,frameTimeCounter);
        vec2 b=hnBankOrigin(cameraPosition.xz,frameTimeCounter+1.0);
        color=vec4(vec3(dot(normalize(a-b),hnWind(frameTimeCounter))),1.0);
        """
        for t in (0,745,3599):
            self.assertGreater(self.render(code,time=t).min(),0.999)

    def test_reflected_weather_stays_at_water_hit(self):
        # Freeze the outgoing directions and the world hit. Only the incoming
        # weather at that hit is under test, before Fresnel or eye-to-hit fog.
        code = """
        vec3 origin=testWaterHit;
        vec3 r=normalize(vec3(p.x,0.55*texcoord.y,-1.0));
        float t=frameTimeCounter;
        float tau=hnBankDepth(r,230.0,origin,t,rainStrength,sun);
        vec3 rain=hnCurtain(vec3(1),r,230.0,sun,rainStrength,t,origin,true);
        vec3 deck=hnSkyAboveBanks(r,sun,0.0,t,origin,true);
        vec3 sky=hnSky(r,sun,rainStrength,t,origin,true);
        color=vec4(tau,hnLuma(rain),hnLuma(deck),hnLuma(sky));
        """
        opts=dict(climate={"Sea":1.0},wet=1.0,time=37.125)
        hit=(0.75,63.875,0.25)
        moved=(64.75,71.0,-31.75)
        # Start directly over the hit, where both origins agree. Preview 18
        # used the hit's altitude but the eye's horizontal position.
        reference=self.render(code,hit=hit,**opts)
        old=self.render(code,camera=moved,hit=(moved[0],hit[1],moved[2]),**opts)
        current=self.render(code,camera=moved,hit=hit,**opts)
        # Require a measurable response when the origin itself moves.
        # A constant or empty sky cannot satisfy this control.
        error=np.abs(old-reference).mean(axis=(0,1))
        if __name__ == "__main__":
            print("Reflected bank depth, rain, deck and sky luminance mean absolute changes")
            print("Camera XZ",error,"Water XZ",np.abs(current-reference).mean(axis=(0,1)))
        self.assertTrue((error>1e-4).all(),error)
        np.testing.assert_allclose(current,reference,rtol=0,atol=1e-6)

    def test_noise_matches_four_corner_interpolation(self):
        # Include negative cells, exact grid intersections and sub-cell samples.
        image = self.render("""
        vec2 q=(floor(gl_FragCoord.xy)-72.0)*vec2(0.375,0.8125);
        vec2 b=floor(q), a=fract(q);
        a=a*a*(3.0-2.0*a);
        float lower=mix(hnHash(b),hnHash(b+vec2(1,0)),a.x);
        float upper=mix(hnHash(b+vec2(0,1)),hnHash(b+1.0),a.x);
        color=vec4(hnNoise(q),mix(lower,upper,a.y),hnNoise(b),hnHash(b));
        """)
        self.assertGreater(image[...,0].std(),0.10)
        np.testing.assert_allclose(image[...,::2],image[...,1::2],rtol=0,atol=2e-6)

    def test_clipped_banks_in_both_directions(self):
        mean = self.render("""
        vec2 a=vec2(0.9999,0.5);
        vec2 b=vec2(1.0001,0.5);
        color=vec4(hnLayerMean(a,b),hnLayerMean(vec2(-1.0,1.0),vec2(-2.0,1.0)));
        """)
        # Only half of the short segment at the upper edge is in the layer.
        np.testing.assert_allclose(mean[0,0],[0.00005,0.75,0,0],atol=2e-7)
        depth = self.render("""
        vec3 up=vec3(0.0,0.5,-0.8660254);
        vec3 above=cameraPosition, below=cameraPosition;
        above.y=210.0;
        below.y=15.0;
        color=vec4(hnBankDepth(-up,230.0,above,0.0,0.0,sun),
                   hnBankDepth( up,230.0,below,0.0,0.0,sun),
                   hnBankDepth( up,230.0,above,0.0,0.0,sun),
                   hnBankDepth(-up,230.0,below,0.0,0.0,sun));
        """,climate={"Alpine":1.0})
        self.assertGreater(depth[...,:2].min(),0.01)
        np.testing.assert_array_equal(depth[...,2:],0.0)

    def test_climate_column(self):
        # Constant ray direction, extending the end point across both interval
        # boundaries should only ever add opacity. The first three blocks stay clear.
        code = """
        float d=texcoord.x*248.0;
        float tau=hnBankDepth(vec3(0,0,-1),d,cameraPosition,frameTimeCounter,rainStrength,sun);
        color=vec4(vec3(tau),1.0);
        """
        for family in ('Sea','Dust','Marsh','Pine','Alpine'):
            profile=self.render(code,climate={family:1})[0,:,0]
            self.assertEqual(profile[0],0.)
            self.assertGreater(profile[-1],0.10)
            self.assertGreaterEqual(np.diff(profile).min(),-1e-6)
            self.assertEqual(profile[-1],profile[-4])
        # Integrating a complete parabolic layer across [-2,2] gives 1/3.
        values=self.render("color=vec4(hnLayerMean(vec2(-2,2),vec2(2,-2)),hnLayerMean(vec2(0,2),vec2(0,2)));")
        np.testing.assert_allclose(values[0,0],[1/3,1/3,1,0],atol=1e-6)

    def test_climate_neutral_interior_and_underwater(self):
        code="color=vec4(hnAtmosphere(vec3(0.03),ray*96.0,sun),1.0);"
        neutral=self.render(code)
        np.testing.assert_allclose(neutral,self.render(code,enabled=0),atol=2e-6)
        for kwargs in (dict(sky=0),dict(medium=1),dict(medium=2),dict(enabled=0)):
            np.testing.assert_allclose(self.render(code,**kwargs),
                self.render(code,climate={'Dust':1},**kwargs),atol=2e-6)
        short=code.replace('96.0','2.0')
        np.testing.assert_allclose(self.render(short),self.render(short,climate={'Marsh':1}),atol=1e-6)

    def test_climate_fade_and_spectral_order(self):
        code="""
        vec3 end=ray*80.0;
        color=vec4(hnAtmosphere(vec3(1),end,sun)-hnAtmosphere(vec3(0),end,sun),1.0);
        """
        def transmission(weights):
            return self.render(code,climate=weights)[71:73,:,:3].mean()
        t=[transmission({'Reef':1.0-x,'Sea':x}) for x in [0,0.25,0.5,0.75,1]]
        self.assertTrue((np.diff(t)<0.).all(),t)
        self.assertGreater(t[0]-t[-1],0.09)
        fog="color=vec4(hnAtmosphere(vec3(0.025),ray*95.0,sun),1.0);"
        dry=self.render(fog,climate={'Dust':1})[72,:,:3].mean(axis=0)
        sea=self.render(fog,climate={'Sea':1})[72,:,:3].mean(axis=0)
        self.assertGreater(dry[0]/dry[2],sea[0]/sea[2]*1.25)

    def test_climate_sky_seam_and_clock(self):
        sky="color=vec4(hnSky(ray,sun,rainStrength,frameTimeCounter,cameraPosition,false),1.0);"
        land="color=vec4(hnAtmosphere(vec3(0.15),ray*300.0,sun),1.0);"
        for family in ('Marsh','Alpine','Sea','Dust'):
            opts=dict(climate={family:1.0},wet=0.55)
            view=self.render(sky,**opts)
            np.testing.assert_allclose(view[71:74],self.render(land,**opts)[71:74],atol=1e-5)
            self.assertLess(np.abs(view-self.render(sky,time=3600.,**opts)).mean(),0.0001)

    def test_water_tints_follow_surface(self):
        # Local vanilla vertex colors, including an uncolored resource-pack
        # sample. Only use the water tint, never the camera's climate.
        def response(rgb, family):
            return self.render(f"""
                vec3 w=hnWaterTintWeights(vec3({rgb})/255.0);
                color=vec4(hnWaterAttenuation(w),w.z);
                """,climate={family:1})[0,0]
        warm=response('67,213,238','Dust')
        cold=response('61,87,214','Reef')
        mud=response('97,123,100','Sea')
        np.testing.assert_array_equal(warm,response('67,213,238','Sea'))
        np.testing.assert_array_equal(response('255,255,255','Sea'),[1,1,1,0])
        np.testing.assert_array_equal(response('63,118,228','Marsh'),[1,1,1,0])
        self.assertGreater(warm[0],warm[1])
        self.assertGreater(warm[1],warm[2])
        self.assertTrue((cold[:3]>warm[:3]).all())
        self.assertGreater(mud[2],4.)
        self.assertGreater(mud[3],0.95)

    def test_solar_color_across_horizon(self):
        # Compare two level rays with the same air mass and opposite
        # bearings. Use scene radiance, independent of exposure or film.
        code = """
        vec3 key=normalize(vec3(0.0,0.42,-1.0));
        vec3 toward=vec3(0,0,-1);
        vec3 bearing=p.x>0.0 ? toward : -toward;
        color=vec4(hnAir(bearing,key,rainStrength),hnLateSun(key));
        """
        clear = self.render(code)[0]
        storm = self.render(code, wet=1.0)[0]
        opposite, solar = clear[0], clear[-1]
        self.assertGreater(solar[0], 1.35*solar[2])
        self.assertGreater(opposite[2], opposite[0])
        self.assertGreater(storm[-1,2], storm[-1,0])
        self.assertLess(abs(storm[-1,0]-storm[0,0]), 0.15*(solar[0]-opposite[0]))
        endpoints = self.render(code.replace("hnLateSun(key)", "hnLateSun(vec3(0,sign(p.x),0))"))
        np.testing.assert_array_equal(endpoints[...,3], 0.0)

    def test_alpine_belt(self):
        # A horizontal sightline through the upper bank should lose more
        # light than the clear gap below or the air well above the summit.
        code = """
        vec3 origin=cameraPosition;
        origin.y=60.0+140.0*texcoord.y;
        float tau=hnBankDepth(vec3(0,0,-1),180.0,origin,frameTimeCounter,rainStrength,sun);
        color=vec4(vec3(tau),1.0);
        """
        profile=self.render(code,climate={'Alpine':1})[:,0,0]
        self.assertGreater(profile[68],profile[38]+0.18)
        self.assertEqual(profile[-1],0.)
        # Pine's low and upper layers are centered at Y=68 and Y=109 in dry air.
        pine=self.render(code,climate={'Pine':1})[:,0,0]
        self.assertGreater(pine[8],0.10)
        self.assertGreater(pine[50],0.04)
        self.assertEqual(pine[-1],0.)
        np.testing.assert_allclose(self.render(code,climate={'Reef':1})[...,0],0.0)

    def test_local_scattering(self):
        code = "color=vec4(hnLampMist(ray,16.0,0.0),1.0);"
        flood = np.zeros((64,32,64,3),dtype=np.float32)
        np.testing.assert_array_equal(self.render(code,flood=flood)[...,:3],0.0)
        flood[22:26,14:18,30:34]=[0.8,0.4,0.1]
        lit = self.render(code,flood=flood)
        self.assertGreater(lit[72,72,0],0.025)
        self.assertGreater(lit[72,72,0],lit[72,72,2]*7.8)
        hidden = self.render(code.replace("16.0","4.0"),flood=flood)
        np.testing.assert_array_equal(hidden[...,:3],0.0)


if __name__ == "__main__":
    unittest.main(verbosity=2)
