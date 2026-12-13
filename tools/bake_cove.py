"""Generate the cove's relief, mineral strata and rain forest. No external imagery.
Run from the repo root, then bake the mesh with tests/bake_cliffs.gd.
"""
from pathlib import Path
import subprocess
import tempfile

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

ROOT = Path(__file__).resolve().parents[1]
rng = np.random.default_rng(81471)
H, W = 448, 1024
y, x = np.indices((H, W), dtype='f')
y = H - 1 - y


def noise(dy, dx):
    field = rng.standard_normal((int(H/dy)+5, int(W/dx)+5)).astype('f')
    return ndi.map_coordinates(field, [y/dy+2, x/dx+2], order=3)


def ramp(a, b, q):
    v = np.clip((q-a)/(b-a), 0, 1)
    return v*v*(3-2*v)


def mix(a, b, k):
    return a + (b-a)*k[..., None]


def ridge(index, peaks):
    # The front of each limestone formation is a depth field, in texels.
    # Clustered flutes and an undercut lip leave shelves for vegetation.
    fine = noise(2, 1.8)
    warp = 17*noise(94, 103)+6*noise(23, 19)+1.2*fine
    q = x+warp+3*noise(8, 8)
    height = y+noise(17, 44)*4+noise(5, 6)*2.1
    cliffs = np.full_like(y, -200)
    for center, width, top, taper, tilt, offset in peaks:
        u = (q-center-tilt*y)/width
        wall = (1-abs(u)**(2.4+taper)-np.maximum(height/top, 0)**taper)
        cliffs = np.maximum(cliffs, offset+width*.93*np.maximum(.001, wall)**.62
                            + np.minimum(wall, 0)*210)
    # Landscape-scale drainage and vertical fissures.
    flute = noise(71, 16)*.51 + noise(42, 6)*.27 + noise(14, 2.8)*.16
    flute = ndi.map_coordinates(flute, [H-1-y, x+warp*.45], order=1, mode="reflect")
    stone = noise(3, 10)*.46+fine*.27+noise(1, 1)*.27
    relief = cliffs+flute*18 + stone*3 + noise(51, 42)*8
    beach = 12+noise(64, 81)*2.9+fine
    margin = ramp(3, 128, x)*ramp(1020, 888, x)
    plain = (beach+margin*(36+noise(37, 46)*13)-y)*2.3
    skirt = np.maximum(plain, relief+ramp(150,0,y)*56)
    front = np.maximum(skirt, (beach-y)*8+38)
    depth = np.clip(front, -4, 346)
    # Masked faces pick up shadows from neighbours along the solar direction.
    sun = -1 if index in (0, 3) else 1
    def lighting(z):
        ny, nx = np.gradient(ndi.gaussian_filter(z, .92))
        incidence = (nx*.70*sun + ny*.67+.23)/np.sqrt(nx*nx+ny*ny+1)
        blocked = np.zeros_like(z)
        for t in (2,4,7,11,17,26,38,53,75,105,144,195):
            block = np.roll(z, (t, t*sun), (0, 1))
            block[:t] = 0
            blocked = np.maximum(blocked, (block-z)/t)
        ao = ndi.gaussian_filter(z, 8)-z
        return (.36 + .73*ramp(-.18,.98,incidence)*ramp(1.7,.1,blocked)
                +.16*ramp(-.7,.47,incidence)) * (.71+.31*ramp(18,0,ao))
    rock = mix(np.array([44,47,51]),np.array([199,182,154]),
               ramp(-1.5,1.45,flute+stone*.51+noise(74,49)*.6))
    rock *= (1+.14*stone+.12*fine)[..., None]
    light = lighting(depth)
    rock *= light[..., None]
    # Rounded clusters of leaves at three scales, with darker undergrowth.
    canopy = noise(12,13)*.29+noise(4,4)*.24+noise(1.45,1.5)*.11
    slope = np.gradient(ndi.gaussian_filter(depth, 9), axis=0)
    woods = ramp(.06,.68, .68*ramp(160,24,y)+noise(42,63)*.28+.28*canopy+
                 ramp(.36,1.56,slope)*.63+.75*ramp(51,7,relief))
    crowns = np.zeros_like(x)
    for s in (13,6,3):
        seeds = rng.random(x.shape)<.77/s**2
        distance = ndi.distance_transform_edt(~seeds)
        crowns += np.sqrt(np.maximum(0, 1-(distance/s)**2))*s*.69
    leaves = mix(np.array([10,46,34]),np.array([154,191,65]),
                 ramp(-.62,1.5, canopy+.65*noise(39,51)+.38*noise(7,8)))
    leaf_light = lighting(depth+crowns+canopy*5)
    leaves *= ((.39+leaf_light*.69)*(.38+light*.69)*(1+.34*canopy+.12*fine))[...,None]
    col = mix(rock, leaves, woods)
    sand = mix(np.array([118,100,74]),np.array([255,227,175]),ramp(-.3,1.3,light+.16*fine))
    col = mix(sand, col, ramp(-1.,2.,y-beach+canopy*7))
    col = mix(np.array([226,251,245]),col,ramp(0,5,y+fine*1.6))
    keep = (front+canopy*6+crowns*.63 > 0) & (x>6) & (x<W-7)
    return np.dstack((np.clip(col,0,255),255*keep)).astype('uint8'), depth


