"""Local Windows Fabric client test. All writable game state is in a new directory."""
import argparse
import statistics
import hashlib
import re
import json
import os
from pathlib import Path
import shutil
import subprocess
import zipfile

ROOT = Path(__file__).resolve().parents[1]
PRISM = Path(os.environ['APPDATA'])/'PrismLauncher'
LAB = PRISM/'instances/MintRay-Lab/minecraft'
JAVA = PRISM/'java/eclipse_temurin_jre21.0.10+7/bin/java.exe'

LAND_FRAMES=('quarry','ledge','wildflowers','woodland','glade','shower','verge','roots','raking','samples','collar','petals','tulips','clusters','masonry','courses','underside','glasshouse','sunpatch',
             'vault','embers','caldera','crust','archipelago','eclipse')
LAND_TIMINGS=('wildflowers','vault','caldera')
QUALITY_PROFILES=('POTATO','MEDIUM','HIGH','MAX')
QUALITY_FRAMES=('ocean','quarry','ledge','wildflowers','woodland')
QUALITY_TIMINGS=('ocean','wildflowers')
NETHER_FRAMES=('caldera','crust',*(f'crust{i}' for i in range(1,8)),'lake','falls','litVault','darkVault')
LAND_EVENTS=('sunlit','ingress','totality','egress','dunes','dawnFrost','emptyHand','firelight','soulLight','bothHands')

def land_options(archive, changes):
    with zipfile.ZipFile(archive) as pack:
        source=pack.read('shaders/lib/settings.glsl').decode()
    choices=dict(re.findall(r'^#define\s+(HN_\w+)\s+\S+\s*//\s*\[([^\]]+)\]',source,re.M))
    options=dict(HN_METER=2,HN_FILM=1,HN_STOCK=1)
    for change in changes:
        key,_,value=change.partition('=')
        if key in options or key in ('HN_GRID','HN_EXPOSURE','HN_SHUTTER','HN_DIAGNOSTIC'):
            raise ValueError(f'Duplicate or fixed land study option {key}')
        if key not in choices or value not in choices[key].split():
            raise ValueError(f'Unknown setting or value for this archive: {change}')
        options[key]=value
    return options

def quality_options(archive, profile):
    """Use the exact work settings in the archive, even for GLSL constants."""
    with zipfile.ZipFile(archive) as pack:
        source=pack.read('shaders/lib/settings.glsl').decode()
        props=pack.read('shaders/shaders.properties').decode()
    props=re.sub(r'\\\r?\n[ \t]*',' ',props)
    rows=re.findall(rf'^profile\.{re.escape(profile)}[ \t]*=(.*)$',props,re.M)
    if len(rows)!=1:
        raise ValueError(f'Expected one profile named {profile} in the selected archive')
    choices=dict(re.findall(r'^(?:#define|const (?:int|float))\s+(\w+)\s+[^/\n]+//\s*\[([^\]]+)\]',source,re.M))
    options=land_options(archive,[])
    for change in rows[0].split():
        key,_,value=change.partition('=')
        if key in options or key in ('HN_GRID','HN_EXPOSURE','HN_SHUTTER','HN_DIAGNOSTIC'):
            raise ValueError(f'Duplicate or fixed quality study option {key}')
        if key not in choices or value not in choices[key].split():
            raise ValueError(f'Invalid profile setting for this archive: {change}')
        options[key]=value
    if not {'shadowDistance','shadowMapResolution'}<=options.keys():
        raise ValueError('Expected shadow settings in the quality profile')
    return options

def classpath():
    result = []
    for name in ('net.fabricmc.fabric-loader/0.19.5','net.fabricmc.intermediary/1.21.11',
                 'org.lwjgl3/3.3.3','net.minecraft/1.21.11'):
        spec=json.loads((PRISM/'meta'/(name+'.json')).read_text('utf8'))
        parts=spec['libraries']
        if 'mainJar' in spec:
            parts.append(spec['mainJar'])
        for lib in parts:
            enabled='rules' not in lib
            for rule in lib.get('rules',[]):
                if rule.get('os',{}).get('name','windows')=='windows':
                    enabled=rule['action']=='allow'
            if not enabled or 'natives-windows-' in lib['name']:
                continue
            group,artifact,version,*classifier=lib['name'].split(':')
            jar=PRISM/'libraries'/group.replace('.','/')/artifact/version/('-'.join([artifact,version,*classifier])+'.jar')
            if not jar.is_file():
                raise FileNotFoundError(jar)
            result.append(jar)
    return result

