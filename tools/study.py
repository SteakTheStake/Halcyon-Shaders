"""Render original test fixtures with the pack's GLSL in a standalone GL context."""
import argparse
from pathlib import Path
import re
import sys
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT/"out"
sys.path.insert(0, str(OUT/"qa-deps"))
import moderngl as gl

TRIANGLE = """#version 330 core
out vec2 texcoord;
void main() {
    texcoord=vec2((gl_VertexID<<1)&2,gl_VertexID&2);
    gl_Position=vec4(texcoord*2.-1.,0,1);
}
"""

def expand(path, sources=None):
    source = None if sources is None else sources.get(path.relative_to(ROOT).as_posix())
    return re.sub(r'^\s*#include "/([^"]+)"', lambda m: expand(ROOT/"shaders"/m[1], sources),
                  source if source is not None else path.read_text(encoding="utf8"), flags=re.M)

def planet_textures(ctx, pg, unit=0):
    """Bind the same maps and sampler units used by the End resolve program."""
    textures = []
    for name, file in {"hnJet":"jet","hnCirrus":"cirrus","hnOceanWorld":"sea","hnWeatherDeck":"weather","hnRegolith":"regolith","hnCrater":"relief"}.items():
        if name not in pg:
            continue
        with Image.open(ROOT / "shaders/textures/orbit" / (file+".png")) as image:
            tex=ctx.texture(image.size,3,image.convert("RGB").tobytes())
        tex.use(unit)
        pg[name].value=unit
        textures.append(tex)
        unit+=1
    return textures

