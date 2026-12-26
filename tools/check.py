"""Offline tests for build isolation, settings, pass routing and backups."""
from pathlib import Path
from tempfile import TemporaryDirectory
from zipfile import ZipFile
import re
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
import build

def properties(files, path):
    return dict(line.split("=",1) for line in files[path].decode().splitlines()
                if line.strip() and not line.lstrip().startswith("#"))

class PackTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.files = build.content()
        cls.props = properties(cls.files, "shaders/shaders.properties")
        cls.lang = properties(cls.files, "shaders/lang/en_US.lang")
        cls.defaults = {}
        cls.values = {}
        for line in cls.files["shaders/lib/settings.glsl"].decode().splitlines():
            if "// [" not in line:
                continue
            lhs, choices = line.split("// [")
            key, value = lhs.replace("=", " ").replace(";", " ").split()[-2:]
            cls.defaults[key] = value
            cls.values[key] = choices.rstrip("]").split()

    def test_include_closure(self):
        reached=set()
        def visit(name, stack):
            self.assertNotIn(name,stack)
            self.assertIn(name,self.files)
            if name in reached:
                return
            reached.add(name)
            for child in re.findall(r'^\s*#include\s+"([^"]+)"', self.files[name].decode(), re.M):
                self.assertTrue(child.startswith("/") and ".." not in child)
                visit("shaders"+child, stack+[name])
        stages={p for p in self.files if p.endswith((".vsh",".fsh",".csh"))}
        self.assertEqual({p[:-4] for p in stages if p.endswith(".vsh")},
                         {p[:-4] for p in stages if p.endswith(".fsh")})
        # Voxy injects these two fragment callbacks into its own programs.
        for p in stages|{'shaders/world0/voxy_opaque.glsl','shaders/world0/voxy_translucent.glsl'}:
            visit(p,[])
        self.assertEqual(reached,stages|{p for p in self.files if p.endswith(".glsl")})
        for dimension in ("world0","world1","world-1"):
            for name in ("gbuffers_terrain","gbuffers_water","deferred","final"):
                self.assertIn(f"shaders/{dimension}/{name}.fsh", stages)

    def test_presets(self):
        quality={"HN_CLOUD_STEPS","HN_WAVE_LAYERS","HN_SHADOW_SAMPLES",
                 "HN_REFLECT_STEPS","HN_INDIRECT_SAMPLES","HN_AIR_SAMPLES","shadowDistance","shadowMapResolution"}
        tiers=[]
        for label in ["ULTRA","HIGH","MEDIUM","LOW","POTATO"]:
            k="profile."+label
            self.assertIn(k,self.lang)
            row=dict(a.split("=") for a in self.props[k].split())
            self.assertEqual(set(row),quality)
            for key,value in row.items():
                self.assertIn(value,self.values[key])
                if label=="HIGH": self.assertEqual(value,self.defaults[key])
            tiers.append(row)
        for a,b in zip(tiers,tiers[1:]):
            self.assertNotEqual(a,b)
            self.assertTrue(all(float(a[k])>=float(b[k]) for k in quality))

    def test_menu(self):
        def options(section,stack):
            self.assertNotIn(section,stack)
            for item in self.props[section].split():
                if item.startswith("["):
                    key="screen."+item[1:-1]
                    self.assertIn(key,self.lang)
                    yield from options(key,stack+[section])
                elif not item.startswith("<"):
                    yield item
        self.assertCountEqual(list(options("screen",[])),self.defaults.keys())
        for k,v in self.defaults.items():
            self.assertIn("option."+k,self.lang)
            self.assertIn(v,self.values[k])
        self.assertEqual(self.defaults["HN_GRID"],"16")
        self.assertEqual(self.defaults["HN_SKY_SHAPE"],"1")
        self.assertEqual(self.values["HN_GRID"],"0 8 16 32 64 128 256".split())

    def test_snapshot(self):
        resolve=self.files["shaders/program/resolve.frag.glsl"].decode()
        self.assertIn("RENDERTARGETS: 0,4",resolve)
        self.assertIn("colortex4Format = RGBA16F",resolve)
        self.assertIn("gl_FragData[1]",resolve)
        scene=self.files["shaders/program/scene.frag.glsl"].decode()
        self.assertIn("uniform sampler2D colortex4;",scene)
        # Only the scene draw closure has a feedback hazard. The separate
        # deferred path pass is expected to sample its frozen lighting input.
        visited=set()
        def check_feedback(name):
            if name in visited: return
            visited.add(name)
            src=self.files[name].decode()
            self.assertNotRegex(src,r"\bcolortex[0-3]\b",name)
            for child in re.findall(r'^\s*#include "/([^"]+)"',src,re.M):
                check_feedback("shaders/"+child)
        check_feedback("shaders/program/scene.frag.glsl")
        self.assertIn("depthtex0",self.files["shaders/program/display.frag.glsl"].decode())

    def test_lighting_routes(self):
        # Catch mismatches that a raw GLSL link cannot see, including
        # Iris parsing a clear color as four literal components.
        src=lambda file: self.files["shaders/"+file].decode()
        self.assertIn("RENDERTARGETS: 0,5",src("program/scene.frag.glsl"))
        self.assertIn("colortex5ClearColor=vec4(0.0,0.0,0.0,0.0)",src("lib/indirect.glsl"))
        self.assertIn("hnIndirect(colortex0",src("program/resolve.frag.glsl"))
        self.assertIn("colortex0MipmapEnabled = true",src("program/lens.frag.glsl"))
        self.assertIn("sampler2DShadow shadowtex0",src("lib/shadow.glsl"))
        self.assertIn("shadowHardwareFiltering = true",src("lib/shadow.glsl"))
        for dim in ("world0","world1","world-1"):
            self.assertIn("HN_SPRITE",src(dim+"/gbuffers_particles.fsh"))
            self.assertNotIn("HN_SPRITE",src(dim+"/gbuffers_textured_lit.fsh"))
            self.assertIn("lens.frag.glsl",src(dim+"/composite.fsh"))
            self.assertIn("HN_WEATHER",src(dim+"/gbuffers_weather.fsh"))
            self.assertNotIn("HN_WEATHER",src(dim+"/gbuffers_textured_lit.fsh"))

    def test_reservoir_filter_routes(self):
        # The separate GL fixture runs the same order manually. Verify
        # the actual Iris programs, scales and opt-out as well.
        props = self.files["shaders/shaders.properties"].decode()
        enabled = props.split("#if HN_TRACE_GI == 4\n", 1)[1].split("#endif", 1)[0]
        disabled = props.split("#if HN_TRACE_GI != 4\n", 1)[1].split("#endif", 1)[0]
        self.assertIn("size.buffer.colortex1=0.5 0.5", enabled)
        for i, spacing in enumerate((1, 2, 4), start=3):
            path = f"world0/deferred{i}"
            wrapper = self.files[f"shaders/{path}.fsh"].decode()
            self.assertIn(f"#define HN_DENOISE_{spacing} 1", wrapper)
            self.assertIn('/program/denoise.frag.glsl', wrapper)
            self.assertIn(f"program.{path}.enabled=false", disabled)
        self.assertIn(b'/program/resolve.frag.glsl', self.files["shaders/world0/deferred6.fsh"])
        self.assertNotIn("program.world0/deferred6.enabled", props)

    def test_archive_and_rollback(self):
        # A disposable install cannot touch an actual PrismLauncher instance.
        with TemporaryDirectory() as temp:
            old=build.OUT
            try:
                build.OUT=Path(temp)/"out"
                first=build.write_pack().read_bytes()
                pack=build.write_pack()
                self.assertEqual(first,pack.read_bytes())
                with ZipFile(pack) as archive:
                    self.assertIsNone(archive.testzip())
                    self.assertEqual({k:archive.read(k) for k in archive.namelist()},self.files)
                dest=Path(temp)/"shaderpacks"
                dest.mkdir()
                prior=dest/build.PACK
                prior.write_bytes(b"older native")
                unrelated=dest/"unrelated.zip"
                unrelated.write_bytes(b"preserve")
                build.install(pack,dest)
                build.install(pack,dest)
                self.assertEqual(prior.read_bytes(),first)
                self.assertEqual(unrelated.read_bytes(),b"preserve")
                self.assertEqual([p.read_bytes() for p in (build.OUT/"previous").glob("*")],[b"older native"])
                with self.assertRaises(ValueError):
                    build.install(pack,Path(temp))
            finally:
                build.OUT=old

if __name__=="__main__":
    unittest.main(verbosity=2,buffer=True)
