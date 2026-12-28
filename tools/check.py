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
        stages={p for p in self.files if p.endswith((".vsh",".fsh",".csh",".tcs",".tes",".gsh"))}
        self.assertEqual({p[:-4] for p in stages if p.endswith(".vsh")},
                         {p[:-4] for p in stages if p.endswith(".fsh")})
        # Voxy injects these two fragment callbacks into its own programs.
        for p in stages|{'shaders/world0/voxy_opaque.glsl','shaders/world0/voxy_translucent.glsl'}:
            visit(p,[])
        self.assertEqual(reached,stages|{p for p in self.files if p.endswith(".glsl")})
        for dimension in ("world0","world1","world-1"):
            for name in ("gbuffers_terrain","gbuffers_water","deferred","final"):
                if dimension=="world-1" and name=="deferred":
                    name="deferred9"
                self.assertIn(f"shaders/{dimension}/{name}.fsh", stages)

    def test_nether_volume(self):
        props=self.files["shaders/shaders.properties"].decode()
        for step in range(9):
            path="world-1/deferred"+(str(step) if step else "")
            stage=self.files[f"shaders/{path}.csh"].decode()
            self.assertIn(f"#define HN_GLOW_STEP {step}\n",stage)
            self.assertIn(f"program.{path}.enabled=false",props)
        self.assertNotIn("program.world-1/deferred9.enabled",props)
        self.assertIn(b"resolve.frag.glsl",self.files["shaders/world-1/deferred9.fsh"])

    def test_mesh_route(self):
        # Iris extracts feature flags from the raw properties but reads
        # program conditions from the preprocessed properties.
        props=self.files['shaders/shaders.properties'].decode()
        flags=re.findall(r'^iris.features.optional=(.*)$',props,re.M)
        self.assertEqual(len(flags),1)
        self.assertIn('TESSELLATION_SHADERS',flags[0].split())
        self.assertRegex(props, r'#if HN_DEPTH_MODE != 2[^\n]*\nprogram\.world0/gbuffers_terrain_solid\.enabled=false')
        for suffix in ('vsh','fsh','tcs','tes','gsh'):
            self.assertIn('shaders/world0/gbuffers_terrain_solid.'+suffix,self.files)
        for suffix in ('tes','tcs','gsh'):
            self.assertNotIn('shaders/world0/gbuffers_terrain.'+suffix,self.files)
        self.assertIn('receiverPos-=meshOffset;',self.files['shaders/program/scene.frag.glsl'].decode())

    def test_brick_and_flower_routes(self):
        props = properties(self.files, "shaders/block.properties")
        kinds = ("stone_bricks mossy_stone_bricks cracked_stone_bricks bricks deepslate_bricks "
                 "poppy dandelion cornflower oxeye_daisy red_tulip orange_tulip white_tulip "
                 "pink_tulip allium azure_bluet blue_orchid lily_of_the_valley torchflower wither_rose")
        for code, kind in enumerate(kinds.split(), start=165):
            owners = [key for key, blocks in props.items() if "minecraft:"+kind in blocks.split()]
            self.assertEqual(owners, [f"block.{code}"], kind)

    def test_crafted_and_foliage_ids(self):
        props=properties(self.files,"shaders/block.properties")
        for code, kind in [(187,"cobblestone"), (188,"mossy_cobblestone"), (189,"cobbled_deepslate"),
                           (192,"large_fern:half=lower"), (193,"large_fern:half=upper"),
                           (194,"tall_grass:half=lower"), (195,"tall_grass:half=upper"), (196,"fern")]:
            self.assertIn("minecraft:"+kind, props[f"block.{code}"].split())

    def test_foundry_texture(self):
        name="shaders/textures/foundry.bin"
        props=self.files["shaders/shaders.properties"].decode()
        declarations=re.findall(r"^\s*customTexture\.hnFoundry\s*=(.*)$",props,re.M)
        expected="textures/foundry.bin TEXTURE_2D RGBA8 1024 1024 RGBA UNSIGNED_BYTE"
        self.assertEqual([value.split() for value in declarations],[expected.split()])
        self.assertEqual(len(self.files[name]), 1024*1024*4)
        self.assertEqual(self.files[name], (ROOT/name).read_bytes())
        maps={"jet":"hnJet","cirrus":"hnCirrus","sea":"hnOceanWorld","weather":"hnWeatherDeck","regolith":"hnRegolith","relief":"hnCrater"}
        expected={name}
        for file, sampler in maps.items():
            path="textures/orbit/"+file+".png"
            expected.add("shaders/"+path)
            self.assertIn(f"customTexture.{sampler} = {path}",props)
            png=self.files["shaders/"+path]
            self.assertTrue(png.startswith(b"\x89PNG\r\n\x1a\n"))
            self.assertEqual(png,(ROOT/"shaders"/path).read_bytes())
        self.assertSetEqual({p for p in self.files if p.startswith("shaders/textures/")},expected)

    def test_foundry_channel_ranges(self):
        # A wrong tile order or a biased slope can be the right file size.
        # These are the pigment and mask centers used by hnFoundryDetail.
        data=self.files["shaders/textures/foundry.bin"]
        for tile,(pigment,mask) in enumerate(((.512,.352),(.466,.442),(.459,.518),(.459,.518))):
            start=(tile//2*1024+tile%2)*512*4
            raw=b"".join(data[ix:ix+2048] for ix in range(start,start+512*4096,4096))
            for channel,mean in enumerate((.5,.5,pigment,mask)):
                values=raw[channel::4]
                with self.subTest(tile=tile,channel=channel):
                    self.assertAlmostEqual(sum(values)/(255*len(values)),mean,delta=.006)
                    self.assertGreater(max(values)-min(values),30)
                    if channel<2:
                        self.assertLess(values.count(0)+values.count(255),.02*len(values))

    def test_foundry_invalid_input(self):
        with TemporaryDirectory() as temp:
            source=Path(temp).resolve()
            path=source/"textures/foundry.bin"
            path.parent.mkdir()
            with self.assertRaisesRegex(ValueError, r"Missing .*foundry\.bin"):
                build.read_foundry(source)
            for size in (4194303,4194305):
                with path.open("wb") as f:
                    f.truncate(size)
                with self.assertRaisesRegex(ValueError, f"expected 4194304 bytes .*got {size}"):
                    build.read_foundry(source)

    def test_presets(self):
        names=["POTATO","MEDIUM","HIGH","MAX"]
        self.assertEqual([k for k in self.props if k.startswith("profile.")],
                         ["profile."+name for name in names])
        quality=set("""shadowMapResolution shadowDistance HN_SHADOW_SAMPLES HN_AIR_SAMPLES
            HN_CLOUD_STEPS HN_INDIRECT_SAMPLES HN_REFLECT_STEPS HN_WAVE_LAYERS HN_EFFECT_RESOLUTION
            HN_CONTACT_SHADOWS HN_NETHER_LIGHT HN_LIGHT_GLASS HN_LAMPLIGHT HN_FLOOD_GI HN_TRACE_GI
            HN_MATERIAL_REFLECTIONS HN_LOCAL_REFLECTIONS HN_WAVE_MESH HN_CURRENT HN_SPINDRIFT
            HN_DISPERSION HN_DEPTH_MODE HN_GROUND_EDGES HN_NATURAL_RELIEF HN_SURFACE_DETAIL
            HN_VEGETATION HN_PATINA HN_MOTES HN_LAVA_DETAIL""".split())
        tiers=[]
        for label in names:
            k="profile."+label
            self.assertIn(k,self.lang)
            row=dict(a.split("=") for a in self.props[k].split())
            self.assertEqual(len(self.props[k].split()),len(row))
            self.assertEqual(set(row),quality)
            for key,value in row.items():
                self.assertIn(value,self.values[key])
                if label=="MAX": self.assertEqual(value,self.defaults[key])
            tiers.append(row)
        for a,b in zip(tiers,tiers[1:]):
            self.assertNotEqual(a,b)
            self.assertTrue(all(float(a[k])<=float(b[k]) for k in quality))
        potato,medium,high,maximum=tiers
        for key in ("HN_DEPTH_MODE","HN_SURFACE_DETAIL","HN_WAVE_MESH","HN_REFLECT_STEPS",
                    "HN_AIR_SAMPLES","HN_INDIRECT_SAMPLES","HN_CONTACT_SHADOWS","HN_GROUND_EDGES",
                    "HN_NETHER_LIGHT","HN_CURRENT","HN_FLOOD_GI","HN_LAMPLIGHT","HN_TRACE_GI",
                    "HN_LOCAL_REFLECTIONS","HN_MATERIAL_REFLECTIONS"):
            self.assertEqual(potato[key],"0",key)
        self.assertEqual(medium["HN_DEPTH_MODE"],"1")
        self.assertEqual(high["HN_DEPTH_MODE"],"2")
        caps={"shadowMapResolution":8192,"shadowDistance":160,"HN_SHADOW_SAMPLES":16,
              "HN_AIR_SAMPLES":16,"HN_CLOUD_STEPS":12,"HN_INDIRECT_SAMPLES":22,
              "HN_REFLECT_STEPS":24,"HN_WAVE_LAYERS":6}
        for key,previous in caps.items():
            budget=[float(row[key]) for row in tiers]
            self.assertEqual(budget,sorted(set(budget)),key)
            self.assertGreater(float(maximum[key]),previous,key)
        self.assertEqual(maximum["HN_CONTACT_SHADOWS"],"1")
        self.assertEqual(maximum["HN_EFFECT_RESOLUTION"],"100")

    def test_sliders(self):
        sliders=self.props["sliders"].split()
        self.assertEqual(len(sliders),len(set(sliders)))
        self.assertLessEqual({"shadowMapResolution","shadowDistance","HN_SHADOW_SAMPLES",
                              "HN_SHAFT_STRENGTH","HN_AIR_SAMPLES","HN_EXPOSURE"},set(sliders))
        for key in sliders:
            values=list(map(float,self.values[key]))
            self.assertGreater(len(values),2,key)
            self.assertEqual(values,sorted(set(values)),key)
            self.assertIn("option."+key+".comment",self.lang,key)
        for key in ("HN_LIGHT_CONTRAST","HN_WATER_CLARITY","HN_FOCUS_DISTANCE",
                    "HN_PLANET_SIZE","HN_ORB_SIZE","HN_SHADOW_SAMPLES","HN_WAVE_LAYERS"):
            self.assertGreater(min(map(float,self.values[key])),0,key)
        for key in ("HN_WAVE_MESH","HN_SHUTTER","HN_EFFECT_RESOLUTION"):
            for value in self.values[key]:
                self.assertIn("value."+key+"."+value,self.lang)
        self.assertEqual(self.values["HN_SHADOW_SAMPLES"],"1 3 5 9 16 25 36".split())
        self.assertEqual(self.defaults["HN_SHAFT_STRENGTH"],"1.0")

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
        self.assertEqual(self.defaults["HN_STYLE"],"0")
        self.assertEqual(self.defaults["HN_LABPBR"],"1")
        self.assertIn("HN_STYLE",self.props["sliders"].split())
        self.assertEqual(self.lang["value.HN_STYLE.0"],"Vanilla Ultra")
        for key in self.values["HN_STYLE"]:
            self.assertIn("value.HN_STYLE."+key,self.lang)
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
                atlas="shaders/textures/foundry.bin"
                self.assertEqual((build.OUT/"preview"/atlas).read_bytes(),self.files[atlas])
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
                backups=list((build.OUT/"previous").glob("*.zip"))
                self.assertEqual([p.read_bytes() for p in backups],[b"older native"])
                build.install(backups[0],dest)
                self.assertEqual(prior.read_bytes(),b"older native")
                restored,=(p for p in (build.OUT/"previous").glob("*.zip") if p!=backups[0])
                self.assertEqual(restored.read_bytes(),first)
                with self.assertRaises(ValueError):
                    build.install(pack,Path(temp))
            finally:
                build.OUT=old

if __name__=="__main__":
    unittest.main(verbosity=2,buffer=True)
