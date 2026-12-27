"""Compare --climate-study runs. Optionally validate a separate weights capture."""
from pathlib import Path
import argparse
import json
import re
import zipfile
from review import OUT, capture, load_run, preview_name, study_options

SCENES = [
    ("cold_ocean", "Cold inlet", "Follow the near tree, middle wall and far ridgeline. Look for a cool bank of mist over the water."),
    ("warm_ocean", "Clear lagoon", "Compare the same gap between the rocks under brighter, clearer air. The reef tint comes from the water surface."),
    ("desert", "Desert dust", "The same stone is a neutral reference. Look for suspended warm dust between ridges and clear air above."),
    ("swamp", "Low mist", "Look just above the waterline. The far wall should lose contrast near its base before the top disappears."),
    ("jagged_peaks", "Mountain air", "This shot measures the lower bank at sea level. The upper layer needs a climb through a real mountain."),
    ("coldRain", "Rain at dusk", "Compare the distant silhouettes with the near tree and warm lantern. Rain and wave phases vary."),
    ("cold_oceanShelf", "Cold shelf", "Check the deeper channel against the brighter sand. Surface tint varies independently of the atmospheric transition."),
    ("warm_oceanShelf", "Reef shelf", "Follow the shallow sand into deeper water and inspect the bed through the ripples."),
    ("coldTransition", "Crossing", "Four ticks after the local biome changed to cold ocean. Air retains part of the earlier warm profile.")
]

HEIGHTS = (68,95,110,128,180)
PROFILES = (("old_growth_pine_taiga","Pine"), ("jagged_peaks","Peaks"), ("plains","Plains"))
CLIMB = [(f"{key}{y}",f"{name} · Y {y}") for key,name in PROFILES for y in HEIGHTS]

def inspect(number, diagnostic=0, climb=False):
    root, report, timings = load_run(number, True, CLIMB if climb else SCENES)
    if not report.get("climate_climb" if climb else "climate_study") or report.get("debug_light", 0) != diagnostic:
        raise ValueError(f"Expected a climate study with diagnostic {diagnostic} in {root}")
    label = preview_name(root, report)
    with zipfile.ZipFile(root/"shaderpacks/Halcyon-Native.zip") as pack:
        defines = pack.read("shaders/lib/settings.glsl").decode()
    opts = dict(re.findall(r"^#define (HN_\w+) (\S+)", defines, re.M))
    opts.update(study_options(root))
    expected = dict(report["overrides"], HN_DIAGNOSTIC=diagnostic, HN_METER=2, HN_FILM=0, HN_SHUTTER=0)
    if any(opts.get(k) != str(v) for k,v in expected.items()):
        raise ValueError(f"Unexpected effective settings in {root}")
    return root, report, None if climb else timings["climate"], label, opts