def prepare(folder, enabled, archive):
    mods=folder/'mods'
    mods.mkdir(parents=True)
    for name in ['fabric-api-0.141.7+1.21.11.jar','sodium-fabric-0.8.6+mc1.21.11.jar',
                 'iris-fabric-1.10.6-vibris.3+mc1.21.11.jar']:
        shutil.copyfile(LAB/'mods'/name,mods/name)
    api=next((LAB/'.fabric/processedMods').glob('fabric-client-gametest-api-v1-4.+bfe9fcf453-*.jar'))
    shutil.copyfile(api,mods/api.name)
    game=LAB/'.fabric/remappedJars/minecraft-1.21.11-0.19.5/client-intermediary.jar'
    deps=[api,game,*classpath()]
    cls=folder/'compiled'
    subprocess.run(['javac','--release','21','-proc:none','-cp',os.pathsep.join(map(str,deps)),
                    '-d',cls,ROOT/'tools/NativeScene.java'],check=True)
    with zipfile.ZipFile(mods/'native-scenes.jar','w') as z:
        z.writestr('fabric.mod.json',json.dumps(dict(schemaVersion=1,id='native_scenes',version='1.0.0',
                   environment='client',entrypoints={'fabric-client-gametest':['halcyon.qa.NativeScene']})))
        for f in cls.rglob('*.class'): z.write(f,f.relative_to(cls).as_posix())
    (folder/'config').mkdir()
    (folder/'shaderpacks').mkdir()
    (folder/'frames').mkdir()
    pack='Halcyon-Native.zip'
    shutil.copyfile(archive,folder/'shaderpacks'/pack)
    (folder/'config/iris.properties').write_text(f'shaderPack={pack}\nenableShaders={str(enabled).lower()}\ndisableUpdateMessage=true\n')
    (folder/'options.txt').write_text('version:4671\nskipMultiplayerWarning:true\nonboardAccessibility:false\nmaxAnisotropyBit:1\n'
                                        'soundCategory_master:0.0\nfullscreen:false\nrenderDistance:8\n'
                                        'simulationDistance:5\npauseOnLostFocus:false\nenableVsync:false\n')
    (folder/'run.args').write_text('\n'.join(['-Xms512m','-Xmx4G','-Dfabric.client.gametest',
        # Chunk generation can outlast Fabric's packet watchdog on startup.
        # Use the explicit ready() disk check and settling ticks in NativeScene.
        '-Dfabric.client.gametest.disableNetworkSynchronizer=true',
        '-Dfabric.client.gametest.modid=native_scenes','-Djava.awt.headless=true','-cp',
        '"'+os.pathsep.join(p.as_posix() for p in classpath())+'"',
        'net.fabricmc.loader.impl.launch.knot.KnotClient',
        '--gameDir . --version 1.21.11 --versionType release --assetIndex 29',
        '--assetsDir "'+(PRISM/'assets').as_posix()+'"',
        '--username NativeQA --uuid 298b61b521ac34448b32108bf6770026 --accessToken 0',
        '--width 1280 --height 720']),encoding='utf8')

def flight_samples(output, chart):
    rows=[]
    for line in re.findall(r'NATIVE_FLIGHT (.*)',output):
        leg,tick,ms,biome,data=line.split(" ",4)
        pose,raw,air=json.loads(data)
        row=dict(leg=leg,tick=int(tick),ms=int(ms),biome=biome,pose=pose)
        if chart:
            if len(raw)!=6 or len(air)!=6:
                raise SystemExit("Missing flight weight samples")
            row.update(raw=raw,air=air)
        rows.append(row)
    if [(r["leg"],r["tick"]) for r in rows] != [(leg,i) for leg in ("ridge","coast") for i in range(241)]:
        raise SystemExit("Incomplete flight")
    return rows

