"""Close-up terrain probes with synthetic sprites and the production detail atlas."""
from pathlib import Path
import sys
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl
from tools.surface_fixture import FOUNDRY, foundry_texture, surface_variant
import numpy as np


BODY = """
uniform int materialID;
uniform vec3 offset;
uniform float footprint, extent;
uniform bool filtered, authored, exactEdges;
layout(location=1) out vec4 normalData;
void main() {
    vec2 q=gl_FragCoord.xy/256.0;
    vec3 face=vec3(0,0,1),n=face;
    vec3 base=vec3(0.19,0.3,0.14);
    if(!authored && hnGroundMaterial(materialID) && hnLowResolutionTile(vec2(extent))) {
        if(filtered) {
            // Extend one pixel past each edge and into the magenta neighbour.
            vec2 uv=vec2(0.5)+(q-0.5)*0.5625;
            if(exactEdges) {
                vec2 local=(gl_FragCoord.xy-0.5)/255.0;
                uv=vec2(0.5)+(local-0.5)*(2.0*extent);
            }
            base=hnGroundSample(uv,vec2(0.5),vec2(extent),vec3(1),base,footprint,
                                hnContinuousFace(materialID,face));
        } else {
            vec3 p=vec3(2.0*q-1.0,-4.0)+(offset-cameraPosition);
            hnSurfaceDetail(materialID,p,face,footprint,base,n);
        }
    }
    result=vec4(base,1);
    normalData=vec4(n,length(n));
}
"""


class TerrainTags(unittest.TestCase):
    def test_state_filters(self):
        states = {}
        for line in (ROOT / "shaders/block.properties").read_text().splitlines():
            if not line.startswith("block."):
                continue
            key, _, value = line.partition("=")
            tags = value.split()
            self.assertTrue(tags, key)
            for tag in tags:
                for condition in tag.split(":")[2:]:
                    self.assertRegex(condition, r"^[^=]+=[^=]+$", tag)
            states[int(key[6:])] = set(tags)
        for log, bark, axis in [(115, 140, "y"), (138, 141, "x"), (139, 142, "z")]:
            self.assertEqual(len(states[log]), 9)
            stripped = 144 + (115,138,139).index(log)
            self.assertEqual({s.replace('minecraft:', 'minecraft:stripped_') for s in states[log]}, states[stripped])
            self.assertEqual({s.replace('_log:', '_wood:') for s in states[stripped]}, states[stripped+3])
            self.assertEqual({s.replace("_log:", "_wood:") for s in states[log]}, states[bark])
            self.assertTrue(all(s.endswith(":axis="+axis) for s in states[log]))
        self.assertIn("minecraft:wheat", states[143])
        self.assertFalse(states[143] & states[105])


class SurfaceChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        ctx = cls.ctx = gl.create_standalone_context(require=330)
        cls.addClassCleanup(ctx.release)
        atlas = np.empty((32, 32, 4), "f4")
        atlas[:] = (1., 0., 1., 1.)
        atlas[8:24, 8:24] = (.1, .55, 0., 1.)
        atlas[8:24, 16:24, 1] = .82
        atlas[8, 8:24, 0] = .42  # Distinguish the upper and lower sprite borders.
        atlas[15, 15] = (1., 0., 0., .1)
        cls.atlas = ctx.texture((32, 32), 4, atlas.tobytes(), dtype="f4")
        cls.addClassCleanup(cls.atlas.release)
        cls.foundry = foundry_texture(ctx)
        cls.addClassCleanup(cls.foundry.release)
        cls.targets = [ctx.texture((256, 256), 4, dtype="f4") for _ in range(2)]
        for target in cls.targets:
            cls.addClassCleanup(target.release)
        cls.fb = ctx.framebuffer(cls.targets)
        cls.addClassCleanup(cls.fb.release)
        cls.programs = {}
        src = "#version 330 core\n#define HN_OVERWORLD 1\nuniform sampler2D gtexture;\n"
        src += "layout(location=0) out vec4 result;\n"
        src += "\n".join(expand(ROOT / "shaders/lib" / (name+".glsl"))
                         for name in ("settings", "environment", "relief", "surface"))
        cls.source = src
        for detail, enabled in ((1, 0), (1, 1), (2, 1)):
            frag = surface_variant(src, detail, enabled)
            pg = ctx.program(vertex_shader=TRIANGLE, fragment_shader=frag+BODY)
            if enabled:
                pg["hnFoundry"].value = 1
            vao = ctx.vertex_array(pg, [])
            cls.programs[detail, enabled] = pg, vao
            cls.addClassCleanup(pg.release)
            cls.addClassCleanup(vao.release)

    def draw(self, kind, step=.002, detail=1, camera=(0., 0., 0.), foundry=1, missing=False, **options):
        program, vao = self.programs[detail, foundry]
        for key, value in dict(filtered=False, authored=False, exactEdges=False, extent=.25, materialID=kind,
                               footprint=step, cameraPosition=camera, gtexture=0).items():
            program[key].value = options.get(key, value)
        self.atlas.use(0)
        (self.atlas if missing else self.foundry).use(1)
        self.fb.use()
        vao.render(vertices=3)
        c, n = [np.frombuffer(t.read(), "f4").reshape(256, 256, 4) for t in self.targets]
        self.assertTrue(np.isfinite(c).all() and np.isfinite(n).all())
        np.testing.assert_allclose(n[:, :, 3], 1., atol=2.e-6)
        self.assertTrue((n[:, :, 2] > 0).all())
        return c[:, :, :3], n[:, :, :3]

    def test_foundry_layout_and_wrapping(self):
        # Cross both seams of each tile, with one axis beyond 1 and one below 0.
        frag = surface_variant(self.source, 1, 1) + """
uniform ivec2 tile;
uniform float shift;
void main() {
    vec2 uv=(gl_FragCoord.xy-128.0-shift)/512.0+vec2(1,0);
    result=hnFoundrySample(tile,uv);
}
"""
        pg = self.ctx.program(vertex_shader=TRIANGLE, fragment_shader=frag)
        self.addCleanup(pg.release)
        vao = self.ctx.vertex_array(pg, [])
        self.addCleanup(vao.release)
        self.foundry.use(1)
        pg["hnFoundry"].value = 1
        self.fb.use()
        data = np.frombuffer(FOUNDRY.read_bytes(), "u1").reshape(1024, 1024, 4)
        i = np.arange(-128, 128)
        for x, y in ((0, 0), (1, 0), (0, 1), (1, 1)):
            pg["tile"].value = (x, y)
            tile = data[y*512:(y+1)*512, x*512:(x+1)*512]
            for shift in (0., .5):
                pg["shift"].value = shift
                vao.render(vertices=3)
                actual = np.frombuffer(self.targets[0].read(), "f4").reshape(256, 256, 4)
                # A sample on the corner averages four texels from the same quadrant.
                offsets = (0, -1) if shift else (0,)
                taps = [tile[np.ix_((i+dy)%512, (i+dx)%512)] for dy in offsets for dx in offsets]
                expected = np.mean(taps, axis=0) / 255.
                np.testing.assert_allclose(actual, expected, atol=1.e-6, err_msg=str((x, y, shift)))

    def test_foundry_changes_relief_and_preserves_fallback(self):
        for kind in (110, 111, 115, 135):
            old = self.draw(kind, foundry=0)
            fallback = self.draw(kind, missing=True)
            current = self.draw(kind)
            for baseline, absent in zip(old, fallback):
                np.testing.assert_allclose(absent, baseline, atol=2.e-6, err_msg=str(kind))
            self.assertGreater(np.mean(abs(current[1]-old[1])), .001, kind)

    def test_foundry_footprint_fade(self):
        # Invert only the detail atlas to isolate its contribution from the
        # broad relief that should still be visible past 0.016 blocks/pixel.
        inverted = np.bitwise_not(np.frombuffer(FOUNDRY.read_bytes(), "u1"))
        other = self.ctx.texture((1024, 1024), 4, inverted.tobytes(), dtype="f1")
        self.addCleanup(other.release)
        for detail in (1, 2):
            for step in (.009, .013, .0159, .016, .024):
                with self.subTest(detail=detail, footprint=step):
                    original = self.draw(110, step, detail)
                    with patch.object(self, "foundry", other):
                        changed = self.draw(110, step, detail)
                    # Bound the largest color or normal jump, even on a single pixel.
                    peak = max(np.max(abs(a-b)) for a, b in zip(original, changed))
                    if step == .009:
                        near = peak
                        self.assertGreater(peak, .01)
                    elif step == .013:
                        self.assertLess(peak, .8*near)
                        self.assertGreater(peak, .1*near)
                    elif step < .016:
                        self.assertLess(peak, .001)
                    else:
                        self.assertLess(peak, 2.e-6)

    def test_atlas_border_and_cutout(self):
        c, _ = self.draw(110, filtered=True)
        self.assertEqual(c[:, :, 2].max(), np.float32(.14))
        self.assertLessEqual(c[:, :, 0].max(), .191)
        np.testing.assert_allclose(c[120, 120], (.19, .3, .14), atol=1.e-5)
        self.assertGreater(len(np.unique(c[32, :, 1])), 8)

    def test_continuous_faces_at_exact_sprite_edges(self):
        # Opposing edges coincide in world space. Each exact corner averages
        # the four in-tile corners in sRGB before conversion to linear light.
        for kind in (110, 111, 115, 138, 140, 142, 151, 156, 159, 164):
            with self.subTest(material=kind):
                c, _ = self.draw(kind, filtered=True, exactEdges=True)
                np.testing.assert_allclose(c[0], c[-1], atol=2.e-6)
                np.testing.assert_allclose(c[:, 0], c[:, -1], atol=2.e-6)
                rim = np.concatenate((c[0], c[:, 0]))
                # Magenta neighbours and the cutout fallback both contain blue.
                np.testing.assert_allclose(rim[:, 2], 0., atol=1.e-6)
                self.assertGreater(rim[:, 1].min(), .25)
                expected = ((np.array([.26, .685])+.055)/1.055)**2.4
                np.testing.assert_allclose(c[0, 0, :2], expected, atol=2.e-6)
        # Cut log ends and bricks keep separate borders without atlas bleed.
        for kind in (139, 137):
            c, _ = self.draw(kind, filtered=True, exactEdges=True)
            self.assertGreater(c[0, -1, 1]-c[0, 0, 1], .2)
            self.assertGreater(c[0, 0, 0]-c[-1, 0, 0], .1)
            np.testing.assert_allclose(c[[0, -1], :, 2], 0., atol=1.e-6)

    def test_bark_relief_vs_stripped_timber(self):
        for bark, stripped, across in ((115, 144, 0), (138, 145, 1),
                                        (140, 147, 0), (141, 148, 1)):
            with self.subTest(bark=bark):
                outer, rough = self.draw(bark)
                inner, smooth = self.draw(stripped)
                # A ridge changes the normal across its width. Rotating the
                # trunk must rotate the dominant normal component as well.
                strength = rough[:, :, across].std()
                self.assertGreater(strength, 2.*rough[:, :, 1-across].std())
                self.assertGreater(strength, 1.35*smooth[:, :, across].std())
                self.assertGreater(outer[:, :, 1].std(), 1.25*inner[:, :, 1].std())

    def test_material_exclusions(self):
        for args in (dict(kind=110, authored=True), dict(kind=110, extent=.5),
                     dict(kind=101), dict(kind=105), dict(kind=107), dict(kind=117)):
            c, n = self.draw(**args)
            np.testing.assert_array_equal(c, np.broadcast_to(c[0, 0], c.shape))
            self.assertEqual(n[:, :, 2].min(), 1.)

    def test_geometry_and_falloff(self):
        for kind in (110, 111, 112, 114, 115, 126, 127, 128, 129, *range(135, 143), *range(144, 165)):
            color, shape = self.draw(kind)
            self.assertGreater(shape[:, :, :2].std(), .015, kind)
            self.assertGreater(color[:, :, 1].std(), .006, kind)
            far, flat = self.draw(kind, step=.24)
            self.assertEqual(flat[:, :, 2].min(), 1.)
            self.assertEqual(np.ptp(far[:, :, 0]), 0.)
            second = self.draw(kind, camera=(13.5, -19.25, .5))
            np.testing.assert_array_equal(second[0], color)
            np.testing.assert_array_equal(second[1], shape)

    def test_long_journey_and_bark(self):
        # Keep the same fractional surface at a distant lattice repeat.
        c, n = self.draw(139)
        bark, _ = self.draw(142)
        self.assertGreater(np.mean(abs(c-bark)), .013)
        program, _ = self.programs[1, 1]
        program["offset"].value = (131072., -131072., 0.)
        try:
            distant = self.draw(139, camera=(131072., -131072., 0.))
            np.testing.assert_array_equal(c, distant[0])
            np.testing.assert_array_equal(n, distant[1])
        finally:
            program["offset"].value = (0., 0., 0.)

    def test_log_orientation_and_fine_layer(self):
        for kind, fast in ((115, 1), (138, 0), (128, 0)):
            c, _ = self.draw(kind)
            spread = [np.diff(c[:, :, 0], axis=i).std() for i in (0, 1)]
            self.assertGreater(spread[fast], 2.*spread[1-fast])
        for step in (.002, .015):
            a = self.draw(111, step, detail=1)[1]
            b = self.draw(111, step, detail=2)[1]
            if step < .01:
                self.assertGreater(np.mean(abs(a-b)), .01)
            else:
                np.testing.assert_allclose(a, b, atol=2.e-6)


if __name__ == "__main__":
    unittest.main()
