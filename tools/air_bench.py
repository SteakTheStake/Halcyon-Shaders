"""Compare the atmosphere with an archived preview using frozen offscreen inputs."""
import argparse
from pathlib import Path
import sys
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT/"out/qa-deps")]
import numpy as np
from tools.study import TRIANGLE, draw, expand, gl

SIZE = (2560, 1440)
# Family, camera height, rain, seconds. The dry controls sit in the upper layer.
SCENES = (("Sea", 65., 1., 37.125), ("Pine", 110., 0., 745.), ("Alpine", 128., 0., 3599.5))
RAYS = {
    "terrain": """
        vec3 ray=normalize(vec3(p.x,0.35*p.y,-1.0));
        float d=128.0*texcoord.x;
        float span=mix(d,230.0,smoothstep(0.68,0.985,length(ray.xz)*d/128.0));
    """,
    "sky": """
        vec3 ray=normalize(vec3(p.x,0.575*texcoord.y,-1.0));
        const float span=230.0;
    """,
    "reflection": """
        vec3 eyeRay=normalize(vec3(p.x,-0.575*texcoord.y,-1.0));
        vec2 ripple=vec2(p.y,p.x)*0.032;
        vec3 ray=reflect(eyeRay,normalize(vec3(ripple.x,1.0,ripple.y)));
        altitude-=2.0-0.1*p.x;
        const float span=230.0;
    """,
    # Probe both sides of the cutoff, near fade, interval ends and horizon.
    "edges": """
        const float ends[6]=float[6](3.0,4.0,24.0,36.0,101.0,230.0);
        int i=int(gl_FragCoord.x);
        float span=ends[i/3]+float(i%3-1)*0.001;
        float slope=(gl_FragCoord.y-256.5)*0.00001;
        vec3 ray=normalize(vec3(0.4,slope,-1.0));
    """,
}


def archived_air(archive):
    # Keep the archived atmosphere and its callers together. Previews 17 and
    # 18 passed only an altitude, including in the reflected sky.
    files = ("lib/climate", "lib/math", "lib/sky", "lib/storm", "lib/environment",
             "lib/water", "lib/surf", "lib/light", "program/resolve.frag", "program/lens.frag")
    return {f"shaders/{p}.glsl": archive.read(f"shaders/{p}.glsl").decode("utf8") for p in files}


def sources(archive):
    old = archived_air(archive)
    base = "#version 330 core\n#define HN_OVERWORLD 1\n" + expand(ROOT/"shaders/lib/settings.glsl") + "\n"
    return [base + expand(ROOT/"shaders/lib/environment.glsl", override)
            for override in (old, None)]


def draw_pair(ctx, fb, shaders, mode):
    body = """
    in vec2 texcoord;
    out float tau;
    void main() {
        vec2 p=2.0*texcoord-1.0;
        float altitude=cameraPosition.y;
    """ + RAYS[mode] + """
        vec3 origin=cameraPosition;
        origin.y=altitude;
        tau=hnBankDepth(ray,span,BENCH_ORIGIN,frameTimeCounter,rainStrength,normalize(sunPosition));
    }
    """
    # Measure identical bank paths even for reflections. The full storm
    # comparison below exercises each version's actual surface origin.
    programs = []
    for shader in shaders:
        legacy = "float hnBankDepth(vec3 ray,float dist,float altitude," in shader
        probe = body.replace("BENCH_ORIGIN", "altitude" if legacy else "origin")
        programs.append(ctx.program(vertex_shader=TRIANGLE, fragment_shader=shader+probe))
    vaos = [ctx.vertex_array(pg, []) for pg in programs]
    probes = mode == "edges"
    ctx.viewport = (0, 0, 18, 513) if probes else (0, 0, *SIZE)
    for family, height, rain, time in SCENES:
        pixels = []
        for pg, vao in zip(programs, vaos):
            pg["cameraPosition"].value = (-19.25, height, 7.75)
            pg["sunPosition"].value = (0.21, 0.105, -1.)
            pg["rainStrength"].value = rain
            pg["frameTimeCounter"].value = time
            for name, *_ in SCENES:
                pg["hn"+name+"Air"].value = float(name == family)
            vao.render(vertices=3)
            data = np.frombuffer(fb.read(viewport=ctx.viewport, components=1, dtype="f4"), np.float32)
            if not np.isfinite(data).all() or data.min() < 0 or data.max() == 0:
                raise ValueError(f"Invalid optical depth in {family} {mode}")
            pixels.append(data)
        error = np.abs(pixels[0] - pixels[1])
        if error.max() > 0.0001:
            raise ValueError(f"Optical depth changed in {family} {mode} by {error.max()}")
        print(f"{family:7} {mode:11} | {error.max():.4g} {error.mean():.4g}", end="")
        if not probes:
            # Alternate order, queue all GPU timestamps before reading any.
            queries = [[ctx.query(time=True) for _ in range(96)] for _ in vaos]
            for start, order in ((0, (0, 1)), (48, (1, 0))):
                for i in order:
                    for _ in range(12):
                        vaos[i].render(vertices=3)
                    for q in queries[i][start:start+48]:
                        with q:
                            vaos[i].render(vertices=3)
            ns = np.array([[q.elapsed for q in batch] for batch in queries])
            if np.any((ns <= 0) | (ns >= 0xffffffff)):
                raise RuntimeError("Invalid GPU timestamps")
            old, new = np.median(ns, axis=1)/1e6
            print(f" | {old:.4f} {new:.4f} {100*(new/old-1):+.1f}%", end="")
        print()
    for resource in vaos + programs:
        resource.release()


def compare_scene(ctx, archive):
    # The geometry, exposure, weather and clocks do not advance between draws.
    old = archived_air(archive)
    passes = ("resolve.frag.glsl","sea.glsl","lens.frag.glsl")
    results = [[], []]
    print("Frozen storm at 1440p, medians in ms for resolve / water / lens")
    for i in (0, 1, 1, 0):
        timings = {}
        img = draw(ctx, SIZE, "storm", {}, timings, air="Sea", sources=None if i else old)
        costs = [timings[p] for p in passes]
        results[i].append(costs)
        print("current" if i else Path(archive.filename).stem, *(f"{v:.4f}" for v in costs))
        if not i:
            reference = np.asarray(img, dtype=np.int16)
        else:
            error = np.abs(np.asarray(img, dtype=np.int16)-reference)
            print("Display RGB absolute differences, max and mean",error.max(),error.mean())
            print("Changed channels",np.count_nonzero(error),"of",error.size)
    prev, now = np.mean(results, axis=1)
    print("Paired change (%)", np.round(100*(now/prev-1), 2))


if __name__ == "__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--baseline", type=Path, default=ROOT/"out/previous/preview17.zip")
    parser.add_argument("--scene", action="store_true", help="Also compare the complete frozen storm passes")
    args=parser.parse_args()
    ctx = gl.create_standalone_context(require=330)
    try:
        with ZipFile(args.baseline) as archive:
            shaders = sources(archive)
            fb = ctx.simple_framebuffer(SIZE, components=1, dtype="f4")
            fb.use()
            print(ctx.info["GL_RENDERER"], SIZE, "offscreen bank only, 24 warmups + 96 draws per version")
            print("Family  Ray         | absolute tau max mean | median ms", args.baseline.stem, "current change")
            for mode in RAYS:
                draw_pair(ctx, fb, shaders, mode)
            fb.release()
            if args.scene:
                compare_scene(ctx, archive)
    finally:
        ctx.release()
