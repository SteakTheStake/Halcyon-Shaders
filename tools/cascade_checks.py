"""Isolated 2D light transport experiment. No Iris programs import these shaders."""
import argparse
import json
from pathlib import Path
import sys

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
import moderngl as gl

N = 64
PIXELS = N*N
LEVELS = [1, 2, 4, 8, 16, 32, 64]


def cave():
    # Empty cells are zero. Solids are negative. Opaque sources are positive.
    grid = np.zeros((N,N), dtype=np.float32)
    grid[:, [0,-1]] = -1
    grid[[0,30,-1], :] = -1
    grid[1:30,29] = -1  # ceiling-to-floor one-cell partition
    grid[11:15,24:27] = 1.0
    grid[1:21,12] = -1  # partial occluder for a penumbra
    # A right-angle turn from a low horizontal corridor into a vertical shaft.
    grid[50:,0:33] = -1
    grid[31:42,33:] = -1
    grid[31:,43:] = -1
    grid[44:48,23:27] = 0.72
    return grid


def compile_solver(ctx, method):
    header = f"#version 430 core\n#define N {N}\n"
    if method in ("reference", "bounce"):
        header += f"#define {method.upper()}\n"
    path = Path(__file__).parent
    shader = "control" if method in ("reference", "fill", "bounce") else method
    return ctx.compute_shader(header+(path/"cascade_trace.glsl").read_text()
                              +(path/f"cascade_{shader}.glsl").read_text())