def check_chart(number):
    from PIL import Image
    root, _, _, _, _ = inspect(number, 19)
    expected = dict(warm_ocean=1, coldTransition=0, cold_ocean=0, desert=2, swamp=3, jagged_peaks=5, coldRain=0)
    for name, index in expected.items():
        with Image.open(root/"frames"/(name+".png")) as frame:
            w,h=frame.size
            raw,blend=[[frame.getpixel((int((i+0.5)*w/6),y))[0] for i in range(6)]
                       for y in (h//4,3*h//4)]
        if raw[index]!=255 or sum(raw)!=255 or abs(sum(blend)-255)>5:
            raise ValueError((name,raw,blend))
        if name == "coldTransition":
            if min(blend[:2])<1:
                raise ValueError(f"Missing transition sample, check elapsed wall time {blend}")
        elif blend[index] < 242:
            raise ValueError(f"{name} failed to settle {blend}")
        print(name,raw,blend)

def repeat_timing(number, original, settings, chunks):
    root, report, (count, median), _, opts = inspect(number)
    if (opts != settings or count != chunks or report["pack_sha256"] != original["pack_sha256"]
            or report["driver_sha256"] != original["driver_sha256"]):
        raise ValueError(f"Repeat does not match the captured trial in {root}")
    return median

def build(before,after,repeat=None,page_name="Climate",air_control=False):
    a, left, (ca,ma), base, x=inspect(before)
    b, right, (cb,mb), current, y=inspect(after)
    if left["driver_sha256"]!=right["driver_sha256"] or ca!=cb:
        raise ValueError("Camera driver or chunk count differs")
    same_pack = left["pack_sha256"] == right["pack_sha256"]
    if air_control:
        if (not same_pack or x.get("HN_BIOME_AIR") != "0" or y.get("HN_BIOME_AIR") != "1"
                or dict(x,HN_BIOME_AIR="1") != y):
            raise ValueError("Use the same archive and change only Biome Atmosphere from off to on")
        base,current="Air off","Air on"
    elif same_pack or any(x[k]!=y[k] for k in x.keys() & y.keys()):
        raise ValueError("Expected different builds and identical shared settings")
    if base==current:
        base,current=f"Run {before}",f"Run {after}"
    pairs=[]
    for name,label,note in SCENES:
        pair=dict(name=label,note=note,off=capture(a,name),on=capture(b,name))
        if name=="coldRain":
            pair["times"]=[ca,mb,ma]
        pairs.append(pair)
    extra=""
    if repeat:
        if len({before,after,*repeat}) != 4:
            raise ValueError("Use four independent trials")
        ra=repeat_timing(repeat[0],left,x,ca)
        rb=repeat_timing(repeat[1],right,y,cb)
        extra=(f"Repeat · {base} {ra:.3f} ms &nbsp; / &nbsp; {current} {rb:.3f} ms<br>"
               f"Mean of the two medians · {(ma+ra)/2:.3f} ms &nbsp; / &nbsp; {(mb+rb)/2:.3f} ms "
               f"({100*((mb+rb)/(ma+ra)-1):+.1f}%)<br>")
    footer=(f"<strong>Rain at dusk · {ca} chunks · 1440p</strong><br>"
            f"{base} · {ma:.3f} ms median &nbsp; / &nbsp; {current} · {mb:.3f} ms median<br>{extra}"
            "Each timing covers 96 stationary GPU draws. This is a constructed shoreline in a disposable test world. "
            "Fixed exposure and camera, film off. Wind, water, rain and cloud phases vary between runs.")
    write_page(page_name,"Biome atmosphere",base,current,pairs,footer)

def climb_review(chart, beauty):
    from PIL import Image, ImageStat
    a, left, _, _, x=inspect(chart,20,True)
    b, right, _, _, y=inspect(beauty,0,True)
    x.pop("HN_DIAGNOSTIC")
    y.pop("HN_DIAGNOSTIC")
    if (left["driver_sha256"]!=right["driver_sha256"] or left["pack_sha256"]!=right["pack_sha256"] or x!=y):
        raise ValueError("Expected identical climb runs apart from Air Extinction")
    pairs=[]
    for name,label in CLIMB:
        with Image.open(a/"frames"/(name+".png")) as img:
            means=ImageStat.Stat(img.crop((784,442,816,458))).mean[:3]
        if not 0 < min(means) <= max(means) < 255:
            raise ValueError(f"Check centre wall in {name}")
        rgb=" / ".join(f"{v*100/255:.1f}%" for v in means)
        note=(f"The centre wall loses {rgb} of its red, green and blue light along the path. "
              "Compare the same height in the other two biomes.")
        print(name,rgb)
        pairs.append(dict(name=label,note=note,off=capture(a,name),on=capture(b,name)))
    footer=("<strong>Five elevations · fixed noon light · 80 blocks to the wall</strong><br>"
            "The left image measures light lost in air. White means full loss and black also marks empty sky. "
            "The right image shows the scene with the same shader settings. "
            "Samples average 32 × 16 pixels around the centre. These are stationary views in a constructed world.")
    write_page("Altitude","Air by altitude","Light loss","Scene",pairs,footer)

def write_page(file,title,base,current,pairs,footer):
    page=Path(__file__).with_name("review.html").read_text(encoding="utf8")
    page=re.sub(r"<footer>.*?</footer>",f"<footer>{footer}</footer>",page,flags=re.S)
    for field,value in dict(TITLE=title,MODE="Fixed exposure",BASE=base,
                            CURRENT=current,KEY="hidden",ROUTE="null",DATA=json.dumps(pairs)).items():
        page=page.replace("@@"+field+"@@",value)
    if "@@" in page:
        raise ValueError("Unfilled template field")
    target=OUT/(file+".html")
    target.write_text(page,encoding="utf8")
    print(base,current,len(pairs),"pairs",target)

if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before",type=int)
    parser.add_argument("after",type=int)
    parser.add_argument("--chart",type=int)
    parser.add_argument("--name",help="Shoreline viewer filename in out, without extension")
    parser.add_argument("--air-control",action="store_true",help="Compare the same archive with Biome Atmosphere off and on")
    parser.add_argument("--climb",action="store_true",help="Compare Air Extinction (20) and normal climb frames")
    parser.add_argument("--repeat",nargs=2,type=int,metavar=("BEFORE","AFTER"),
                        help="Match a second pair of runs to the same archives, driver and settings")
    args=parser.parse_args()
    if args.climb:
        if args.chart is not None or args.repeat or args.name is not None or args.air_control:
            parser.error("--chart, --repeat, --name and --air-control are shoreline options")
        climb_review(args.before,args.after)
    else:
        if args.name is not None and not re.fullmatch(r"[A-Za-z0-9_-]+",args.name):
            parser.error("--name accepts letters, digits, underscores and hyphens")
        if args.chart is not None:
            check_chart(args.chart)
        page_name=args.name or ("AirControl" if args.air_control else "Climate")
        build(args.before,args.after,args.repeat,page_name,args.air_control)
