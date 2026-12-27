"""Offscreen controls for the solar image, pupil, spectral shift and film bypass."""

from pathlib import Path
import re
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl
import numpy as np


WIDTH, HEIGHT = 320, 192
Y, X = np.mgrid[:HEIGHT, :WIDTH]
U, V = (X+0.5)/WIDTH, (Y+0.5)/HEIGHT
SUN = (0.25, 0.15, -1.0)  # image coordinates (0.65, 0.65)
FIELD = np.full((HEIGHT, WIDTH, 3), 0.014, "f4")
DISK = FIELD.copy()
DISK[(X-208)**2+(Y-125)**2 < 10**2] = (7, 6, 4)
PROJECTION = np.array([[0.5*WIDTH/HEIGHT, 0, 0, 0], [0, 0.5, 0, 0],
                       [0, 0, 0, -1], [0, 0, -4.995, 5.005]], "f4")


class PhotoChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        ctx = cls.ctx = gl.create_standalone_context(require=330)
        cls.addClassCleanup(ctx.release)
        lib = ROOT / "shaders/lib"
        header = "\n".join(expand(lib/f"{name}.glsl") for name in ("settings", "environment"))
        inputs = "\nuniform sampler2D colortex0,depthtex0;\nin vec2 texcoord;\n"
        cls.bodies = {
            "flare": header + inputs + expand(lib/"flare.glsl") + """
void main() { result=vec4(hnSolarFlare(texcoord),1.0); }
""",
            "pupil": header + inputs + expand(lib/"focus.glsl") + """
void main() {
    vec2 point=vec2(0.8,0.0), radial=vec2(1.0,0.0);
    vec2 x=hnPupil(point,radial,0.0), y=hnPupil(point.yx,radial,0.0);
    vec2 edge=hnPupil(point,radial,0.55);
    result=vec4(x.x,y.y,edge.x,hnLensUV(vec2(0.0)).x);
}
""",
            "rod": header + inputs + expand(lib/"print.glsl") + """
void main() {
    // Equal photopic luminance at two widely separated RGB primaries.
    vec3 red=vec3(0.008,0,0), blue=vec3(0,0,0.008*0.2126/0.0722);
    result=vec4(hnLuma(red),hnLuma(blue),hnLuma(hnRodResponse(red,1.0)),
                hnLuma(hnRodResponse(blue,1.0)));
}
""",
            "display": expand(ROOT/"shaders/program/display.frag.glsl").replace("gl_FragColor", "result"),
        }
        cls.variants = {}
        size = WIDTH, HEIGHT
        cls.hdr = ctx.texture(size, 3, dtype="f4")
        cls.depth = ctx.texture(size, 1, dtype="f4")
        cls.meter = ctx.texture((1, 1), 4, dtype="f4")
        cls.out = ctx.texture(size, 4, dtype="f4")
        cls.target = ctx.framebuffer([cls.out])
        for obj in (cls.hdr, cls.depth, cls.meter, cls.out, cls.target):
            cls.addClassCleanup(obj.release)
        cls.hdr.repeat_x = cls.hdr.repeat_y = False
        cls.depth.filter = gl.NEAREST, gl.NEAREST

    def render(self, test, image=DISK, *, z=1.0, sun=SUN, flip=False, ev=0.0, time=0.0,
               water=0, eye=(0, 240), **options):
        controls = dict(LENS_STYLE=1, APERTURE=0.0, GRAIN=0.0, STOCK=0, METER=2, EDGE_AA=0.0)
        controls.update(options)
        key = test, tuple(sorted(controls.items()))
        if key not in self.variants:
            src = self.bodies[test]
            for name, value in controls.items():
                src = re.sub(rf"^#define HN_{name} \S+", f"#define HN_{name} {value}", src, flags=re.M)
            src = "#version 330 core\n#define HN_OVERWORLD 1\nlayout(location=0) out vec4 result;\n" + src
            pg = self.ctx.program(vertex_shader=TRIANGLE, fragment_shader=src)
            vao = self.ctx.vertex_array(pg, [])
            self.addClassCleanup(pg.release)
            self.addClassCleanup(vao.release)
            self.variants[key] = pg, vao
        pg, vao = self.variants[key]
        view = np.eye(4, dtype="f4")
        if flip:
            view[1, 1] = view[2, 2] = -1
        for name, m in (("gbufferModelViewInverse", view), ("gbufferProjectionInverse", PROJECTION)):
            if name in pg:
                pg[name].write(m.T.tobytes())
        for name, value in dict(sunPosition=sun, isEyeInWater=water, eyeBrightnessSmooth=eye,
                                frameTimeCounter=time, colortex0=0, depthtex0=1, colortex10=2).items():
            if name in pg:
                pg[name].value = value
        self.hdr.write(np.asarray(image, "f4").tobytes())
        self.hdr.build_mipmaps()
        self.hdr.filter = gl.LINEAR_MIPMAP_LINEAR, gl.LINEAR
        self.depth.write(np.full((HEIGHT, WIDTH), z, "f4").tobytes())
        self.meter.write(np.array([ev, ev, 0, 0.625], "f4").tobytes())
        self.hdr.use(0)
        self.depth.use(1)
        self.meter.use(2)
        self.target.use()
        vao.render(vertices=3)
        pixels = np.frombuffer(self.out.read(), "f4").reshape(HEIGHT, WIDTH, 4)
        self.assertTrue(np.isfinite(pixels).all())
        return pixels

    def test_sun_must_be_visible(self):
        for case in (dict(image=FIELD), dict(image=np.full_like(FIELD, 8.0)), dict(z=0.9),
                     dict(flip=True), dict(sun=(2, 0.1, -1)), dict(sun=(0, 0.1, 1)),
                     dict(water=1), dict(FILM=0), dict(LENS_STYLE=0), dict(GLARE=0.0),
                     dict(DIAGNOSTIC=20)):
            with self.subTest(condition=tuple(case)):
                self.assertFalse(self.render("flare", **case)[:, :, :3].any())

    def test_diffraction_and_internal_reflections(self):
        cinema = self.render("flare")[:, :, :3]
        vintage = self.render("flare", LENS_STYLE=2)[:, :, :3]
        self.assertGreater(cinema[124, 240:258].max(), 0.009)
        self.assertGreater(vintage[157:170, 207].max(), 0.007)
        # The two ghosts lie opposite the solar image across the optical axis.
        for field, scale in ((cinema, 0.53), (vintage, 0.65)):
            ghost = (U-(0.5-0.15*scale))**2+(V-(0.5-0.15*scale))**2 < 0.026**2
            self.assertGreater(field[ghost].max(), 0.002)
            self.assertGreaterEqual(field.min(), 0)
            self.assertLess(field.max(), 0.4)

    def test_pupil_crop_and_focus_travel(self):
        cinema = self.render("pupil", APERTURE=1.0, FOCUS_DISTANCE=2.0)[0, 0]
        far = self.render("pupil", APERTURE=1.0, FOCUS_DISTANCE=60.0)[0, 0]
        clean = self.render("pupil", LENS_STYLE=0, APERTURE=1.0)[0, 0]
        self.assertGreater(cinema[1], 1.45*cinema[0])
        self.assertLess(cinema[2], 0.55*cinema[0])
        self.assertTrue(0 < far[3] < cinema[3] < 0.01)
        np.testing.assert_allclose(clean, [0.8, 0.8, 0.8, 0.0], atol=1e-6)

    def test_display_bypass_and_flat_field(self):
        control = self.render("display", FILM=0, LENS_STYLE=0)
        bypass = self.render("display", FILM=0, LENS_STYLE=2, APERTURE=1.0, GRAIN=0.36, time=4.0)
        np.testing.assert_allclose(control, bypass, atol=1e-6)
        flat = self.render("display", FIELD, LENS_STYLE=0)
        focused = self.render("display", FIELD, LENS_STYLE=2, APERTURE=1.5)
        np.testing.assert_allclose(flat, focused, atol=1e-5)
        noisy = self.render("display", FIELD, GRAIN=0.24)
        changed = self.render("display", FIELD, GRAIN=0.24, time=0.25)
        self.assertGreater(np.std(changed-noisy), 0.002)
        self.assertLess(abs(np.mean(noisy-flat)), 0.0003)

    def test_lateral_color_only_at_edge(self):
        image = FIELD.copy()
        image[:, 18:160] = 0.8
        fringe = self.render("display", image, LENS_STYLE=2)
        separation = np.abs(fringe[:, :, 0]-fringe[:, :, 2])
        self.assertGreater(separation[95, 17:20].max(), 0.06)
        self.assertLess(separation[95, 158:162].max(), 0.001)

    def test_adaptive_meter_and_warm_highlights(self):
        red, blue, dark_red, dark_blue = self.render("rod")[0, 0]
        self.assertAlmostEqual(red, blue, places=7)
        self.assertLess(dark_red, red*0.8)
        self.assertGreater(dark_blue, blue*1.1)
        image = FIELD.copy()
        image[:, WIDTH//2:] = (1.2, 0.2, 0.01)
        def delta(ev):
            active = self.render("display", image, METER=3, ev=ev)
            off = self.render("display", image, METER=3, ev=ev, SCOTOPIC=0)
            return active[:, :, :3]-off[:, :, :3]

        dark = delta(1.0)
        np.testing.assert_allclose(delta(-1.0), 0, atol=1e-6)
        np.testing.assert_allclose(dark[:, 180:], 0, atol=1e-6)
        self.assertLess(dark[:, 20:100, 0].mean(), -0.003)
        self.assertGreater(dark[:, 20:100, 2].mean(), 0.003)
        # The smooth sky channel stays high outdoors after midnight.
        day = self.render("display", FIELD, METER=0)
        night = self.render("display", FIELD, METER=0, flip=True)
        self.assertGreater(night[:, :, 2].mean(), day[:, :, 2].mean())


if __name__ == "__main__":
    unittest.main(verbosity=2)
