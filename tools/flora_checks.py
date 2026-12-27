"""Probe the paired plant displacement and the linear material before lighting."""

from pathlib import Path
import re
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl
import numpy as np


PROBE = """
uniform int kind;
uniform float rain, height, footprint, skylight;
uniform vec3 eye, block, pigment;
uniform bool wrap, displaced, seam;
layout(location=0) out vec4 offsets;
layout(location=1) out vec4 albedo;
layout(location=2) out vec4 normal;
void main() {
    vec2 uv=gl_FragCoord.xy/vec2(128,32);
    float t=wrap ? (gl_FragCoord.x<64.0 ? 0.0 : 3600.0) : 16.0*uv.x;
    vec3 local=vec3(0.0,height,1.0);
    vec3 world=block+local;
    offsets=vec4(hnPlantOffset(kind,world-eye,local,eye,t,rain),1.0);
    vec3 face=vec3(0,0,1), n=face, base=pigment;
    float ao=1.0, through=0.0;
    local=vec3(uv,1.0);
    if(seam) local.y=height;
    world=block+local;
    if(displaced) world+=hnPlantOffset(kind,world-eye,local,eye,t,rain);
    hnPlantSurface(kind,world,local,face,footprint,skylight,base,n,ao,through);
    albedo=vec4(base,ao);
    normal=vec4(n,through);
}
"""


class FloraChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        ctx = gl.create_standalone_context(require=330)
        cls.addClassCleanup(ctx.release)
        body = "#version 330 core\n#define HN_OVERWORLD 1\n"
        body += "\n".join(expand(ROOT / "shaders/lib" / f"{s}.glsl")
                          for s in ("settings", "flora"))
        cls.draws = {}
        for level in (0, 1, 2):
            source = re.sub(r"^#define HN_VEGETATION \d+", f"#define HN_VEGETATION {level}",
                            body, flags=re.M)
            pg = ctx.program(vertex_shader=TRIANGLE, fragment_shader=source+PROBE)
            cls.addClassCleanup(pg.release)
            vao = ctx.vertex_array(pg, [])
            cls.addClassCleanup(vao.release)
            cls.draws[level] = (pg, vao)
        cls.outputs = [ctx.texture((128, 32), 4, dtype="f4") for _ in range(3)]
        for tex in cls.outputs:
            cls.addClassCleanup(tex.release)
        target = ctx.framebuffer(cls.outputs)
        cls.addClassCleanup(target.release)
        target.use()

    def sample(self, kind=105, height=1.0, *, level=1, rain=0.0, footprint=0.002,
               skylight=1.0, eye=(-0.25, 64.5, -2.25), block=(-5, 63, -6), wrap=False,
               pigment=(0.14, 0.38, 0.08), displaced=False, seam=False):
        pg, vao = self.draws[level]
        for name, value in dict(kind=kind, height=height, rain=rain, footprint=footprint,
                                skylight=skylight, eye=eye, block=block, wrap=wrap,
                                pigment=pigment, displaced=displaced, seam=seam).items():
            if name in pg:
                pg[name].value = value
        vao.render(vertices=3)
        result = [np.frombuffer(tex.read(), "f4").reshape(32, 128, 4) for tex in self.outputs]
        self.assertTrue(np.isfinite(result).all())
        return result[0][0, :, :3], result[1], result[2]

    def test_pinned_roots_and_exclusions(self):
        for kind in (105, 120, 130):
            self.assertFalse(self.sample(kind, 0, rain=1)[0].any())
        for kind, level in ((110, 2), (121, 1), (117, 0), (105, 0)):
            shift, color, normal = self.sample(kind, level=level)
            self.assertFalse(shift.any())
            np.testing.assert_allclose(color.mean((0, 1), dtype="f8"), [0.14, 0.38, 0.08, 1])
            self.assertFalse(normal[:, :, 3].any())
        self.assertFalse(self.sample(block=(87, 65, 0))[0].any())

    def test_matching_halves_and_camera_translation(self):
        # Lower top and upper bottom use different block IDs and local origins.
        for level in (1, 2):
            seam = self.sample(130, 1, level=level)[0]
            top = self.sample(131, 0, block=(-5, 64, -6), level=level)[0]
            np.testing.assert_allclose(seam, top, atol=1e-6)
            self.assertGreater(np.linalg.norm(seam), 0.01)
            for kind in (105, 117, 132):
                a = self.sample(kind, level=level)[0]
                b = self.sample(kind, level=level, eye=(1.25, 63.25, 2.25))[0]
                np.testing.assert_allclose(a, b, atol=1e-6)

    def test_gust_response_and_timer_wrap(self):
        motion = {}
        for kind in (105, 117, 118, 119, 120, 131, 132):
            calm = self.sample(kind)[0]
            storm = self.sample(kind, rain=1)[0]
            motion[kind] = np.linalg.norm(calm.std(axis=0))
            self.assertGreater(motion[kind], 0.00025)
            self.assertGreater(np.linalg.norm(storm), np.linalg.norm(calm)*1.25)
            self.assertLess(np.linalg.norm(storm, axis=1).max(), 0.48)
            ends = self.sample(kind, wrap=True, level=2)[0]
            np.testing.assert_allclose(ends[0], ends[-1], atol=0.0005)
        self.assertGreater(motion[105], motion[120])
        self.assertGreater(motion[119], motion[118])
        fine = self.sample(117, level=2)[0]
        self.assertGreater(np.linalg.norm(fine-self.sample(117)[0]), 0.0001)

    def test_petal_hue_and_green_tissue(self):
        for kind, pigment in ((120, (0.05, 0.13, 0.67)), (120, (0.88, 0.85, 0.81)),
                              (131, (0.82, 0.36, 0.04)), (117, (0.79, 0.25, 0.46))):
            # Preserve red, yellow and blue flowers as well as pale petals.
            rgb = self.sample(kind, pigment=pigment)[1][:, :, :3]
            gains = rgb/np.array(pigment)
            self.assertLess(np.ptp(gains, axis=2).max(), 2e-6)
            self.assertGreater(rgb[:, :, 0].std(), 0.0005)
        stem = self.sample(120)[1][:, :, :3].mean((0, 1))
        self.assertGreater(stem[0], 0.17)
        self.assertTrue(0.27 < stem[1] < 0.38)
        self.assertGreater(stem[2], 0.08)

    def test_curved_petal_veins_and_fibrous_stems(self):
        # Fine petal folds diverge up the card. They retain the drawn hue,
        # vary by plant and disappear as the sampling footprint broadens.
        options = dict(pigment=(.90, .36, .08))
        _, color, n = self.sample(120, **options)
        self.assertGreater(np.ptp(n[-1, :, 0]), .40)
        self.assertGreater(color[-1, :, 0].std(), .045)
        self.assertLess(color[-1, :, 0].std(), .17)
        self.assertGreater(np.mean(abs(color[-1, :, 0]-color[19, :, 0])), .05)
        alternate = self.sample(120, block=(-4, 63, -6), **options)[1]
        self.assertGreater(np.mean(abs(color[:, :, 0]-alternate[:, :, 0])), .028)
        moved = self.sample(120, displaced=True, rain=1., **options)[1]
        np.testing.assert_allclose(moved, color, atol=1.e-5)
        far_rgb = self.sample(120, footprint=.1, **options)[1]
        self.assertLess(np.ptp(far_rgb[-1, :, 0]), 1.e-6)
        stem = self.sample(120)[2]
        self.assertGreater(np.max(np.abs(np.diff(stem[-1, :, 0]))), .04)
        far = self.sample(120, footprint=.1, pigment=(.90, .36, .08))[2]
        self.assertLess(np.ptp(far[-1, :, 0]), 1.e-6)

    def test_surface_stays_on_the_moving_card(self):
        for kind in (105, 117, 118, 119, 120, 130, 131, 132):
            _, base, normal = self.sample(kind)
            _, moved, tilted = self.sample(kind, level=2, rain=1, displaced=True)
            np.testing.assert_allclose(moved, base, atol=1e-5)
            np.testing.assert_allclose(tilted, normal, atol=1e-5)
        _, lower, lower_n = self.sample(130, 1, seam=True)
        _, upper, upper_n = self.sample(131, 0, seam=True, block=(-5, 64, -6))
        np.testing.assert_allclose(lower, upper, atol=1e-6)
        np.testing.assert_allclose(lower_n, upper_n, atol=1e-6)
        adjacent = self.sample(105, block=(-4, 63, -6))[2]
        self.assertGreater(np.mean(np.abs(adjacent[:, :, 0]-self.sample(105)[2][:, :, 0])), 0.02)

    def test_veins_and_root_shadow(self):
        _, lit, near = self.sample(117)
        _, shade, far = self.sample(117, footprint=0.12, skylight=0)
        self.assertGreater(lit[:, :, 0].mean(), shade[:, :, 0].mean())
        self.assertGreater(shade[:, :, 2].mean(), lit[:, :, 2].mean())
        np.testing.assert_allclose(np.linalg.norm(near[:, :, :3], axis=2), 1.0, atol=1e-6)
        self.assertGreater(near[:, :, 3].std(), 0.01)
        self.assertLess(far[:, :, 3].std(), 1e-6)
        self.assertFalse(far[:, :, :2].any())
        _, grass, blades = self.sample()
        self.assertLess(grass[0, :, 3].mean(), grass[-1, :, 3].mean())
        self.assertLess(blades[0, :, 3].mean(), blades[-1, :, 3].mean())


if __name__ == "__main__":
    unittest.main(verbosity=2)
