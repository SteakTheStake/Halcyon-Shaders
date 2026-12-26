"""Check the visible direction and isolation markers in a 1600x900 water study."""
from pathlib import Path
import argparse
import json
import numpy as np
from PIL import Image

ROOT=Path(__file__).resolve().parents[1]

def direction(image,x,y,r):
    # The arrowhead adds area on the downstream half of the long axis.
    patch=image[y-r:y+r,x-r:x+r]
    coords=np.argwhere(patch.min(axis=2)>195)
    if len(coords)<25:
        raise ValueError(f"Missing arrow at {x},{y}")
    lo,hi=coords.min(0),coords.max(0)
    axis=(hi-lo).argmax()
    shift=coords.mean(0)[axis]-0.5*(lo+hi)[axis]
    if abs(shift)<0.65 or (hi-lo)[axis]<12:
        raise ValueError(f"Indistinct arrow at {x},{y}")
    return (("up","down"),("left","right"))[axis][int(shift>0)]

def check(run):
    path=ROOT/f"out/play-{run}"
    report=json.loads((path/"results.json").read_text())
    if not report.get("water_study") or report.get("current_override")!=3:
        raise ValueError("Expected --water-study --current 3")
    def frame(name):
        with Image.open(path/"frames"/(name+".png")) as img:
            assert img.size==(1600,900)
            return np.asarray(img.convert("RGB"))
    slopes=frame("slopes")
    directions=[direction(slopes,x,y,19) for y in (289,610) for x in (639,960)]
    print("Four chambers",directions)
    assert directions==["down","up","right","left"]
    directions=[direction(frame(name),800,450,25) for name in
                ("channel","channelWest","channelNorth","channelEast","postRemoved")]
    print("Rotated channel and cleared channel",directions)
    assert directions==["up","left","down","right","up"]
    # Use a patch clear of the rim, lantern, and brick dam.
    dam=frame("dam")[635:750,515:1085]
    assert (dam[:,:,0]<50).all() and (dam[:,:,1]<85).all() and (dam[:,:,2]>70).all()
    pool=frame("isolated")[239:764,240:1360]
    violet=(pool[:,:,0]>122)&(pool[:,:,1]<135)&(pool[:,:,2]>175)
    counts=violet[:142,125:378].sum(),violet[:142,735:990].sum()
    assert all(3500<c<8500 for c in counts)
    assert violet.sum()==sum(counts)
    assert (pool.min(axis=2)>195).sum()==0
    print("Quiet dam and isolated pool. Bubble source pixels",*counts)

if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("run",type=int)
    check(parser.parse_args().run)