def motion_summary(work, output):
    folder=work/'motion'
    images={p.stem for p in folder.glob('*.png') if p.stat().st_size>2048}
    poses={name:dict(tick=int(tick),xyz_yaw_pitch=json.loads(p))
           for tick,name,p in re.findall(r'NATIVE_POSE (\d+) (\w+) (\[.*?\])',output)}
    data=re.findall(r'NATIVE_MOTION_NS (\[.*?\])',output)
    if len(data)!=1 or len(poses)!=7 or poses.keys()!=images:
        raise SystemExit('Missing motion images or measurement data')
    ns=json.loads(data[0])
    if len(ns)!=1200 or min(ns)<=0:
        raise SystemExit('Invalid motion timestamps')
    ordered=sorted(ns)
    cost=dict(p50=statistics.median(ns)/1e6,p95=ordered[1139]/1e6,p99=ordered[1187]/1e6,
              maximum=ordered[-1]/1e6,worst_tick=ns.index(ordered[-1]))
    summary=dict(resolution=[2560,1440],chunks=8,ticks=len(ns),poses=poses,
                 measurement='One extra game renderer draw per client tick, GL timestamps excluding screenshots',
                 draw_ms=cost)
    (folder/'timing.json').write_text(json.dumps(dict(**summary,draw_ns=ns),indent=2)+'\n',encoding='utf8')
    print('Motion draw timings, milliseconds',cost)
    return summary

