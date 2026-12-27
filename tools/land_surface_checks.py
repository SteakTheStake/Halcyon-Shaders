"""GPU probes of world-space wear, airborne particles and solar coverage."""

from pathlib import Path
import re
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl
import numpy as np


SURFACE = """
uniform int kind;
uniform float pixelSpan, skylight;
uniform vec3 paint, keyDirection;
uniform bool top;
layout(location=1) out vec4 shape;
void main() {
    // Exactly representable positions across negative and positive chunks.
    vec2 q=gl_FragCoord.xy/16.0-vec2(11.0,9.0);
    vec3 world=top ? vec3(q.x,64.0,q.y) : vec3(q.x,q.y+64.0,-7.0);
    vec3 face=top ? vec3(0,1,0) : vec3(0,0,1);
    vec3 relative=world-cameraPosition;
    vec3 base=paint, n=face;
    hnWeatherSurface(kind,relative,face,pixelSpan,skylight,0.0,base,n);
    // A fixed orthogonal camera and a moving eye isolate the two lobes.
    vec3 fixedLight=hnGrainLight(kind,-face*3.0,face,face,paint,normalize(keyDirection),pixelSpan);
    vec3 localLight=hnGrainLight(kind,relative,n,face,base,normalize(keyDirection),pixelSpan);
    result=vec4(base,hnLuma(fixedLight));
    shape=vec4(n,hnLuma(localLight));
}
"""

JOINS = """
uniform int kind;
uniform vec3 joint, along, across;
void main() {
    // A solid front face spans the join. The 256 rows run along the trunk.
    vec2 q=gl_FragCoord.xy/256.0-0.5;
    vec3 p=joint+q.x*across+q.y*along;
    vec3 face=abs(cross(across,along));
    vec3 base=vec3(0.40,0.29,0.19), n=face;
    hnWeatherSurface(kind,p-cameraPosition,face,1.0/256.0,1.0,1.0,base,n);
    result=vec4(base,1.0);
}
"""

PARTICLES = """
uniform float limitZ;
uniform vec3 lightAxis;
void main() {
    // Octahedral directions include all six exact axes as well as oblique
    // rays. A black background isolates the contribution in linear RGB.
    vec2 uv=(gl_FragCoord.xy-0.5)/256.0-1.0;
    vec3 ray=vec3(uv,1.0-abs(uv.x)-abs(uv.y));
    if(ray.z<0.0) ray.xy=(1.0-abs(ray.yx))*mix(vec2(-1),vec2(1),greaterThanEqual(ray.xy,vec2(0)));
    result=vec4(hnAirParticles(vec3(0),normalize(ray),limitZ,lightAxis),1.0);
}
"""

HIGHLANDS = """
uniform vec3 lightAxis;
uniform float height, skyAccess, pageSize;
void main() {
    vec2 q=gl_FragCoord.xy/16.0-8.0;
    vec3 w=vec3(q.x,height,q.y);
    vec3 n=vec3(0,1,0);
    vec3 rock=vec3(0.2);
    hnFrost(w,n,pageSize,lightAxis,skyAccess,rock,n);
    vec3 rim=hnPeakLight(w,vec3(1,0,0),lightAxis,skyAccess,vec3(1),vec3(1));
    vec3 grit=hnSaltation(w,pageSize,skyAccess,lightAxis,vec3(1));
    result=vec4(rock.b-0.2,rim.r,grit.r,length(n));
}
"""

ECLIPSE = """
void main() {
    vec3 up=vec3(0,1,0);
    result=vec4(hnSolarCoverage(),hnLuma(hnDirectLight(up,0.0)),
                hnLuma(hnSkyFill(up,0.0)),hnLuma(hnDirectLight(-up,0.0)));
}
"""


class LandSurfaceChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        ctx = cls.ctx = gl.create_standalone_context(require=330)
        cls.addClassCleanup(ctx.release)
        cls.variants = {}
        cls.targets = {}
        cls.probes = {
            "wear": (256, 2, ("relief", "patina"), SURFACE),
            "joins": (256, 1, ("relief", "patina"), JOINS),
            "air": (513, 1, ("motes",), PARTICLES),
            "sun": (1, 1, (), ECLIPSE),
            "ridge": (256, 1, ("uplands",), HIGHLANDS),
        }

    def draw(self, name, options, uniforms, dimension="OVERWORLD"):
        width, count, libs, body = self.probes[name]
        key = name, dimension, tuple(sorted(options.items()))
        if key not in self.variants:
            src = f"#version 330 core\n#define HN_{dimension} 1\nlayout(location=0) out vec4 result;\n"
            src += "\n".join(expand(ROOT / "shaders/lib" / f"{lib}.glsl")
                             for lib in ("settings", "environment", *libs))
            for flag, value in options.items():
                src = re.sub(rf"^#define HN_{flag} \S+", f"#define HN_{flag} {value}", src, flags=re.M)
            pg = self.ctx.program(vertex_shader=TRIANGLE, fragment_shader=src+body)
            vao = self.ctx.vertex_array(pg, [])
            self.addClassCleanup(pg.release)
            self.addClassCleanup(vao.release)
            self.variants[key] = pg, vao
        if name not in self.targets:
            outputs = [self.ctx.texture((width, width), 4, dtype="f4") for _ in range(count)]
            for tex in outputs:
                self.addClassCleanup(tex.release)
            target = self.ctx.framebuffer(outputs)
            self.addClassCleanup(target.release)
            self.targets[name] = target, outputs
        pg, vao = self.variants[key]
        for uniform, value in uniforms.items():
            if uniform in pg:
                pg[uniform].value = value
        target, outputs = self.targets[name]
        target.use()
        vao.render(vertices=3)
        values = [np.frombuffer(tex.read(), "f4").reshape(width, width, 4) for tex in outputs]
        for value in values:
            self.assertTrue(np.isfinite(value).all(), name)
        return values

    def wear(self, kind, *, pixel=0.005, color=(0.47, 0.35, 0.26), sky=1.0,
             eye=(-3.25, 65.5, -1.25), top=False, rain=0.0, marsh=0.0, dust=0.0,
             light=(0, 0, 1), level=1):
        return self.draw("wear", dict(PATINA=level), dict(
            kind=kind, cameraPosition=eye, pixelSpan=pixel, skylight=sky, paint=color, top=top,
            rainStrength=rain, hnMarshAir=marsh, hnDustAir=dust, keyDirection=light))

    def ridge(self, h=190, sky=1., pixel=.003, light=(1., .02, 0.), dust=0., rain=0., t=1.):
        return self.draw("ridge", dict(BIOME_AIR=1), dict(
            lightAxis=light, height=h, skyAccess=sky, pageSize=pixel, rainStrength=rain,
            hnDustAir=dust, hnAlpineAir=0., frameTimeCounter=t))[0]

    def test_evening_summit_and_frost(self):
        peak = self.ridge()
        self.assertGreater(peak[:,:,0].std(), 0.02)
        self.assertGreater(peak[:,:,1].mean(), 0.8)
        np.testing.assert_allclose(peak[:,:,3], 1., atol=1.e-5)
        for hidden in (self.ridge(h=64), self.ridge(sky=0), self.ridge(light=(0,1,0))):
            np.testing.assert_allclose(hidden[:,:,:2], 0., atol=1.e-5)
        np.testing.assert_allclose(self.ridge(pixel=.23)[:,:,0], 0., atol=1.e-5)

    def test_exposed_sand_in_motion(self):
        def day(**kw):
            return self.ridge(h=64, dust=1., light=(0,1,0), **kw)[:,:,2]
        self.assertGreater(np.mean(abs(day()-day(t=2.))), .003)
        for no_drift in (day(sky=.15), day(pixel=.25), day(rain=1.), self.ridge()[:,:,2]):
            np.testing.assert_array_equal(no_drift, 0.)

    def test_mirage_blocks_near_silhouettes(self):
        # A white strip above a black desert floor should appear below the
        # apparent horizon only when its depth lies beyond the receiver.
        source = "#version 330 core\n#define HN_OVERWORLD 1\n"
        source += "\n".join(expand(ROOT / "shaders/lib" / f"{lib}.glsl")
                            for lib in ("settings", "environment"))
        source += "\nuniform sampler2D depthtex0,colortex0;\n"
        source += expand(ROOT / "shaders/lib/desert.glsl")
        source += """
            out vec4 result;
            void main() {
                vec2 uv=vec2(0.5,0.49);
                result=vec4(hnMirage(vec3(0),uv,0.999),1);
            }
        """
        pg = self.ctx.program(vertex_shader=TRIANGLE, fragment_shader=source)
        self.addCleanup(pg.release)
        quad = self.ctx.vertex_array(pg, [])
        self.addCleanup(quad.release)
        image = np.zeros((512, 1, 3), "f4")
        image[256:] = 1.
        light = self.ctx.texture((1,512),3,image.tobytes(),dtype="f4")
        depth = self.ctx.texture((1,512),1,dtype="f4")
        target = self.ctx.texture((1,1),4,dtype="f4")
        for tex in (light,depth,target):
            self.addCleanup(tex.release)
        surface = self.ctx.framebuffer([target])
        self.addCleanup(surface.release)
        surface.use()
        light.use(0)
        depth.use(1)
        for k,v in dict(colortex0=0,depthtex0=1,eyeBrightnessSmooth=(0,240),
                        sunPosition=(0.,1.,0.),hnDustAir=1.).items():
            pg[k].value=v
        for name in ("gbufferModelViewInverse","gbufferModelView"):
            pg[name].write(np.eye(4,dtype="f4").tobytes())

        def sample(block, distance=100., rain=0.):
            depth.write(np.full((512,1),block,dtype="f4").tobytes())
            pg["rainStrength"].value=rain
            pg["gbufferProjectionInverse"].write(np.diag([1.,1.,-1.,1./distance]).astype("f4").tobytes())
            quad.render(vertices=3)
            return np.frombuffer(target.read(),"f4")[0]

        self.assertGreater(sample(1.), .15)
        for hidden in (sample(.9), sample(1.,distance=10.), sample(1.,rain=1.)):
            self.assertEqual(hidden, 0.)

    def join_profile(self, kind, axis, tangent, center):
        image, = self.draw("joins", {}, dict(
            kind=kind, joint=center, along=tuple(axis), across=tuple(tangent),
            cameraPosition=(33.625, 66.375, 1.125), rainStrength=0.0,
            hnMarshAir=0., hnDustAir=0.))
        # Compare the join with two parallel strips 0.047 blocks away.
        # A linear gradient cancels. A regular bright collar does not.
        grain = image[:, 24:-24, 0]
        profile = grain.mean(axis=1)
        band = profile[126:130].mean()
        sides = 0.5*(profile[114:118].mean()+profile[138:142].mean())
        return band/sides-1.0, grain.std(axis=1).mean()

    def test_wood_grain_crosses_full_block_joins(self):
        # First fixture is the stripped oak in the Roots scene at y=67.
        x, y, z = np.eye(3, dtype="f4")
        for axis, tangent, center, kinds in (
            (y, x, (35.5, 67., -1.), (144, 115)),
            (x, y, (36., 67.5, -1.), (145, 138)),
            (z, y, (35., 67.5, -1.), (146, 139)),
        ):
            for kind in kinds:
                with self.subTest(kind=kind):
                    excess, contrast = self.join_profile(kind, axis, tangent, center)
                    self.assertLess(abs(excess), 0.015)
                    self.assertGreater(contrast, 0.01)

    def test_edge_wear_is_selective(self):
        # Same spot and stain as the upright log. Sand and stone are continuous.
        # Boards, masonry and end grain retain the exposed-edge treatment.
        for kind in (110, 111, 128, 129, 139, 146):
            with self.subTest(kind=kind):
                excess, _ = self.join_profile(kind, (0, 1, 0), (1, 0, 0), (35.5, 67., -1.))
                if kind in (110, 111):
                    self.assertLess(abs(excess), 0.015)
                else:
                    self.assertGreater(excess, 0.15)

    def test_fixed_world_grain_and_distance_fade(self):
        for kind in (107, 110, 111, 115, 128, 129):
            with self.subTest(kind=kind):
                base, shape = self.wear(kind)
                moved, moved_shape = self.wear(kind, eye=(3.5, 68.25, 0.75))
                self.assertTrue((base[:, :, :3] >= 0).all() and (base[:, :, :3] <= 1).all())
                np.testing.assert_allclose(base[:, :, :3], moved[:, :, :3], atol=1e-5)
                np.testing.assert_allclose(shape[:, :, :3], moved_shape[:, :, :3], atol=1e-5)
                np.testing.assert_allclose(np.linalg.norm(shape[:, :, :3], axis=2), 1, atol=1e-6)
                far, flat = self.wear(kind, pixel=0.65)
                self.assertLess(np.abs(far[:, :, :3]-[0.47, 0.35, 0.26]).max(), 1e-6)
                self.assertLess(np.abs(flat[:, :, :3]-[0, 0, 1]).max(), 1e-6)
                self.assertFalse(far[:, :, 3].any() or flat[:, :, 3].any())

    def test_fibers_and_reflection_follow_the_cut(self):
        for kind in (115, 128):
            x, n = self.wear(kind, light=(0.5, 0, 1))
            y, _ = self.wear(kind, light=(0, 0.5, 1))
            fast, slow = (0, 1) if kind == 115 else (1, 0)
            self.assertGreater(n[:, :, fast].std(), 2*n[:, :, slow].std())
            bright, faint = (x, y) if kind == 115 else (y, x)
            self.assertGreater(bright[0, 0, 3], 4*faint[0, 0, 3])
            back, _ = self.wear(kind, light=(0, 0, -1))
            self.assertFalse(back[:, :, 3].any())

    def test_copper_oxidation_and_deposits(self):
        copper, _ = self.wear(134, color=(0.82, 0.25, 0.09))
        waxed, _ = self.wear(107, color=(0.82, 0.25, 0.09))
        np.testing.assert_allclose(waxed[:, :, 0], .82, atol=1.e-6)
        neutral, _ = self.wear(107, color=(0.5, 0.5, 0.5))
        self.assertLess(copper[:, :, 0].min(), 0.65)
        self.assertGreater(copper[:, :, 1].max(), 0.27)
        np.testing.assert_allclose(neutral[:, :, :3], 0.5, atol=1e-6)
        dry, _ = self.wear(107, top=True, color=(0.2, 0.2, 0.2), dust=1)
        washed, _ = self.wear(107, top=True, color=(0.2, 0.2, 0.2), dust=1, rain=1)
        self.assertGreater(dry[:, :, 0].max(), 0.25)
        np.testing.assert_allclose(washed[:, :, :3], 0.2, atol=1e-6)
        def growth(sky):
            stone = self.wear(110, sky=sky, top=True)[0]
            moss = self.wear(110, sky=sky, top=True, marsh=1)[0]
            return np.max(np.abs(stone-moss))
        self.assertEqual(growth(0), 0)
        self.assertGreater(growth(0.8), 0.03)

    def test_mineral_glints_require_detail_and_incident_light(self):
        def gleam(level, light=(0, 0, 1), pixel=0.005):
            return self.wear(114, level=level, light=light, pixel=pixel)[1][:, :, 3]
        self.assertFalse(gleam(1).any())
        self.assertFalse(gleam(2, light=(0, 0, -1)).any())
        self.assertFalse(gleam(2, pixel=0.15).any())
        self.assertGreater(gleam(2).max(), 0.001)

    def air(self, *, time=12.5, level=1, hit=32, sky=240, lamp=0, forest=0, night=False,
            rain=0, water=0, blind=0, dimension="OVERWORLD", caves=1):
        out = self.draw("air", dict(MOTES=level, CAVERNS=caves), dict(
            limitZ=hit, lightAxis=(0, -1 if night else 1, 0), frameTimeCounter=time,
            cameraPosition=(-7.625, 63.25, -3.875), eyeBrightnessSmooth=(lamp, sky),
            hnPineAir=forest, rainStrength=rain, isEyeInWater=water, blindness=blind), dimension)
        return out[0][:, :, :3]

    def test_particle_occlusion_and_illumination(self):
        for case in (dict(hit=0.2), dict(water=1), dict(blind=1), dict(rain=1), dict(sky=0),
                     dict(night=True), dict(sky=0, lamp=240, caves=0)):
            self.assertFalse(self.air(**case).any(), case)
        lit = self.air()
        self.assertGreater(lit.max(), 0.001)
        self.assertLess(np.mean(lit > 0.0001), 0.03)
        near = self.air(hit=2.4)
        self.assertTrue((near <= lit+1e-6).all())
        self.assertGreater(lit.sum(), near.sum())
        self.assertGreater(self.air(sky=0, lamp=240).max(), 0.001)
        self.assertGreater(self.air(level=2).sum(), lit.sum())

    def test_leaf_and_firefly_motion(self):
        grove = self.air(forest=1, level=2)
        later = self.air(forest=1, level=2, time=13.0)
        self.assertGreater(np.abs(grove-later).max(), 0.05)
        insects = self.air(forest=1, level=2, night=True)
        self.assertGreater((insects[:, :, 1]-insects[:, :, 0]).max(), 0.01)

    def test_particle_clock_wrap(self):
        for dim in ("OVERWORLD", "NETHER"):
            before = self.air(time=3600, dimension=dim, lamp=240, forest=1, level=2)
            after = self.air(time=0, dimension=dim, lamp=240, forest=1, level=2)
            self.assertGreater(after.max(), 0.01)
            relative = np.sqrt(np.sum((before-after)**2)/np.sum(after**2))
            self.assertLess(relative, 0.15, dim)
            print(f"{dim} particle wrap relative RMS {relative:.5f}")

    def sun(self, mode, day=4, tick=6000):
        return self.draw("sun", dict(ECLIPSE=mode), dict(worldDay=day, worldTime=tick))[0][0, 0]

    def test_eclipse_cycle_and_endpoints(self):
        clear, partial, total = (self.sun(mode) for mode in (0, 2, 3))
        self.assertAlmostEqual(clear[0], 0.0, places=5)
        self.assertAlmostEqual(total[0], 1.0, places=5)
        self.assertTrue(0.3 < partial[0] < 0.8)
        self.assertTrue(np.all(clear[1:3] > partial[1:3]) and np.all(partial[1:3] > total[1:3]))
        self.assertLess(total[1], 0.01*clear[1])
        self.assertGreater(total[2], 0.03*clear[2])
        self.assertAlmostEqual(clear[3], total[3], places=6)
        for day in (3, 5, 12, 35):
            np.testing.assert_allclose(self.sun(1, day), clear, atol=2e-6)
        for day in (4, 36):
            np.testing.assert_allclose(self.sun(1, day), total, atol=2e-6)

    def test_eclipse_ingress_and_egress(self):
        offsets = (0, 16, 30, 75, 140, 230, 320, 430, 570, 695, 785, 810, 920)
        a = np.array([self.sun(1, tick=6000-i) for i in offsets])
        b = np.array([self.sun(1, tick=6000+i) for i in offsets])
        np.testing.assert_allclose(a, b, atol=2e-6)
        np.testing.assert_allclose(a[-1], self.sun(0), atol=2e-6)
        self.assertTrue(np.all(np.diff(a[:, 0]) <= 1e-6))
        self.assertTrue(np.all(np.diff(a[:, 1:3], axis=0) >= -1e-6))
        self.assertGreater(np.ptp(a[:, 0]), 0.99)
        self.assertLess(np.ptp(a[:, 3]), 1e-6)


if __name__ == "__main__":
    unittest.main(verbosity=2)
