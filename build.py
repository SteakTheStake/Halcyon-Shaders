"""Reproducible pack builder. No shader source outside this tree is read."""
from pathlib import Path
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED
import argparse, os, tempfile, hashlib
from datetime import datetime

ROOT=Path(__file__).resolve().parent
SOURCE=ROOT/'shaders'
OUT=ROOT/'out'
PACK='Halcyon-Native.zip'
FOUNDRY='textures/foundry.bin'
FOUNDRY_BYTES=1024*1024*4  # Headerless RGBA8, no mip chain on disk.
WORLDS={'world0':'OVERWORLD','world1':'END','world-1':'NETHER'}
GEOMETRY={
    'basic':'BASIC UNLIT','textured':'UNLIT','textured_lit':'PARTICLE',
    'particles':'PARTICLE SPRITE','terrain':'TERRAIN','entities':'ENTITY','block':'BLOCK','hand':'HAND',
    'water':'TRANSLUCENT','weather':'PARTICLE WEATHER','damagedblock':'UNLIT',
}

def programs():
    for directory,dimension in WORLDS.items():
        passes={'gbuffers_'+name:('scene','scene',flags) for name,flags in GEOMETRY.items()}
        passes.update(gbuffers_skybasic=('screen','blank',''),
                      gbuffers_skytextured=('screen','blank',''),
                      deferred=('screen','resolve','RESOLVE'),
                      composite=('screen','lens','LENS'),
                      composite1=('screen','meter','METER'),
                      composite2=('screen','temporal','TEMPORAL'),
                      final=('screen','display','DISPLAY'))
        if dimension=='OVERWORLD':
            # The shader loader reads optional feature flags from the raw
            # properties. Gate the sibling program instead of the flag.
            passes['gbuffers_terrain_solid']=passes['gbuffers_terrain']
            # Only solid Overworld geometry uses the extra stage. Keep the
            # fragment interface shared with the ordinary terrain path.
            bridge=('atlas illumination relativePos faceNormal tint material meshOffset '
                    'meshNormal atlasMidpoint atlasHalfTile plantLocal').split()
            for suffix,stage in (('tcs','tesc'),('tes','tese'),('gsh','geom')):
                shader='#version 430 compatibility\n#define HN_OVERWORLD 1\n#define HN_TERRAIN 1\n'
                if suffix=='tes':
                    shader+=''.join(f'#define {name} hnPatch_{name}\n' for name in bridge)
                shader+=f'#include "/program/terrain.{stage}.glsl"\n'
                yield f'shaders/{directory}/gbuffers_terrain_solid.{suffix}',shader.encode()
            passes['dh_terrain']=('horizon','horizon','FAR_TERRAIN')
            passes['dh_water']=('horizon','horizon','FAR_WATER')
            passes['deferred6']=passes['deferred']
            for step,spacing in enumerate((1,2,4),start=3):
                passes[f'deferred{step}']=('screen','denoise',f'DENOISE_{spacing}')
            passes['deferred1']=('screen','bounds','BOUNDS')
            passes['deferred2']=('screen','paths','PATHS')
            passes['deferred']=('screen','contact','CONTACT')
            for step in range(7):
                name='shadowcomp'+(str(step) if step else '')
                shader=f'#version 430 compatibility\n#define HN_FLOOD_STEP {step}\n#include "/program/flood.comp.glsl"\n'
                yield f'shaders/{directory}/{name}.csh',shader.encode()
            yield 'shaders/world0/shadowcomp7.csh',b'#version 430 compatibility\n#include "/program/current.comp.glsl"\n'
            passes['shadow']=('caster','caster','CASTER')
        if dimension=='NETHER':
            # Every compute step consumes the preceding step's completed volume.
            passes['deferred9']=passes.pop('deferred')
            for step in range(9):
                name='deferred'+(str(step) if step else '')
                shader=f'#version 430 compatibility\n#define HN_NETHER 1\n#define HN_GLOW_STEP {step}\n#include "/program/glow.comp.glsl"\n'
                yield f'shaders/{directory}/{name}.csh',shader.encode()
        for name,(vert,frag,flags) in passes.items():
            header='#version 330 compatibility\n'
            for key in [dimension,*flags.split()]:
                header+=f'#define HN_{key} 1\n'
            for suffix,template,stage in [('vsh',vert,'vert'),('fsh',frag,'frag')]:
                yield f'shaders/{directory}/{name}.{suffix}',(header+f'#include "/program/{template}.{stage}.glsl"\n').encode()