def draw(ctx, size, scene, settings, timings=None, *, air=None, sources=None):
    width, height = size
    end = scene == "orbit"
    # The standalone fixtures have no shadow volume, material or contact targets.
    settings = dict(HN_MATERIAL_REFLECTIONS=0, HN_LOCAL_REFLECTIONS=0, HN_LAMPLIGHT=0,
                    HN_FLOOD_GI=0, HN_CONTACT_SHADOWS=0) | settings
    forward = np.array([-1.0, 0.52, -0.25] if end else [0.,0.,-1.])
    forward /= np.linalg.norm(forward)
    right = np.cross(forward, [0,1,0])
    right /= np.linalg.norm(right)
    view = np.eye(4)
    view[:3,:3] = [right,np.cross(right,forward),-forward]
    y = 0.435 if end else 0.575
    far = 121.
    z = 1/far
    inv = np.array([[y*width/height,0,0,0],[0,y,0,0],[0,0,0,-1],[0,0,(z-10)/2,(z+10)/2]])
    inputs = dict(gbufferModelViewInverse=view,gbufferModelView=view.T,gbufferProjectionInverse=inv.T,
                  cameraPosition=(0.35,66.25,0.31), viewWidth=width,viewHeight=height,
                  waterTint=(0.35,0.49,0.31) if scene=="marsh" else (0.21,0.58,0.76),
                  eyeBrightnessSmooth=(0,240), frameTimeCounter=37.125, rainStrength=float(scene=="storm"), far=far,
                  sunPosition=(0.21,0.105,-1.) if scene=="sunset" else (-0.64,0.87,-0.25))
    if air is not None:
        inputs["hn"+air+"Air"]=1.0
    def render(file, samplers, outputs, flags=""):
        body=expand(ROOT/file,sources)
        # Translate just the compatibility-profile output names for core GL.
        header="#version 330 core\n#define HN_"+("END" if end else "OVERWORLD")+" 1\n"+flags
        if "gl_FragData" in body or "gl_FragColor" in body:
            for i in range(len(outputs)):
                header+=f"layout(location={i}) out vec4 rt{i};\n"
                body=body.replace(f"gl_FragData[{i}]",f"rt{i}").replace("gl_FragColor","rt0")
        for key,value in settings.items():
            body=re.sub(r"^#define "+key+r" \S+",f"#define {key} {value}",body,flags=re.M)
        pg=ctx.program(vertex_shader=TRIANGLE,fragment_shader=header+body)
        for key,value in inputs.items():
            if key in pg:
                if isinstance(value,np.ndarray): pg[key].write(value.astype("f4").tobytes())
                else: pg[key].value=value
        for i,(key,tex) in enumerate(samplers.items()):
            tex.use(i)
            if key in pg: pg[key].value=i
        planets=planet_textures(ctx,pg,len(samplers)) if end else []
        textures=[]
        for channels,dtype in outputs:
            tex=ctx.texture(size,channels,dtype=dtype)
            tex.filter=(gl.NEAREST,gl.NEAREST)
            tex.repeat_x=tex.repeat_y=False
            textures.append(tex)
        fb=ctx.framebuffer(textures)
        fb.use()
        vao=ctx.vertex_array(pg,[])
        vao.render(vertices=3)
        if timings is not None and file != "tools/shore.glsl":
            # Keep inputs frozen and the same target bound for every draw.
            # Queue timestamps before reading results to avoid a CPU wait per draw.
            queries=[ctx.query(time=True) for _ in range(96)]
            for _ in range(23):
                vao.render(vertices=3)
            for query in queries:
                with query:
                    vao.render(vertices=3)
            elapsed = np.array([q.elapsed for q in queries])
            if np.any((elapsed <= 0) | (elapsed >= 0xffffffff)):
                raise RuntimeError("Invalid GPU timestamps")
            timings[Path(file).name] = np.median(elapsed)/1e6
        for tex in planets: tex.release()
        vao.release()
        fb.release()
        pg.release()
        return textures

    color,depth=(4,'f2'),(1,'f4')
    if end:
        base=ctx.texture(size,4,dtype="f2")
        material=ctx.texture(size,4,dtype="f2")
        z1=ctx.texture(size,1,np.ones((height,width),'f4').tobytes(),dtype='f4')
    else:
        base,z1,material=render("tools/shore.glsl",{},[color,depth,color])
    scene0,snapshot=render("shaders/program/resolve.frag.glsl",dict(colortex0=base,depthtex1=z1,colortex5=material),
                           [color,color],"#define HN_RESOLVE 1\n")
    if end:
        hdr,z0=scene0,z1
    else:
        hdr,z0=render("tools/sea.glsl",dict(colortex4=snapshot,depthtex1=z1),[color,depth])
    hdr.build_mipmaps()
    hdr.filter=(gl.LINEAR_MIPMAP_LINEAR,gl.LINEAR)
    lens,=render("shaders/program/lens.frag.glsl",dict(colortex0=hdr,depthtex0=z0,depthtex1=z1,colortex5=material),[color])
    final,=render("shaders/program/display.frag.glsl",dict(colortex0=lens,depthtex0=z0),[(4,'f4')])
    for layer in [scene0,hdr,lens]:
        if not np.isfinite(np.frombuffer(layer.read(),np.float16)).all():
            raise ValueError(scene+" non-finite linear values")
    pixels=np.frombuffer(final.read(),np.float32).reshape(height,width,4)[::-1,:,:3]
    if not np.isfinite(pixels).all() or pixels.std()<0.03 or pixels.min()<0 or pixels.max()>1:
        raise ValueError(scene+" invalid display output")
    print(scene, "display RGB percentiles",np.round(np.percentile(pixels,[1,50,99]),3))
    for texture in {base,z1,scene0,snapshot,hdr,z0,final,lens,material}: texture.release()
    return Image.fromarray(np.rint(pixels*255).astype("uint8"))

if __name__=="__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("--width",type=int,default=1280)
    parser.add_argument("--round",action="store_true")
    parser.add_argument("--scene",choices=["coast","orbit","sunset","storm","marsh"])
    parser.add_argument("--timings",action="store_true",help="Measure fixed passes without replacing the study images")
    args=parser.parse_args()
    ctx=gl.create_standalone_context(require=330)
    print(ctx.info["GL_RENDERER"])
    if args.timings:
        if args.round or args.scene=="orbit":
            parser.error("Pass timings use Overworld studies")
        # Reverse the order on the second pass to check sensitivity to warm-up.
        modes=[("High",{}),("No AA",{"HN_EDGE_AA":"0.0"}),("No bounce",{"HN_INDIRECT_SAMPLES":0})]
        size=(args.width,args.width*9//16)
        print("Fixed offscreen pass medians in ms",size,"24 warm-ups and 96 draws per pass")
        for name,options in modes+modes[::-1]:
            result={}
            draw(ctx,size,args.scene or "storm",options,result)
            print(name,{k:round(float(v),4) for k,v in result.items()})
        ctx.release()
        sys.exit(0)
    OUT.mkdir(exist_ok=True)
    for name in ([args.scene] if args.scene else ["coast","orbit","sunset","storm","marsh"]):
        img=draw(ctx,(args.width,args.width*9//16),name,{"HN_SKY_SHAPE":0} if args.round else {})
        img.save(OUT/(name+("-round" if args.round else "")+".png"))
    ctx.release()
