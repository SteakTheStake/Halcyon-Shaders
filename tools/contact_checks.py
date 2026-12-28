"""Synthetic GPU integration tests for the contact, upsampling and lighting passes."""
from pathlib import Path
import re
import sys
import unittest

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools.study import TRIANGLE, expand, gl


class ContactChecks(unittest.TestCase):
    def test_contact_separation(self):
        ctx = gl.create_standalone_context(require=330)
        self.addCleanup(ctx.release)
        n = 128
        inv = np.array([[0.5,0,0,0], [0,0.5,0,0], [0,0,0,-1],
                        [0,0,(0.01-10)/2,(0.01+10)/2]], "f4")
        buffers = {}
        for name, values in {"depthtex1": [0], "colortex5": [0.6,0.6,0.6,5/6],
                             "colortex6": [0.5]*3, "colortex0": [0.8]*3}.items():
            data = np.broadcast_to(np.array(values,"f4"), (n,n,len(values)))
            buffers[name] = ctx.texture((n,n), len(values), data.tobytes(), dtype="f4")
            self.addCleanup(buffers[name].release)

        def make(stage, mode):
            body = expand(ROOT / f"shaders/program/{stage}.frag.glsl")
            for key, value in (("HN_CONTACT_SHADOWS",1),("HN_DIAGNOSTIC",mode),("HN_INDIRECT_SAMPLES",0),
                               ("HN_MATERIAL_REFLECTIONS",0),("HN_LOCAL_REFLECTIONS",0),
                               ("HN_FLOOD_GI",0),("HN_LAMPLIGHT",0)):
                body = re.sub(rf"^#define {key} \S+",f"#define {key} {value}",body,flags=re.M)
            body = body.replace("gl_FragData[0]","a").replace("gl_FragData[1]","b")
            header = """#version 330 core
#define HN_OVERWORLD 1
#define HN_RESOLVE 1
layout(location=0) out vec4 a;
layout(location=1) out vec4 b;
"""
            pg = ctx.program(vertex_shader=TRIANGLE, fragment_shader=header+body)
            self.addCleanup(pg.release)
            for key in ("gbufferModelView","gbufferModelViewInverse","gbufferProjectionInverse"):
                if key in pg:
                    matrix = inv if key=="gbufferProjectionInverse" else np.eye(4,dtype="f4")
                    pg[key].write(matrix.T.tobytes())
            if "sunPosition" in pg: pg["sunPosition"].value=(1.0,0.03,0.22)
            vao = ctx.vertex_array(pg, [])
            self.addCleanup(vao.release)

            def render(fb):
                for unit,(name,tex) in enumerate(buffers.items()):
                    if name in pg:
                        pg[name].value=unit
                        tex.use(unit)
                fb.use()
                vao.render(vertices=3)
                return np.frombuffer(fb.read(components=1,dtype="f4"),np.float32).reshape(fb.height,fb.width)
            return render

        contact = make("contact",0)
        debug = make("resolve",11)
        beauty = make("resolve",0)
        full = ctx.simple_framebuffer((n,n), dtype="f4")
        self.addCleanup(full.release)
        for scale in (50,75,100):
            side = n*scale//100
            target = ctx.texture((side,side),2,dtype="f2")
            fb = ctx.framebuffer([target])
            self.addCleanup(target.release)
            self.addCleanup(fb.release)
            buffers["colortex7"] = target
            for height in (0,0.18,1.5):
                with self.subTest(scale=scale,height=height):
                    d = np.full((n,n),4.0,"f4")
                    d[:,n//2:] -= height
                    buffers["depthtex1"].write(((10-1/d)/9.99).tobytes())
                    contact(fb)
                    mask = debug(full)
                    color = beauty(full)
                    self.assertTrue(np.isfinite(mask).all())
                    self.assertLessEqual(mask.max(),1)
                    self.assertEqual(mask[:,n//2:].max(),0)
                    if height==0.18:
                        self.assertGreater(mask[:,:n//2].max(),0.5)
                    else:
                        self.assertEqual(mask.max(),0)
                    # Only the 0.5 direct beam loses energy. Fill stays at 0.3.
                    np.testing.assert_allclose(color,0.8-0.72*0.5*mask,atol=0.0001)


if __name__=="__main__":
    unittest.main(verbosity=2)
