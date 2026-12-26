"""Build a local before/after slider for identical archives, different options."""
import argparse
from pathlib import Path
import json
import re
from review import OUT, capture, load_run, preview_name, study_options

SCENES=[
    ('nightSurf','After dark','Look just below the falls for glowing turbulence. Check quiet water on either side.'),
    ('golden','Last light on the pier','Follow the reflection past the posts and look for color in the shadows.'),
    ('meadow','Open country','Compare the near gravel, bright sand and distant coast.'),
    ('pool','Test pool','Inspect the bank, spillways and the sharp shelf below the surface.'),
    ('dive','Below the surface','Check the viewing cone and the contrast of the submerged bed.'),
    ('ice','Through the ice','Look at the color of the lantern behind clear ice. Check the fence edges for refraction leaks.'),
    ('lamps','Lamp room','Compare light through the openings with the area behind the solid wall.'),
    ('lampRemoved','Light removed','Check for residual color on the stone.'),
    ('cave','Sheltered water','Look at reflections under the ceiling and the separation between water and rock.'),
    ('wetStone','Wet stone','Check the rain, the red wall and the lamp reflected in the pool.'),
    ('metalReflection','Polished floor','Compare reflections from the lamp and the vertical post.'),
    ('nether','Nether','Look for a hot core and darker edges on distant lava.'),
    ('end','Planet system','Watch the sky gradient around the bright rings.'),
]

def build(default_run,feature_run):
    base,old,b=load_run(default_run,True,SCENES)
    active,new,a=load_run(feature_run,True,SCENES)
    if old['pack_sha256']!=new['pack_sha256'] or old['driver_sha256']!=new['driver_sha256']:
        raise ValueError('Expected identical archives and camera drivers')
    version=preview_name(base,old)
    if preview_name(active,new)!=version: raise ValueError('Preview mismatch')
    if (base/'shaderpacks/Halcyon-Native.zip.txt').exists() and study_options(base):
        raise ValueError('Control must use pack defaults')
    opts=study_options(active)
    for key in ('HN_LOCAL_REFLECTIONS','HN_FLOOD_GI','HN_CONTACT_SHADOWS','HN_LABPBR','HN_TEMPORAL_AA','HN_PLANKTON'):
        if opts.get(key)!='1': raise ValueError('Missing '+key)
    if opts.get('HN_TRACE_GI')!='4': raise ValueError('Set --transport 4')
    pairs=[]
    for key,label,note in SCENES:
        row=dict(name=label,note=note,on=capture(active,key),off=capture(base,key))
        if key in a and key in b and a[key][0]==b[key][0]:
            row['times']=[*a[key],b[key][1]]
        pairs.append(row)
    html=Path(__file__).with_name('review.html').read_text(encoding='utf8')
    note=('Both runs use High and the same archive. The experimental side combines reservoir lighting, voxel light and flow, contact shadows, material maps, local reflections, displaced waves, night plankton, fractured lava, dispersion, temporal smoothing and adaptive exposure. Multiple effects change together. Weather and animation phases can differ. Timings are median GPU draw intervals across 96 frames.')
    html=re.sub(r'<footer>.*?</footer>',f'<footer>{note}</footer>',html,flags=re.S)
    for key,value in dict(TITLE='Light and motion',MODE=version,KEY='hidden',BASE='Default',CURRENT='Experiments',ROUTE='null',DATA=json.dumps(pairs)).items():
        html=html.replace('@@'+key+'@@',value)
    if '@@' in html: raise ValueError('Unfilled template field')
    path=OUT/'Features.html'
    path.write_text(html,encoding='utf8')
    print(len(pairs),'pairs',path)

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('default_run',type=int)
    parser.add_argument('feature_run',type=int)
    args=parser.parse_args()
    build(args.default_run,args.feature_run)