def headlands():
    groups = [
        [(207,128,162,3,.18,0),(401,170,338,2,-.12,12),(581,145,263,4,-.14,0),
         (675,87,278,3,-.05,9),(751,133,126,2,.19,80)],
        [(211,120,98,2,-.23,80),(374,134,215,5,.05,47),(526,118,324,4,.09,32),
         (721,137,281,3,-.21,12),(828,112,159,3,.12,7)],
        [(171,86,121,3,-.04,39),(360,95,291,6,-.04,5),(510,93,364,4,.13,20),
         (594,165,148,2,.25,47),(802,102,105,4,-.13,15)],
        [(197,122,98,2,-.08,25),(341,163,238,2,.32,9),(553,193,333,2,-.12,5),
         (732,166,212,2,.15,49),(875,68,124,3,-.12,16)]]
    result = [ridge(i, group) for i, group in enumerate(groups)]
    pixels = np.vstack([np.hstack([result[j][0],result[j+1][0]]) for j in [0,2]])
    Image.fromarray(pixels).resize((1536,672),Image.Resampling.LANCZOS).save(ROOT/'limestone.png')
    # Temporary depth source. Only the indexed mesh goes into the game.
    depth = np.vstack([ndi.gaussian_filter(r[1], 6) for r in result])
    np.uint8(np.clip(depth*.7,0,255)).tofile(ROOT/'tests/relief.bin')


def winds():
    with tempfile.TemporaryDirectory() as d:
        target = Path(d)/'clouds'
        subprocess.run(['c++','-std=c++17','-O3',str(ROOT/'tools/clouds.cpp'),'-o',str(target)],check=True)
        data = subprocess.check_output([target])
        Image.frombytes('RGB',(3072,448),data).save(ROOT/'trade_winds.png')


def materials():
    # R: longitudinal coir fibres, G: quarter-sawn wood, B: pore/roughness.
    # All three channels tile, including the seam around the coconut.
    from bake_lagoon import field
    shape = (512,512)
    v,u = np.indices(shape, dtype='f')
    fibre = field(shape,(91, 2))*.59+field(shape,(17,1.3))*.37 + field(shape,(147,17))*.55
    fibre = ndi.map_coordinates(fibre,[v,u+field(shape,(74,93))*2.4],mode='grid-wrap')
    fibre += .22*field(shape,(6,1.5))
    shift = field(shape,111)*18+field(shape,(84,119))*4.2 + field(shape,(14,65))*1.07
    bands = np.sin((v+shift)*np.pi/8)
    wood = .39*field(shape,(2,111))+.38*field(shape,(8,97))+.67*field(shape,135)
    wood = ndi.map_coordinates(wood,[v+shift,u],mode='grid-wrap') + bands*.35
    wood -= .72*np.maximum(0,bands)**7
    pores = field(shape,(2,4))*.47+field(shape,(1,1))*.77
    pixels = np.stack((.5+.195*fibre,.52+.164*wood,.5+.18*pores),axis=-1)
    Image.fromarray(np.uint8(np.clip(pixels*255,0,255))).save(ROOT/'fibres.png')


if __name__ == '__main__':
    materials()
    winds()
    headlands()