class Solver:
    def __init__(self, ctx, method, quality, smooth=True):
        self.ctx = ctx
        self.method = method
        self.quality = quality
        self.shader = compile_solver(ctx, method)
        self.passes = []
        self.storage = []
        self.smooth = smooth
        self.intervals = {}
        self.output = self.allocate(PIXELS)
        if method == "reference":
            self.append(PIXELS, None, self.output, angles=quality)
        elif method == "fill":
            scratch = self.allocate(PIXELS)
            for i in range(quality+1):
                pair = (scratch,self.output) if (quality-i)%2 == 0 else (self.output,scratch)
                self.append(PIXELS,*pair,span=i)
        elif method == "radial":
            bins = quality
            pair = [self.allocate(PIXELS*bins) for _ in range(2)]
            for level in [3,2,1,0]:
                radius = 1.5*4**level
                self.append(PIXELS*bins,*pair,span=2**level,angles=bins*4**level,
                            nearRadius=radius/4 if level else 0.0,
                            farRadius=radius,last=int(level==3))
                pair.reverse()
            self.append(PIXELS,pair[0],self.output,span=0,angles=bins)
        elif method == "holographic":
            # At span S there are 4*N*N/S probes with S+1 boundaries each.
            head = 0
            for span in LEVELS:
                size = 4*(PIXELS//span)*(span+1)
                self.intervals[span] = (head,size)
                head += size
            self.edges = self.allocate(2*head)
            for span in LEVELS:
                start,count = self.intervals[span]
                prev = self.intervals[max(1,span//2)][0]
                self.append(count, None, None, stage=0, span=span,
                            levelStart=start, adjacentStart=prev, directLength=quality)
            pair = [self.allocate(4*PIXELS) for _ in range(2)]
            for span in LEVELS[-2::-1]:
                start = self.intervals[span][0]
                coarse = self.intervals[span*2][0]
                self.append(4*PIXELS,*pair,stage=1,span=span,levelStart=start,
                            adjacentStart=coarse)
                pair.reverse()
            self.append(PIXELS,pair[0],self.output,stage=3 if smooth else 2)
        else:
            raise ValueError(method)

    def allocate(self, count):
        b = self.ctx.buffer(reserve=count*4)
        self.storage.append(b)
        return b

    def append(self, count, src, dst, **params):
        assert count%64==0
        uniforms = [(self.shader[key],value) for key,value in params.items()]
        self.passes.append((count//64,src,dst,uniforms))

    @property
    def name(self):
        tag = "raw" if not self.smooth else ""
        return f"{self.method}_{self.quality}{tag}"

    def run(self, capture=None):
        if self.intervals:
            self.edges.bind_to_storage_buffer(3)
        for i,(groups,src,dst,uniforms) in enumerate(self.passes):
            if src is not None:
                src.bind_to_storage_buffer(1)
            if dst is not None:
                dst.bind_to_storage_buffer(2)
            for key,value in uniforms:
                key.value = value
            self.shader.run(groups)
            self.ctx.memory_barrier(gl.SHADER_STORAGE_BARRIER_BIT|gl.BUFFER_UPDATE_BARRIER_BIT)
            if capture is not None and dst is not None and self.method in ("radial","holographic"):
                capture[f"{self.name}_pass{i}"] = np.frombuffer(dst.read(),np.float32)

    def result(self):
        v = np.frombuffer(self.output.read(),np.float32).reshape(N,N)
        if not np.isfinite(v).all() or v.min() < -1e-5 or v.max() > 1.0001:
            raise ValueError(f"Invalid {self.name} irradiance {v.min()}..{v.max()}")
        return v

    def measure(self, samples):
        for _ in range(3):
            self.run()
        queries = [self.ctx.query(time=True) for _ in range(samples)]
        for q in queries:
            with q:
                self.run()
        times = np.array([q.elapsed for q in queries])
        if (times <= 0).any() or (times>=0xffffffff).any():
            raise RuntimeError("Invalid GPU timer query")
        return dict(gpu_ms=float(np.median(times)/1e6),
                    p95_ms=float(np.percentile(times,95)/1e6),
                    passes=len(self.passes),
                    buffer_bytes=sum(b.size for b in self.storage))

    def capture(self, layers):
        self.run(layers)
        if self.intervals:
            all_edges = np.frombuffer(self.edges.read(),np.float32).reshape(-1,2)
            for span,(offset,count) in self.intervals.items():
                layers[f"{self.name}_edges{span}"] = all_edges[offset:offset+count]

    def close(self):
        for b in self.storage:
            b.release()
        self.shader.release()


def metrics(field, reference, scene):
    error = field-reference
    open_air = scene==0
    wall = field[4:27,30:33]
    corner = field[55:58,33:36]
    return dict(rmse=float(np.sqrt(np.mean(error[open_air]**2))),
                mean_error=float(np.mean(error[open_air])),
                dark_room_max=float(field[1:30,30:63].max()),
                dark_room_mean=float(field[1:30,30:63].mean()),
                thin_max=float(wall.max()), thin_mean=float(wall.mean()),
                corner_mean=float(corner.mean()), corner_max=float(corner.max()),
                direct_mean=float(field[10:16,17:23].mean()))


def validate(solver, tex, scene, field):
    # A repeat with the lamps switched off must discard all stale state.
    dark = scene.copy()
    dark[dark>0.0] = -1.0
    tex.write(dark.tobytes())
    solver.run()
    np.testing.assert_array_equal(solver.result(), 0.0)
    # Scaling the emitters leaves opacity unchanged and should halve light.
    half = scene.copy()
    half[half>0.0]*=0.5
    tex.write(half.tobytes())
    solver.run()
    np.testing.assert_allclose(solver.result(), field*0.5, atol=1e-5)
    if solver.method=="reference" and solver.quality>=512:
        # A single unit square has an analytic angular size on its centreline.
        box = np.zeros_like(scene)
        box[20,20] = 1.0
        box[:,34] = -1.0
        tex.write(box.tobytes())
        solver.run()
        sample = solver.result()
        for step in (1,2,4,8):
            exact = np.arctan(0.5/(step-0.5))/np.pi
            assert abs(sample[20,20+step]-exact)<=1.0/solver.quality
        np.testing.assert_array_equal(sample[:,35:],0.0)
    tex.write(scene.tobytes())
    solver.run()
    np.testing.assert_allclose(solver.result(), field, atol=1e-6)


def wall_light(ctx, scene):
    pg = compile_solver(ctx,"bounce")
    pg["angles"].value = 1024
    out = ctx.buffer(reserve=PIXELS*16)
    out.bind_to_storage_buffer(2)
    pg.run(PIXELS//64)
    ctx.memory_barrier(gl.BUFFER_UPDATE_BARRIER_BIT)
    field = np.frombuffer(out.read(),dtype=np.float32).reshape(N,N,4)
    out.release()
    pg.release()
    np.testing.assert_array_equal(field[scene>=0],0.0)
    assert np.isfinite(field).all() and 0.0<field.max()<0.421
    # A lit western face of the partition must leave its eastern face unlit.
    assert field[13,29,1]>0.05 and field[13,29,0]==0.0
    return field


def write_report(dest,report,data):
    template = Path(__file__).with_name("cascade_report.html").read_text(encoding="utf8")
    fields = {name:values.ravel().tolist() for name,values in data.items()
              if values.shape==(N,N)}
    payload = json.dumps({**report, "fields":fields},separators=(",",":"))
    (dest/"index.html").write_text(template.replace("__HALCYON_DATA__",payload),encoding="utf8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--samples", type=int, default=15, choices=range(3,32))
    parser.add_argument("--layers", action="store_true", help="Save intermediate intervals")
    args = parser.parse_args()
    ctx = gl.create_standalone_context(require=430)
    report = dict(gpu=ctx.info["GL_RENDERER"], driver=ctx.info["GL_VERSION"],
                  size=N, samples=args.samples, results={})
    scene = cave()
    data = {"scene": scene}
    tex = ctx.texture((N,N),1,scene.tobytes(),dtype="f4")
    tex.use(0)
    data["walls"] = wall_light(ctx,scene)
    walls = ctx.texture((N,N),4,data["walls"].tobytes(),dtype="f4")
    walls.use(1)
    scenarios = [
        ("reference",1024), ("reference",512), ("reference",16),
        ("reference",24), ("reference",32),
        ("fill",4), ("fill",16), ("fill",32),
        ("radial",4), ("radial",8), ("radial",16), ("radial",32), ("radial",64),
        ("holographic",4,False), ("holographic",4), ("holographic",8),
    ]
    print(report["gpu"],report["driver"])
    print(f"{'Method':>21}   median ms   p95 ms   KiB       RMSE    wall max      corner     direct    bounce RMSE   turn")
    for config in scenarios:
        solver = Solver(ctx,*config)
        stats = solver.measure(args.samples)
        field = solver.result()
        data[solver.name] = field
        stats.update(metrics(field,data["reference_1024"],scene))
        if config == ("reference",1024):
            assert stats["thin_max"]==0.0 and stats["corner_mean"]==0.0
            assert stats["direct_mean"]>0.05
        validate(solver,tex,scene,field)
        if args.layers:
            solver.capture(data)
        solver.shader["secondary"].value = True
        solver.run()
        scatter = solver.result()
        data[solver.name+"_secondary"] = scatter
        stats["secondary"] = metrics(scatter,data["reference_1024_secondary"],scene)
        if config==("reference",1024):
            assert stats["dark_room_max"]==0.0
            assert stats["secondary"]["dark_room_max"]==0.0
            assert stats["secondary"]["corner_mean"]>0.005
        if config==("holographic",4):
            assert stats["thin_max"]<1e-6 and stats["dark_room_max"]<1e-6
            assert stats["rmse"]<0.012 and stats["secondary"]["rmse"]<0.009
        report["results"][solver.name] = stats
        print(f"{solver.name:>21} {stats['gpu_ms']:11.4f} {stats['p95_ms']:8.4f}"
              f" {stats['buffer_bytes']/1024:6.1f} {stats['rmse']:10.6f}"
              f" {stats['thin_max']:11.6f} {stats['corner_mean']:11.6f} {stats['direct_mean']:10.6f}"
              f" {stats['secondary']['rmse']:11.6f} {stats['secondary']['corner_mean']:11.6f}")
        solver.close()
    tex.release()
    walls.release()
    ctx.release()
    dest = ROOT/"out"/"cascades"
    dest.mkdir(parents=True,exist_ok=True)
    (dest/"metrics.json").write_text(json.dumps(report,indent=2)+"\n")
    np.savez_compressed(dest/"transport.npz",**data)
    write_report(dest,report,data)


if __name__=="__main__":
    main()