def check_source(path, source):
    if path.is_symlink() or not path.resolve().is_relative_to(source):
        raise ValueError(f'Unexpected external input {path}')

def read_foundry(source):
    path=source/FOUNDRY
    check_source(path,source)
    if not path.is_file():
        raise ValueError(f'Missing required Foundry terrain atlas: {path}')
    data=path.read_bytes()
    if len(data)!=FOUNDRY_BYTES:
        raise ValueError(f'{path}: expected {FOUNDRY_BYTES} bytes (1024x1024 RGBA8), got {len(data)}')
    return data

def content():
    files=dict(programs())
    # Keep the binary allowlist separate from UTF-8 newline normalization.
    files['shaders/'+FOUNDRY]=read_foundry(SOURCE)
    for name in ('jet','cirrus','sea','weather','regolith','relief'):
        texture='textures/orbit/'+name+'.png'
        png=(SOURCE/texture).read_bytes()
        if not png.startswith(b'\x89PNG\r\n\x1a\n'):
            raise ValueError('Invalid orbital texture: '+name)
        files['shaders/'+texture]=png
    for pattern in ['lib/*.glsl','program/*.glsl','voxy/*.glsl','world0/voxy*.glsl','world0/voxy.json','lang/*.lang','particle.properties','item.properties','block.properties','shaders.properties']:
        for p in sorted(SOURCE.glob(pattern)):
            check_source(p,SOURCE)
            files[p.relative_to(ROOT).as_posix()]=p.read_text(encoding='utf8').encode()
    files['README.md']=(ROOT/'README.md').read_bytes()
    return files

def write_pack():
    OUT.mkdir(exist_ok=True)
    files=content()
    preview=OUT/'preview'
    extra={p.relative_to(preview).as_posix() for p in preview.rglob('*') if p.is_file()}-files.keys()
    if extra:
        raise ValueError(f'Unexpected files in generated preview. Move them before rebuilding: {sorted(extra)}')
    path=OUT/PACK
    with tempfile.TemporaryDirectory(dir=OUT) as tmp:
        stage=Path(tmp)/PACK
        with ZipFile(stage,'w') as archive:
            for name,data in sorted(files.items()):
                info=ZipInfo(name,(2026,1,1,0,0,0))
                info.create_system=3
                info.external_attr=0o100644<<16
                archive.writestr(info,data,compress_type=ZIP_DEFLATED,compresslevel=9)
        with ZipFile(stage) as archive:
            assert len(archive.namelist())==len(files) and archive.testzip() is None
            for name,data in files.items():
                assert archive.read(name)==data
        for name,data in files.items():
            p=OUT/'preview'/name
            p.parent.mkdir(exist_ok=True,parents=True)
            p.write_bytes(data)
        os.replace(stage,path)
    print(len(files),'files verified',hashlib.sha256(path.read_bytes()).hexdigest(),path)
    return path

def install(source,directory):
    if not directory.is_dir() or directory.name.lower()!='shaderpacks':
        raise ValueError('Choose an existing shaderpacks directory')
    target=directory/PACK
    if target.is_symlink(): raise ValueError('Refusing a symlink')
    data=source.read_bytes()
    old=target.read_bytes() if target.exists() else None
    if old==data:
        print('Already current',target)
        return
    if old is not None:
        backups=OUT/'previous'
        backups.mkdir(exist_ok=True)
        backup=backups/(datetime.now().strftime('%Y-%m-%d_%H-%M-%S_')+hashlib.sha256(old).hexdigest()[:12]+'.zip')
        backup.write_bytes(old)
    with tempfile.NamedTemporaryFile(dir=directory,delete=False,suffix='.tmp') as f:
        f.write(data)
    stage=Path(f.name)
    try:
        if old!=(target.read_bytes() if target.exists() else None):
            raise RuntimeError('Pack was changed during installation')
        os.replace(stage,target)
        assert target.read_bytes()==data
    finally:
        stage.unlink(missing_ok=True)
    print('Verified side-by-side install',target)

if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('--install',type=Path,metavar='SHADERPACKS')
    args=parser.parse_args()
    path=write_pack()
    if args.install: install(path,args.install.resolve())
