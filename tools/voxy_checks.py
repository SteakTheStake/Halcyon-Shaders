"""Exercise Halcyon's Voxy callback with synthetic LOD fragments and an optional local ABI check."""
import json
import os
from pathlib import Path
import re
import sys
import unittest
import zipfile
import numpy as np

ROOT=Path(__file__).resolve().parents[1]
sys.path[:0]=[str(ROOT),str(ROOT/"out"/"qa-deps")]
from tools.study import TRIANGLE, expand, gl

ENTRY=ROOT/"shaders"/"world0"
CONTRACT=json.loads((ENTRY/"voxy.json").read_text(encoding="utf-8"))
INTERFACE=[
    ("vec4","sampledColour"), ("vec2","tile"), ("vec2","uv"), ("uint","face"),
    ("uint","modelId"), ("vec2","lightMap"), ("vec4","tinting"), ("uint","customId")
]
TYPES={"vxViewProjInv":"mat4","viewWidth":"float","viewHeight":"float",
       "gbufferModelViewInverse":"mat4","cameraPosition":"vec3","sunPosition":"vec3",
       "rainStrength":"float","nightVision":"float"}


class VoxyChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.ctx=gl.create_standalone_context(require=430)
        cls.addClassCleanup(cls.ctx.release)

    def test_optional_installed_mod(self):
        # Inspect only public metadata, exported field names and the callback declaration.
        # No mod code is executed or stored in the shaderpack.
        path=os.getenv("VOXY_JAR")
        if not path:
            self.skipTest("Set VOXY_JAR to check the targeted Voxy release")
        with zipfile.ZipFile(path) as mod:
            meta=json.loads(mod.read("fabric.mod.json"))
            self.assertEqual(meta["id"],"voxy")
            self.assertEqual(meta["version"],"0.2.20-beta")
            self.assertEqual(meta["custom"]["commit"],"5bf33350a1cc7bb7e2b5d947b236c56d878b8a7d")
            base="me/cortex/voxy/client/iris/"
            keys=mod.read(base+"IrisShaderPatch$PatchGson.class")
            for key in CONTRACT:
                self.assertIn(key.encode(),keys)
            self.assertIn(b"vxViewProjInv",mod.read(base+"VoxyUniforms.class"))
            names=mod.read(base+"IrisShaderPatch.class")
            for key in (b"voxy.json",b"voxy_opaque.glsl",b"voxy_translucent.glsl"):
                self.assertIn(key,names)
            abi=mod.read("assets/voxy/shaders/lod/gl46/quads.frag").decode()
            struct=re.search(r"struct\s+VoxyFragmentParameters\s*\{([^}]+)\}",abi)
            self.assertIsNotNone(struct)
            self.assertEqual(re.findall(r"(\w+)\s+(\w+)\s*;",struct[1]),INTERFACE)
            self.assertRegex(abi,r"void\s+voxy_emitFragment\(VoxyFragmentParameters\s+\w+\)\s*;")

    def test_contract(self):
        self.assertEqual(CONTRACT["version"],1)
        self.assertEqual(CONTRACT["opaqueDrawBuffers"],[0,5])
        self.assertEqual(CONTRACT["translucentDrawBuffers"],[0,5])
        self.assertEqual(CONTRACT["blending"]["-1"],"off")
        self.assertIn("SRC_ALPHA",CONTRACT["blending"]["0"])
        self.assertTrue(CONTRACT["excludeLodsFromVanillaDepth"])
        self.assertCountEqual(CONTRACT["uniforms"],TYPES.keys())

    def render(self,pass_name,kind=0,rain=0,distance=128,tint=(1,1,1,1),stress=False):
        body=expand(ENTRY/f"voxy_{pass_name}.glsl")
        if stress:
            for key,val in dict(HN_WAVE_MESH=100,HN_FLOOD_GI=1,HN_LAMPLIGHT=1,
                                HN_TRACE_GI=4,HN_LABPBR=1,HN_MATERIAL_REFLECTIONS=1).items():
                body=re.sub(r"^#define "+key+r" \S+",f"#define {key} {val}",body,flags=re.M)
        abi="#version 430 core\n#define VOXY 3\nstruct VoxyFragmentParameters {\n"
        abi+="".join(f"    {ty} {name};\n" for ty,name in INTERFACE)+"};\n"
        abi+="".join(f"uniform {TYPES[name]} {name};\n" for name in CONTRACT["uniforms"])
        frag=abi+body+"""
uniform uint testBlock;
uniform vec4 testTint;
void main(){
    voxy_emitFragment(VoxyFragmentParameters(vec4(0.65,0.65,0.65,0.55),
        vec2(0),vec2(0),uint(gl_FragCoord.x),0u,vec2(0.03125,0.96875),testTint,testBlock));
}
"""
        p=self.ctx.program(vertex_shader=TRIANGLE,fragment_shader=frag)
        vao=self.ctx.vertex_array(p,[])
        a=self.ctx.texture((6,2),4,dtype="f4")
        marker=self.ctx.texture((6,2),4,dtype="f1")
        target=self.ctx.framebuffer((a,marker))
        for obj in (p,vao,a,marker,target):
            self.addCleanup(obj.release)
        inv=np.eye(4,dtype="f4")
        inv[2,3]=-distance
        for name,value in dict(testBlock=kind,testTint=tint,viewWidth=6,viewHeight=2,
                               cameraPosition=(0,65,0),sunPosition=(0,1,0),rainStrength=rain).items():
            if name in p:
                p[name].value=value
        p["vxViewProjInv"].write(inv.T.copy().tobytes())
        p["gbufferModelViewInverse"].write(np.eye(4,dtype="f4").tobytes())
        target.use()
        vao.render(vertices=3)
        rgb=np.frombuffer(a.read(),"f4").reshape(2,6,4)
        tag=np.frombuffer(marker.read(),"u1").reshape(2,6,4)/255
        self.assertTrue(np.isfinite(rgb).all())
        self.assertTrue(np.all(tag[:,:,:3]==0))
        self.assertTrue(np.all(np.abs(tag[:,:,3]-0.065)<0.003))
        return rgb[0]

    def test_light_and_haze(self):
        dry=self.render("opaque",stress=True)
        self.assertGreater(dry[1,0],dry[0,0])
        self.assertTrue(np.all(dry[:,3]==1))
        tint=self.render("opaque",tint=(0.25,1,0.25,1))
        self.assertLess(tint[1,0],dry[1,0])
        far=self.render("opaque",distance=2000,rain=1)
        self.assertLess(np.ptp(far[:,0]),0.01)

    def test_translucent(self):
        glass=self.render("translucent",kind=0)
        water=self.render("translucent",kind=101,stress=True)
        self.assertTrue(np.all(water[:,3]>glass[:,3]))
        self.assertGreater(water[1,3],water[2,3])
        self.assertGreater(water[1,2],water[1,0])

    def test_distant_tag_survives_opaque_resolve(self):
        # Feed adjacent pixels with identical vanilla sky depth. Only the
        # masked one should keep a rendered distant surface.
        src=expand(ROOT/"shaders/program/resolve.frag.glsl")
        src=src.replace("gl_FragData[0]","outScene").replace("gl_FragData[1]","outSnapshot")
        frag="""#version 330 core
#define VOXY 3
#define HN_OVERWORLD 1
#define HN_RESOLVE 1
layout(location=0) out vec4 outScene;
layout(location=1) out vec4 outSnapshot;
"""+src
        p=self.ctx.program(vertex_shader=TRIANGLE,fragment_shader=frag)
        vao=self.ctx.vertex_array(p,[])
        a,b=[self.ctx.texture((2,2),4,dtype="f4") for _ in range(2)]
        target=self.ctx.framebuffer((a,b))
        for obj in (p,vao,a,b,target):
            self.addCleanup(obj.release)
        color=[1.37,0.042,0.92,1.0]
        for unit,(name,raw) in enumerate((
            ("colortex0",[color,color]),
            ("depthtex1",[[1.0],[1.0]]),
            ("colortex5",[[0,0,0,17/255],[0,0,0,0]]),
        )):
            tex=self.ctx.texture((2,2),len(raw[0]),np.array(raw*2,dtype="f4").tobytes(),dtype="f4")
            self.addCleanup(tex.release)
            tex.use(unit)
            p[name].value=unit
        for name in ("gbufferProjectionInverse","gbufferModelViewInverse"):
            p[name].write(np.eye(4,dtype="f4").tobytes())
        for key,val in dict(viewWidth=2,viewHeight=2,sunPosition=(0,1,0),far=128).items():
            if key in p:
                p[key].value=val
        target.use()
        vao.render(vertices=3)
        for tex in (a,b):
            out=np.frombuffer(tex.read(),"f4").reshape(2,2,4)
            np.testing.assert_allclose(out[:,0],[color,color],atol=1e-5)
            self.assertTrue(np.all(np.isfinite(out)))
            self.assertGreater(np.abs(out[:,1]-color).mean(),0.01)


if __name__=="__main__":
    unittest.main(verbosity=2)
