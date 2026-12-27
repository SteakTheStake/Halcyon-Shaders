"""Rasterize two adjacent blocks through the production terrain tessellation pair."""
from pathlib import Path
import re
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import expand, gl
from tools.surface_fixture import foundry_texture
import numpy as np


HEADER = """#version 430 core
#define HN_OVERWORLD 1
#define HN_TERRAIN 1
"""

VARYINGS = """
out vec2 atlas;
out vec2 illumination;
out vec4 tint;
out vec3 relativePos;
out vec3 faceNormal;
flat out int material;
flat out vec2 atlasMidpoint;
flat out vec2 atlasHalfTile;
out vec3 plantLocal;
"""

VERTEX = HEADER + VARYINGS + """
uniform mat4 gbufferModelView, gbufferProjection;
uniform float planeZ;
uniform int blockID;
void main() {
    // The second block starts exactly where the first ends. Its sprite
    // begins at U=0 again, a potential discontinuity in the height field.
    const vec2 corners[4] = vec2[4](vec2(0,0),vec2(1,0),vec2(1,1),vec2(0,1));
    const int order[6] = int[6](0,1,2,0,2,3);
    int blockIndex=gl_VertexID/6;
    vec2 q=corners[order[gl_VertexID%6]];
    relativePos=vec3(q+vec2(float(blockIndex)-1.0,-0.5),planeZ);
    faceNormal=vec3(0,0,1);
    material=blockID;
    tint=vec4(1);
    illumination=vec2(0.3,1.0);
    plantLocal=vec3(q,1.0);
    atlasMidpoint=vec2(0.5);
    atlasHalfTile=vec2(0.5);
    atlas=q;
    gl_Position=gbufferProjection*gbufferModelView*vec4(relativePos,1.0);
}
"""

FRAGMENT = HEADER + VARYINGS.replace("out ", "in ") + """
#ifdef TEST_MESH
in vec3 meshOffset;
uniform float planeZ;
#endif
layout(location=0) out vec4 positionData;
layout(location=1) out vec4 surfaceData;
layout(location=2) out vec4 attributeErrors;
void main() {
    positionData=vec4(relativePos,gl_FragCoord.z);
    surfaceData=vec4(atlas,float(material),tint.a);
    attributeErrors=vec4(length(illumination-vec2(0.3,1.0)),
                         length(atlasMidpoint-vec2(0.5))+length(atlasHalfTile-vec2(0.5)),
                         length(plantLocal-vec3(atlas,1.0)),
                         length(faceNormal-vec3(0,0,1)));
    #ifdef TEST_MESH
        attributeErrors.w+=abs((relativePos-meshOffset).z-planeZ);
    #endif
}
"""


def stage(name, mode):
    source = expand(ROOT / "shaders/program" / f"terrain.{name}.glsl")
    source = re.sub(r"^#define HN_DEPTH_MODE \d+", f"#define HN_DEPTH_MODE {mode}", source, flags=re.M)
    return HEADER + source


class MeshChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        ctx = cls.ctx = gl.create_standalone_context(require=430)
        cls.addClassCleanup(ctx.release)
        cls.programs = {}
        for mode in (1, 2):
            control = stage("tesc", mode)
            evaluation = stage("tese", mode)
            pg = ctx.program(vertex_shader=VERTEX,
                             tess_control_shader=control, tess_evaluation_shader=evaluation,
                             fragment_shader=FRAGMENT.replace('#ifdef TEST_MESH', f'#if {int(mode == 2)}'))
            vao = ctx.vertex_array(pg, [])
            cls.addClassCleanup(pg.release)
            cls.addClassCleanup(vao.release)
            cls.programs[mode] = pg, vao
        # The contrasting edges amplify any unmatched displacement at the seam.
        y, x = np.mgrid[:16, :16]
        source = np.empty((16, 16, 4), "u1")
        source[:, :, :3] = (40 + 9*x + (y % 5)*12)[:, :, None]
        source[:, :, 3] = 255
        cls.sprite = ctx.texture((16, 16), 4, source.tobytes())
        cls.sprite.filter = gl.NEAREST, gl.NEAREST
        cls.soil = ctx.texture3d((64, 32, 64), 1, bytes(64*32*64*4), dtype='u4')
        cls.addClassCleanup(cls.soil.release)
        cls.foundry = foundry_texture(ctx)
        cls.addClassCleanup(cls.sprite.release)
        cls.addClassCleanup(cls.foundry.release)
        cls.outputs = [ctx.texture((256, 256), 4, dtype="f4") for _ in range(3)]
        for output in cls.outputs:
            cls.addClassCleanup(output.release)
        cls.fb = ctx.framebuffer(cls.outputs)
        cls.addClassCleanup(cls.fb.release)

    def draw(self, kind=110, z=-.5, shear=0., mode=2):
        pg, vao = self.programs[mode]
        self.ctx.patch_vertices = 3
        # Keep this orthographic fixture the same size at both distances.
        # At an oblique angle a Z discontinuity exposes the clear color.
        projection = np.eye(4, dtype="f4")
        projection[2, 2] = -.5/z
        projection[0, 2] = shear
        projection[0, 3] = -z*shear
        pg["gbufferProjection"].write(projection.T.copy().tobytes())
        pg["gbufferModelView"].write(np.eye(4, dtype="f4").tobytes())
        pg["blockID"].value = kind
        pg["planeZ"].value = z
        for key, value in {"cameraPosition": (0., 0., 0.), "gtexture": 0, "hnFoundry": 1, "hnSoilMap": 2}.items():
            if key in pg:
                pg[key].value = value
        self.sprite.use(0)
        self.foundry.use(1)
        self.soil.use(2)
        self.fb.use()
        self.fb.clear(0., 0., 0., 0.)
        vao.render(mode=gl.PATCHES, vertices=12)
        pos, sprite, errors = [
            np.frombuffer(t.read(), "f4").reshape(256, 256, 4)[64:192] for t in self.outputs
        ]
        self.assertTrue(np.isfinite(pos).all() and np.isfinite(sprite).all())
        # Include the two shared columns and both diagonals. The outer
        # silhouette can change in the sheared view.
        span = slice(32, -32) if shear else slice(None)
        # The original face and signed displacement recover exactly the
        # plane captured by the shadow caster, even in a recessed patch.
        np.testing.assert_allclose(errors[:, span, :], 0., atol=2.e-5)
        np.testing.assert_allclose(sprite[:, span, 3], 1., atol=2.e-6)
        np.testing.assert_array_equal(sprite[:, span, 2], kind)
        np.testing.assert_allclose(pos[:, span, 3], .5+.5*projection[2, 2]*pos[:, span, 2],
                                   atol=2.e-5)
        return pos, sprite

    def test_rock_displaces_geometry_and_depth(self):
        pos, _ = self.draw()
        for half in np.split(pos, 2, axis=1):
            self.assertGreater(np.ptp(half[:, :, 2]), 1.e-4)
            self.assertGreater(np.ptp(half[:, :, 3]), 5.e-5)

    def test_masonry_joints_in_oblique_views(self):
        for material in range(165, 170):
            for slope in (-1.75, 1.75):
                with self.subTest(material=material, slope=slope):
                    pos, _ = self.draw(kind=material, shear=slope)
                    self.assertGreater(np.ptp(pos[:, 32:-32, 2]), 0.004)

    def test_displacement_fades_before_cutoff(self):
        # This face samples world XY at every distance. The same stone is
        # still displaced at eight blocks, but with reduced amplitude.
        near, _ = self.draw()
        mid, _ = self.draw(z=-8.)
        movement = np.ptp(mid[:, :, 2])
        self.assertGreater(movement, 1.e-5)
        self.assertLess(movement, np.ptp(near[:, :, 2]))

    def test_shared_edge_from_both_sides(self):
        # A crack becomes an overlap when viewed from the opposite side.
        for slope in (-2., 2.):
            with self.subTest(slope=slope):
                self.draw(shear=slope)

    def test_far_foliage_and_parallax_bypass(self):
        y, x = np.mgrid[:128, :256]
        for kind, z, mode in ((110, -25., 2), (105, -.5, 2), (120, -.5, 2), (110, -.5, 1)):
            with self.subTest(kind=kind, z=z, mode=mode):
                pos, sprite = self.draw(kind=kind, z=z, mode=mode)
                np.testing.assert_allclose(pos[:, :, 2], z, atol=1.e-5)
                np.testing.assert_allclose(pos[:, :, 0], (x+.5)/128-1, atol=2.e-5)
                np.testing.assert_allclose(pos[:, :, 1], (y+.5)/128-.5, atol=2.e-5)
                np.testing.assert_allclose(sprite[:, :, 0], (x%128+.5)/128, atol=2.e-5)
                np.testing.assert_allclose(sprite[:, :, 1], (y+.5)/128, atol=2.e-5)


if __name__ == "__main__":
    unittest.main(verbosity=2)
