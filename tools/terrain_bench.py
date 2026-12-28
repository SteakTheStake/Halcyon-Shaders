"""Compare the near solid pass on a grid. This measures GPU draw time, not game FPS."""
import argparse
from pathlib import Path
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
import numpy as np
from tools.terrain_mesh_checks import VERTEX, FRAGMENT
from tools.study import gl, expand
from tools.surface_fixture import foundry_texture


GRID = VERTEX.replace('    material=blockID;', """
    vec2 index=vec2(blockIndex%16,blockIndex/16);
    relativePos=vec3(index+q-8.0,planeZ);
    if(blockID==135){
        relativePos=vec3(q.x+index.x-8.0,-2.0,-q.y-index.y);
        faceNormal=vec3(0,1,0);
    }
    material=blockID;""")
# Keep the production interface live with the same small fragment on each draw.
PIXEL = (FRAGMENT.replace('#ifdef TEST_MESH', '#if 1')
         .replace('in vec3 meshOffset;', 'in vec3 meshOffset,meshNormal;')
         .replace('vec4(relativePos,', 'vec4(relativePos+meshNormal,'))


def pipeline(ctx, archive, bypass):
    with zipfile.ZipFile(archive) as z:
        files = {n: z.read(n).decode() for n in z.namelist()
                 if n.endswith(('.glsl', '.tcs', '.tes', '.gsh'))}
    stem = 'shaders/world0/gbuffers_terrain_solid.'

    def stage(ext):
        key = stem + ext
        if bypass and ext == 'tes':
            # The intermediate names only exist between evaluation and geometry.
            files[key] = '\n'.join(row for row in files[key].splitlines() if 'hnPatch_' not in row)
        return expand(ROOT / key, files).replace('430 compatibility', '430 core')

    geom = stage('gsh') if not bypass and stem + 'gsh' in files else None
    pg = ctx.program(vertex_shader=GRID, tess_control_shader=stage('tcs'),
                     tess_evaluation_shader=stage('tes'), geometry_shader=geom,
                     fragment_shader=PIXEL)
    for key, value in [('planeZ', -2.), ('model', (1., 0.)), ('cameraPosition', (0., 0., 0.))]:
        if key in pg:
            pg[key].value = value
    pg['gbufferModelView'].write(np.eye(4, dtype='f4').tobytes())
    return pg, ctx.vertex_array(pg, [])


def draw_grid(ctx, programs, soil, kind):
    grid = np.zeros((64, 32, 64), 'u4')
    proj = np.diag([.125, .125, .08, 1.]).astype('f4')
    if kind == 135:
        grid[:, 13, :] = (135 << 24) | 0x9e5120
        proj = np.array([[.125, 0, 0, 0], [0, .03, -.125, -.94],
                         [0, .1, 0, 0], [0, 0, 0, 1]], 'f4')
    else:
        grid[29, :, :] = (kind << 24) | 63
    soil.write(grid.tobytes())
    for pg, _ in programs:
        pg['gbufferProjection'].write(proj.T.copy().tobytes())
        pg['blockID'].value = kind

    times = [[] for _ in programs]
    for k in range(48):
        for j in range(len(programs)):
            i = (k + j) % len(programs)
            _, vao = programs[i]
            query = ctx.query(time=True)
            with query:
                for _ in range(6):
                    vao.render(mode=gl.PATCHES, vertices=16 * 16 * 6)
            elapsed = query.elapsed / 6_000_000
            if k >= 8:
                times[i].append(elapsed)
    return np.median(times, axis=1), np.percentile(times, 95, axis=1)


def measure(ctx, baseline, current):
    fb = ctx.framebuffer([ctx.texture((512, 512), 4, dtype='f2') for _ in range(3)])
    fb.use()
    ctx.patch_vertices = 3
    soil = ctx.texture3d((64, 32, 64), 1, dtype='u4')
    sprite = ctx.texture((16, 16), 4, bytes([120, 100, 80, 255]) * 256)
    # Bind neutral LabPBR inputs so the albedo sprite cannot accidentally
    # suppress the native relief and tuft workload on mapped configurations.
    textures = [('gtexture', sprite), ('hnFoundry', foundry_texture(ctx)), ('hnSoilMap', soil),
                ('normals', ctx.texture((16,16),4,bytes([128,128,255,255])*256)),
                ('specular', ctx.texture((16,16),4,bytes(16*16*4)))]
    programs = [pipeline(ctx, baseline, False), pipeline(ctx, current, True),
                pipeline(ctx, current, False)]
    for i, (name, tex) in enumerate(textures):
        tex.use(i)
        for pg, _ in programs:
            if name in pg:
                pg[name].value = i
    print(ctx.info['GL_RENDERER'], '16 x 16 faces, 512 x 512, 8 warmups and 40 interleaved samples')
    print('Each group in ms shows baseline, current without geometry stage, current')
    for kind, name in [(135, 'Turf'), (165, 'Stone bricks'), (168, 'Clay bricks'), (110, 'Rock')]:
        median, high = draw_grid(ctx, programs, soil, kind)
        print(name, 'median', median, 'p95', high, flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--baseline', type=Path, default=ROOT / 'out/previous/preview27.zip')
    parser.add_argument('--current', type=Path, default=ROOT / 'out/Halcyon-Native.zip')
    args = parser.parse_args()
    context = gl.create_standalone_context(require=430)
    try:
        measure(context, args.baseline, args.current)
    finally:
        context.release()