if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('run',type=int)
    parser.add_argument('--chunks',type=int,choices=(8,16),default=8)
    parser.add_argument('--vanilla', action='store_true',help='Keep Iris loaded but turn its shaders off for this test only')
    parser.add_argument('--motion',action='store_true',help='Measure a 1200-tick rain and waterline route')
    parser.add_argument('--roadmap-lab',action='store_true',help='Enable adaptive exposure and screen-space diffuse rays')
    route=parser.add_mutually_exclusive_group()
    route.add_argument('--metal-only',action='store_true')
    route.add_argument('--quality-study',choices=QUALITY_PROFILES,type=str.upper,help='Compare presets in fixed daylight over water and under trees')
    route.add_argument('--nether-study',action='store_true',help='Lava motion, waterfall and lamp removal at fixed exposure')
    route.add_argument('--land-study',action='store_true',help='Fixed Daylight comparison through all three dimensions')
    parser.add_argument('--land-events',action='store_true',help='Overworld transit, desert, summit and held-light checks')
    parser.add_argument('--land-detail',action='store_true',help='Mark a land study as a same-build option control')
    parser.add_argument('--land-option',action='append',default=[],metavar='HN_KEY=VALUE',
                        help='Set an extra archive option for the land or Nether study (repeatable)')
    route.add_argument('--light-study',action='store_true',help='Fixed exposure shadow and lamp comparison')
    route.add_argument('--water-study',action='store_true',help='Fixed exposure pond, spray, slopes and removable post comparison')
    route.add_argument('--climate-study',action='store_true',help='Fixed shore, biome transitions, shallow beds and rainy inlet')
    route.add_argument('--climate-climb',action='store_true',help='Same sightline through five heights in plains, old-growth pine and jagged peaks')
    route.add_argument('--climate-flight',action='store_true',help='Two moving routes through natural mountain and coastal biomes')
    parser.add_argument('--biome-air',type=int,choices=(0,1),help='Override Biome Atmosphere in an isolated climate run')
    parser.add_argument('--grid',type=int,choices=(0,8,16,32,64,128,256),help='Water effect grid per block, 0 for smooth')
    parser.add_argument('--debug-light',type=int,choices=range(5,21))
    parser.add_argument('--dh',action='store_true',help='Include the pinned Distant Horizons client')
    parser.add_argument('--transport',type=int,choices=[0,1,2,3,4])
    parser.add_argument('--local-reflections',action='store_true')
    parser.add_argument('--tripod',type=int,choices=[1,2,4,8,16,30])
    parser.add_argument('--cinema',action='store_true',help='Test temporal smoothing and adaptive metering')
    parser.add_argument('--night-sea',action='store_true',help='Enable bioluminescence and dispersion')
    parser.add_argument('--contact',type=int,choices=(0,50,75,100))
    parser.add_argument('--reflection-lab',action='store_true')
    parser.add_argument('--lens-lab',action='store_true',help='Test manual-focus depth of field (5 blocks)')
    parser.add_argument('--water-mesh',type=int,choices=(0,65,100,135),help='Override water surface displacement in this test')
    parser.add_argument('--systems-lab',action='store_true',help='Test the combined voxel, terrain material, and contact-shadow paths')
    parser.add_argument('--camera-lab',action='store_true',help='Test center-weighted metering and ice dispersion')
    parser.add_argument('--lamplight',type=int,choices=(0,1),help='Override Local Block Light in this test only')
    parser.add_argument('--current',type=int,choices=(0,1,2,3),help='Override current mode in this test only')
    parser.add_argument('--indirect',type=int,choices=(0,4,8,10,14,22),help='Override indirect samples only in the isolated test')
    parser.add_argument('--archive',type=Path,default=ROOT/'out/Halcyon-Native.zip',
                        help='Use a local Halcyon Native ZIP for a matched baseline')
    parser.add_argument('--cave-study',action='store_true',help='Four stationary cave captures at fixed exposure and a GPU timing')
    parser.add_argument('--weather-study',action='store_true',help='Clearing shower, dusk, night sea and backlight at fixed exposure')
    parser.add_argument('--without-film',action='store_true',help='Bypass the film stage on the weather study')
    parser.add_argument('--weather-exposure',choices=['average','trails'],help='Weather study with a one-second tripod exposure')
    parser.add_argument('--ocean-study',action='store_true',help='Open ocean, storms, rocky shore, pool and dive at fixed exposure')
    parser.add_argument('--ocean-strong',action='store_true',help='Test strong waves and the saved lab quality settings on the ocean route')
    parser.add_argument('--ocean-reel',action='store_true',help='Save 240 frames over four shots in a dedicated ocean study')
    args=parser.parse_args()
    if args.ocean_strong and not args.ocean_study:
        parser.error('--ocean-strong requires --ocean-study')
    if args.ocean_reel and not args.ocean_study:
        parser.error('--ocean-reel requires --ocean-study')
    climate=args.climate_study or args.climate_climb or args.climate_flight
    if args.climate_flight and (args.chunks!=8 or args.debug_light not in (None,19,20)):
        parser.error('Use eight chunks and the standard view, Biome Weights (19) or Air Extinction (20)')
    if args.biome_air is not None and not climate:
        parser.error('--biome-air requires --climate-study, --climate-climb or --climate-flight')
    if climate and (args.vanilla or args.cave_study or args.camera_lab or args.cinema
                               or args.systems_lab or args.roadmap_lab or args.lens_lab or args.tripod):
        parser.error('Climate study requires enabled shaders, a neutral camera and a dedicated route')
    focused=args.light_study or args.metal_only or args.water_study or args.cave_study or climate
    if args.ocean_study and (focused or args.vanilla or args.debug_light or args.camera_lab or args.cinema
                             or args.systems_lab or args.roadmap_lab or args.lens_lab or args.tripod):
        parser.error('Ocean study requires enabled shaders, a neutral camera and a dedicated route')
    focused=focused or args.ocean_study
    if args.without_film and not args.weather_study:
        parser.error('--without-film requires --weather-study')
    if args.weather_exposure and (not args.weather_study or args.without_film):
        parser.error('--weather-exposure requires --weather-study with film enabled')
    if args.weather_study and (focused or args.vanilla or args.debug_light or args.camera_lab or args.cinema
                               or args.systems_lab or args.roadmap_lab or args.lens_lab or args.tripod or args.motion):
        parser.error('Weather study requires enabled shaders, fixed exposure and a dedicated route')
    focused=focused or args.weather_study
    if args.quality_study:
        allowed={'run','chunks','archive','quality_study'}
        if any(value!=parser.get_default(k) for k,value in vars(args).items() if k not in allowed):
            parser.error('Use --quality-study with only --archive and --chunks')
    if args.nether_study:
        allowed={'run','chunks','archive','nether_study','land_option'}
        if any(value!=parser.get_default(k) for k,value in vars(args).items() if k not in allowed):
            parser.error('Use a dedicated --nether-study with --land-option for extra shader options')
    if (args.land_events or args.land_detail or args.land_option) and not (args.land_study or args.nether_study):
        parser.error('--land-events, --land-detail and --land-option require --land-study')
    if args.land_detail and not args.land_option:
        parser.error('Provide at least one --land-option HN_KEY=VALUE for --land-detail')
    if args.land_study:
        allowed={'run','chunks','archive','land_study','land_detail','land_option','land_events'}
        if any(value!=parser.get_default(k) for k,value in vars(args).items() if k not in allowed):
            parser.error('Use a dedicated --land-study with --land-option for extra shader options')
    focused=focused or args.land_study or args.nether_study or bool(args.quality_study)
    if args.cave_study and (args.vanilla or args.water_study or args.metal_only or args.light_study or args.camera_lab or args.cinema or args.roadmap_lab or args.lens_lab or args.tripod):
        parser.error('Cave study requires a neutral camera and a dedicated route')
    if args.water_study and (args.vanilla or args.debug_light or args.systems_lab or args.roadmap_lab or args.camera_lab or args.lens_lab):
        parser.error('Water study requires enabled shaders and neutral camera settings')
    if args.motion and focused:
        parser.error('Motion requires the full route')
    if args.vanilla and (args.light_study or args.debug_light or args.contact is not None):
        parser.error('Lighting controls require enabled shaders')
    if not args.archive.is_file() or not zipfile.is_zipfile(args.archive):
        parser.error('Expected a local Halcyon Native ZIP')
    options={}
    if args.land_study or args.nether_study or args.quality_study:
        try:
            options=(quality_options(args.archive,args.quality_study) if args.quality_study
                     else land_options(args.archive,args.land_option))
        except (KeyError,ValueError) as exc:
            parser.error(str(exc))
    if args.weather_exposure:
        with zipfile.ZipFile(args.archive) as pack:
            if b'#define HN_TRAILS ' not in pack.read('shaders/lib/settings.glsl'):
                parser.error('Selected archive has no Light Trails control')
    if args.biome_air is not None:
        with zipfile.ZipFile(args.archive) as pack:
            if b'#define HN_BIOME_AIR ' not in pack.read('shaders/lib/settings.glsl'):
                parser.error('Selected archive has no Biome Atmosphere control')
    if args.vanilla and (args.grid is not None or args.indirect is not None or args.current is not None or args.lamplight is not None or args.camera_lab or args.systems_lab or args.water_mesh is not None or args.lens_lab or args.reflection_lab or args.roadmap_lab):
        parser.error('Shader options require enabled shaders')
    work=ROOT/'out'/f'play-{args.run}'
    work.mkdir()
    prepare(work,not args.vanilla,args.archive)
    if args.dh:
        dh='DistantHorizons-3.4.1-1.21.11-fabric-neoforge.jar'
        shutil.copyfile(LAB/'mods'/dh,work/'mods'/dh)
    if args.weather_study:
        options.update(HN_METER=2,HN_FILM=int(not args.without_film),HN_PLANKTON=1)
        if args.weather_exposure:
            options.update(HN_SHUTTER=1,HN_TRAILS=int(args.weather_exposure=='trails'))
    if args.cave_study or args.ocean_study or climate:
        options.update(HN_FILM=0,HN_METER=2,HN_GLARE='0.0',HN_GRAIN='0.0',HN_STOCK=0)
    if args.biome_air is not None:
        options['HN_BIOME_AIR']=args.biome_air
    if args.ocean_strong:
        options.update(HN_WAVE_STRENGTH='2.0',HN_WATER_CLARITY='0.75',HN_WAVE_LAYERS=6,
                       HN_REFLECT_STEPS=24,HN_CLOUD_STEPS=12,HN_SHADOW_SAMPLES=9)
    if args.transport is not None: options['HN_TRACE_GI']=args.transport
    if args.local_reflections: options.update(HN_LOCAL_REFLECTIONS=1,HN_MATERIAL_REFLECTIONS=1)
    if args.tripod: options['HN_SHUTTER']=args.tripod
    if args.cinema: options.update(HN_TEMPORAL_AA=1,HN_METER=3)
    if args.night_sea: options.update(HN_PLANKTON=1,HN_DISPERSION=1,HN_LAVA_DETAIL=2)
    if options and args.vanilla: parser.error('Extra options require shaders')
    if args.motion: (work/'motion').mkdir()
    if args.ocean_reel: (work/'reel').mkdir()
    if args.indirect is not None:
        (work/'shaderpacks/Halcyon-Native.zip.txt').write_text(f'HN_INDIRECT_SAMPLES={args.indirect}\n',encoding='ascii')
    if options:
        with (work/'shaderpacks/Halcyon-Native.zip.txt').open('a',encoding='ascii') as config:
            for key,value in options.items(): config.write(f'{key}={value}\n')
    if args.current is not None:
        with (work/'shaderpacks/Halcyon-Native.zip.txt').open('a',encoding='ascii') as config:
            config.write(f'HN_CURRENT={args.current}\n')
    if args.lamplight is not None:
        with (work/'shaderpacks/Halcyon-Native.zip.txt').open('a',encoding='ascii') as config:
            config.write(f'HN_LAMPLIGHT={args.lamplight}\n')
    if args.camera_lab:
        with (work/'shaderpacks/Halcyon-Native.zip.txt').open('a',encoding='ascii') as config:
            config.write('HN_METER=1\nHN_DISPERSION=1\n')
    if args.systems_lab:
        with (work/'shaderpacks/Halcyon-Native.zip.txt').open('a',encoding='ascii') as config:
            config.write('HN_FLOOD_GI=1\nHN_CONTACT_SHADOWS=1\nHN_LABPBR=1\nHN_CURRENT=2\n')
    if args.water_mesh is not None:
        with (work/'shaderpacks/Halcyon-Native.zip.txt').open('a',encoding='ascii') as config:
            config.write(f'HN_WAVE_MESH={args.water_mesh}\n')
    if args.lens_lab:
        with (work/'shaderpacks/Halcyon-Native.zip.txt').open('a',encoding='ascii') as config:
            config.write('HN_APERTURE=1.0\nHN_FOCUS_DISTANCE=5.0\n')
    if args.reflection_lab:
        with (work/'shaderpacks/Halcyon-Native.zip.txt').open('a',encoding='ascii') as config:
            config.write('HN_MATERIAL_REFLECTIONS=1\n')
    if args.roadmap_lab:
        with (work/'shaderpacks/Halcyon-Native.zip.txt').open('a',encoding='ascii') as config:
            config.write('HN_TRACE_GI=1\nHN_METER=3\n')
    if args.grid is not None:
        with (work/'shaderpacks/Halcyon-Native.zip.txt').open('a',encoding='ascii') as config:
            config.write(f'HN_GRID={args.grid}\n')
    if args.light_study or args.water_study or args.debug_light or args.contact is not None:
        with (work/'shaderpacks/Halcyon-Native.zip.txt').open('a',encoding='ascii') as config:
            if args.light_study or args.water_study: config.write('HN_GRAIN=0.0\nHN_GLARE=0.0\nHN_METER=2\nHN_STOCK=0\n')
            if args.debug_light: config.write(f'HN_DIAGNOSTIC={args.debug_light}\n')
            if args.contact is not None:
                config.write(f'HN_CONTACT_SHADOWS={int(args.contact>0)}\n')
                if args.contact: config.write(f'HN_EFFECT_RESOLUTION={args.contact}\n')
    print('Isolated test',work,flush=True)
    with (work/'run.log').open('wb') as log:
        rc=subprocess.run([JAVA,f'-Dhn.chunks={args.chunks}',f'-Dhn.motion={str(args.motion).lower()}',
                           f'-Dhn.climateStudy={str(args.climate_study).lower()}',
                           f'-Dhn.climateClimb={str(args.climate_climb).lower()}',
                           f'-Dhn.climateFlight={str(args.climate_flight).lower()}',
                           f'-Dhn.flightChart={str(args.debug_light==19).lower()}',
                           f'-Dhn.weatherStudy={str(args.weather_study).lower()}',
                           f'-Dhn.netherStudy={str(args.nether_study).lower()}',
                           f'-Dhn.landStudy={str(args.land_study or bool(args.quality_study)).lower()}',
                           f'-Dhn.qualityStudy={str(bool(args.quality_study)).lower()}',
                           f'-Dhn.landEvents={str(args.land_events).lower()}',
                           f'-Dhn.oceanStudy={str(args.ocean_study).lower()}',
                           f'-Dhn.oceanReel={str(args.ocean_reel).lower()}',
                           f'-Dhn.waterStudy={str(args.water_study).lower()}',f'-Dhn.caveStudy={str(args.cave_study).lower()}',
                           f'-Dhn.lightStudy={str(args.light_study).lower()}',f'-Dhn.metalOnly={str(args.metal_only).lower()}','@run.args'],cwd=work,stdout=log,stderr=subprocess.STDOUT,
                          timeout=660 if args.motion else 480,creationflags=subprocess.CREATE_NO_WINDOW).returncode
    output=(work/'run.log').read_text('utf8',errors='replace')
    if rc or 'NATIVE complete' not in output:
        raise SystemExit('Test failed, check run.log')
    if not args.vanilla:
        expected=['Using shaderpack: Halcyon-Native.zip']
        if not options and not args.light_study and not args.water_study and args.grid is None and not args.debug_light and args.contact is None and args.indirect is None and args.current is None and args.lamplight is None and not args.camera_lab and not args.systems_lab and args.water_mesh is None and not args.lens_lab and not args.reflection_lab and not args.roadmap_lab:
            with zipfile.ZipFile(args.archive) as pack:
                expected.append('Profile: MAX' if b'#define HN_STYLE ' in pack.read('shaders/lib/settings.glsl') else 'Profile: HIGH')
        dimensions=('overworld',) if focused and (not args.land_study or args.land_events) else ('overworld','the_nether','the_end')
        if args.nether_study: dimensions=('overworld','the_nether')
        if args.quality_study:
            selected=re.findall(r'Profile: (\w+)',output)
            if not selected or selected[-1]!=args.quality_study:
                raise SystemExit(f'Expected Iris profile {args.quality_study}, found {selected}')
        expected += ['Creating pipeline for dimension minecraft:'+d for d in dimensions]
        if any(token not in output for token in expected) or re.search(
                r'(?i)failed to (compile|link|create pipeline)|shader.*failed to load|shader compilation failed',output):
            raise SystemExit('Missing or failed Iris pipeline, check run.log')
    elif 'Using shaderpack: Halcyon-Native.zip' in output:
        raise SystemExit('Expected shaders off')
    if 'That position is not loaded' in output:
        raise SystemExit('Fixture placement failed in unloaded chunks, check run.log')
    frames={p.stem for p in (work/'frames').glob('*.png') if p.stat().st_size>2048}
    required=set(re.findall(r'capture\(ctx,"(\w+)"',(ROOT/'tools/NativeScene.java').read_text()))
    extras={"sunsetShadow","sealedLamp","apertures","aperturesReverse"}
    water_extras={"gap","postRemoved","slopes","isolated","spray"}
    required-=extras|water_extras
    if args.water_study:
        required=water_extras|{"channel","channelWest","channelNorth","channelEast","current","dam",
                               "pool","shallows","falls","dive"}
    if args.light_study: required=extras|{"lamps","lampTurn","lampRemoved","penumbra","penumbraLow"}
    if args.metal_only: required={"metalReflection","metalGrazing","wetStone"}
    if args.cave_study: required={"cave","caveB","caveC","caveD"}
    if args.climate_study:
        climates=['warm_ocean','cold_ocean','desert','swamp','jagged_peaks','cold_ocean']
        if re.findall(r'NATIVE_CLIMATE (\w+)',output)!=climates:
            raise SystemExit('Incomplete client biome sequence')
        required=set(climates)|{'warm_oceanShelf','cold_oceanShelf','coldTransition','coldRain'}
    if args.climate_climb:
        required={f'{name}{y}' for name in ('plains','old_growth_pine_taiga','jagged_peaks')
                  for y in (68,95,110,128,180)}
    if args.climate_flight:
        required={f'{leg}{tick}' for leg in ('ridge','coast') for tick in range(0,241,60)}
    if args.ocean_study:
        required={"ocean","oceanTop","oceanLow","oceanSunset","storm","stormNext","stormLow",
                  "stormTop","rocks","oceanDive","shallows","dive"}
    if args.weather_study:
        required={'cumulus','rim','firstRain','downpour','lastRain','afterRain','sunset','afterglow',
                  'darkCoast','starField','moon','whitecaps','lanterns','backlight'}
    if args.land_study or args.nether_study or args.quality_study:
        route_frames=(QUALITY_FRAMES if args.quality_study else NETHER_FRAMES if args.nether_study
                      else LAND_EVENTS if args.land_events else LAND_FRAMES)
        required=set(route_frames)
        poses={name:dict(biome=biome,xyz_yaw_pitch=json.loads(pose))
               for name,biome,pose in re.findall(r'NATIVE_LAND (\w+) (\S+) (\[.*?\])',output)}
        if tuple(poses)!=route_frames: raise SystemExit('Incomplete land route')
    if required-frames: raise SystemExit(f'Missing screenshots: {sorted(required-frames)}')
    times=re.findall(r'NATIVE_TIMING (.*)',output)
    if args.quality_study and [s.split()[:4] for s in times]!=[
            [name,'2560x1440',f'chunks={args.chunks}','n=96'] for name in QUALITY_TIMINGS]:
        raise SystemExit('Incomplete quality timings')
    if args.nether_study:
        if [s.split()[:4] for s in times]!=[[name,'2560x1440',f'chunks={args.chunks}','n=96'] for name in ('caldera','lake')]:
            raise SystemExit('Incomplete Nether timings')
        samples={name:int(t) for name,t in re.findall(r'NATIVE_SAMPLE (\w+) (\d+)',output)}
        if tuple(samples)!=NETHER_FRAMES or any(poses[f'crust{i}']!=poses['crust'] for i in range(1,8)) or poses['litVault']!=poses['darkVault']:
            raise SystemExit('Missing or mismatched Nether samples')
    if args.land_study and [s.split()[:4] for s in times]!=[
            [name,'2560x1440',f'chunks={args.chunks}','n=96'] for name in (('bothHands',) if args.land_events else LAND_TIMINGS)]:
        raise SystemExit('Incomplete land timings')
    if args.weather_study and [s.split()[0] for s in times]!=['clouds','rain','night']:
        raise SystemExit('Incomplete weather timings')
    if args.cave_study and (len(times)!=1 or not times[0].startswith('cave ')):
        raise SystemExit('Incomplete cave timings')
    if args.ocean_study and (len(times)!=1 or not times[0].startswith('ocean 2560x1440 ')):
        raise SystemExit('Incomplete ocean timings')
    if args.climate_study and (len(times)!=1 or not times[0].startswith('climate 2560x1440 ')):
        raise SystemExit('Incomplete climate timings')
    if not focused and len(times)!=3: raise SystemExit('Incomplete game timing run')
    sha=hashlib.sha256((work/'shaderpacks/Halcyon-Native.zip').read_bytes()).hexdigest()
    driver=hashlib.sha256((ROOT/'tools/NativeScene.java').read_bytes()).hexdigest()
    summary={'pack_sha256':sha,'driver_sha256':driver,'shaders':not args.vanilla,'frames':sorted(frames),'timings':times}
    evaluations=re.search(r'NATIVE_TESS_EVALUATIONS (\d+)',output)
    if evaluations:
        summary['tess_evaluations']=int(evaluations[1])
        print('Tessellation evaluations in the meadow probe:',evaluations[1])
    if options: summary['overrides']=options
    if args.dh: summary['dh']=dh
    if args.lamplight is not None: summary['lamplight_override']=args.lamplight
    if args.current is not None: summary['current_override']=args.current
    if args.camera_lab: summary['camera_lab']=True
    if args.systems_lab: summary['systems_lab']=True
    if args.water_mesh is not None: summary['water_mesh']=args.water_mesh
    if args.lens_lab: summary['lens_lab']=True
    if args.roadmap_lab: summary['roadmap_lab']=True
    if args.light_study: summary['light_study']=True
    if args.water_study: summary['water_study']=True
    if args.grid is not None: summary['grid']=args.grid
    if args.debug_light: summary['debug_light']=args.debug_light
    if args.contact is not None: summary['contact']=args.contact
    if args.metal_only: summary["metal_only"]=True
    if args.cave_study: summary['cave_study']=True
    if args.ocean_study: summary['ocean_study']=True
    if args.weather_study: summary.update(weather_study=True,chunks=args.chunks)
    if args.quality_study:
        summary.update(quality_study=True,profile=args.quality_study,chunks=args.chunks,poses=poses)
    if args.nether_study:
        summary.update(nether_study=True,chunks=args.chunks,poses=poses,
                       capture_seconds={name:(t-samples['caldera'])/1e9 for name,t in samples.items()})
    if args.land_study: summary.update(land_study=True,land_events=args.land_events,land_detail=bool(args.land_option),chunks=args.chunks,poses=poses)
    if args.climate_study: summary['climate_study']=True
    if args.climate_climb: summary['climate_climb']=True
    if args.climate_flight:
        summary.update(climate_flight=True,chunks=args.chunks,flight=flight_samples(output,args.debug_light==19))
    if args.ocean_reel:
        shots=[work/'reel'/f'surf{i:04d}.png' for i in range(240)]
        if any(not path.is_file() or path.stat().st_size<2048 for path in shots):
            raise SystemExit('Incomplete ocean sequence')
        summary['ocean_reel']=len(shots)
    if args.reflection_lab: summary['reflection_lab']=True
    if args.motion: summary['motion']=motion_summary(work,output)
    if args.indirect is not None: summary['indirect_samples_override']=args.indirect
    (work/'results.json').write_text(json.dumps(summary,indent=2)+'\n',encoding='utf8')
    print('Game test complete', *times, sep='\n')
