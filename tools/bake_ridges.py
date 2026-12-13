"""Bake two volcanic massifs and their two nearer forested spurs.
Run from the root, followed by godot --headless -s tests/bake_cliffs.gd.
"""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
from scipy.interpolate import PchipInterpolator

ROOT = Path(__file__).resolve().parents[1]
W, H = 1024, 256
SAMPLES = (193, 9)
# Each crest is independent of the shore below. Broad, eroded summits
# break into narrow scarps, a saddle and a second, lower shoulder.
CRESTS = [
    [(0,0),(.09,.15),(.18,.32),(.242,.51),(.284,.548),(.312,.495),
     (.373,.66),(.39,.675),(.426,.914),(.446,.934),(.46,.996),(.499,1.),
     (.51,.965),(.538,.95),(.556,.786),(.604,.716),(.638,.792),(.666,.757),
     (.685,.64),(.709,.608),(.76,.363),(.825,.28),(.866,.255),(.96,.04),(1,0)],
    [(0,0),(.1,.078),(.189,.29),(.233,.33),(.283,.516),(.34,.59),(.39,.55),
     (.437,.633),(.514,.952),(.54,.986),(.557,.951),(.59,.92),(.624,.677),
     (.663,.591),(.723,.655),(.78,.426),(.865,.33),(.96,.07),(1,0)],
    [(0,0),(.134,.45),(.205,.84),(.269,1.),(.378,.715),(.517,.53),
     (.597,.322),(.703,.41),(.84,.186),(1,0)],
    [(0,0),(.104,.185),(.213,.246),(.325,.536),(.361,.54),(.474,.376),
     (.55,.41),(.665,.735),(.745,.934),(.8,.96),(.91,.376),(1,0)]]


def ramp(lo, hi, x):
    t = np.clip((x-lo)/(hi-lo),0,1)
    return t*t*(3-2*t)


def mix(a, b, weight):
    return a+(b-a)*weight[...,None]


def terrain(which):
    rng = np.random.default_rng(71981+which)
    row,col = np.indices((H,W),dtype='f')
    u,v = col/(W-1),row/(H-1)
    spur = which >= 2
    sun = 1 if which % 2 == 0 else -1

    def field(dx,dy,x=col,y=row):
        grid = rng.standard_normal((int(H/dy)+6,int(W/dx)+7)).astype('f')
        return ndi.map_coordinates(grid, [y/dy+2,x/dx+3], mode='reflect')

    # Broad, asymmetric outlines. Sample silhouette variation along x
    # only so a notch in the skyline doesn't turn into a bump below it.
    ridge = PchipInterpolator(*zip(*CRESTS[which]))(u[0]).astype('f')
    broken = .023*field(21,80)[0]+.012*field(8,40)[0]+.007*field(2,30)[0]
    ridge = np.maximum(0,ridge+broken*ramp(.02,.4,ridge))
    # Compute light in regularly spaced world sections. Differentiating
    # after fitting the mesh to the skyline would emboss every notch
    # vertically down the cliff and stretch the tree crowns.
    land = (1.-v)*1.12
    ratio = .104 if spur else .267
    y = W*ratio*land
    base = np.sin(np.pi*u).clip(0,1)**.65
    # Work in vertical sections at real elevations, so the cliff seams
    # run down the basalt and the vegetation has a consistent crown size.
    x = col+(512-col)*(1-land)*.39+18*field(116,83,col,y)+5*field(28,37,col,y)+sun*y*.21
    rib = field(45,99,x,y)*.79+field(21,51,x,y)*.33+field(9,35,x,y)*.14
    clefts = field(4,32,x,y)*.61+field(2,17,x,y)*.36
    cap = .53+.093*field(73,98,x,y)+.026*rib
    shelf = ramp(cap+.09,cap-.12,land)
    drop = np.maximum(0.,1.-land)
    flank = drop**1.39 if spur else .18*drop+.82*drop**2.1
    z = (.20*flank + .019*rib + .002*clefts + .016*shelf)*base
    z += field(109,182,x,y)*.03 + field(38,28,x,y)*.008
    # Round off the shoulders while keeping the steep outcrops.
    z = ndi.gaussian_filter(z, (1.3,1.1))
    z -= .145

    def normal(scale):
        g = ndi.gaussian_filter(z*W,scale)
        gy,gx = np.gradient(g)
        dy = gy/(y[1,0]-y[0,0])
        dx = gx
        nz = 1/np.sqrt(1+dx*dx+dy*dy)
        return -dx*nz,-dy*nz,nz

    nx,ny,nz = normal(6.)
    fx,fy,fz = normal(2.35)
    slope = .74*ny+.26*fy
    light = (.87*sun*(.68*nx+.32*fx)+.51*slope-.12*nz)
    # Test the sun ray against successively more distant spurs.
    shadow = np.zeros_like(v)
    for k in (6,13,22,34,56,94,153,243):
        col2 = col+sun*k
        top = np.interp(col2,np.arange(W),ridge)*W*ratio
        row2 = np.where(y+.57*k > top, -1., row-.57*k/(y[0,0]-y[1,0]))
        wall = ndi.map_coordinates(z,[row2,col2],order=1,mode='constant',cval=-1)
        shadow = np.maximum(shadow,(wall-z)*W/k)
    direct = ramp(-.13,.97,light)*ramp(.68,.065,shadow)
    occlusion = ramp(12,-10,ndi.gaussian_filter(z*W,17)-z*W)

    # Weathered lava, bands of scree and broken vegetated ledges.
    fissure = field(2,15,x,y)*.42+clefts*.55+.26*field(7,4,x,y)
    strata = field(17,2,x,y+rib*5.+.13*x)
    stone = mix(np.array([48,54,65]),np.array([192,162,129]),
                ramp(-1.65,1.7,fissure+.36*strata+.23*rib))
    trees = field(4,3,col,y)*.53+field(1.6,1.65,col,y)*.39+field(8,8,col,y)*.35
    exposure = ramp(.87,.41,slope+.13*trees+.1*fissure)*ramp(.26,.64,land+.05*rib)
    if spur:
        exposure *= .083
    else:
        exposure *= 1.-.83*ramp(.91,1.,land)
    canopy = .52*field(22,16,col,y)+.31*field(78,36,col,y)+.37*trees
    forest = mix(np.array([20,63,53]),np.array([88,126,60]),ramp(-1.4,1.55,canopy))
    # Sun catches the top of each clump, leaving cool pockets beneath.
    edge = trees - ndi.shift(trees,(2,-sun*2),order=1)
    forest *= np.clip(1.+.21*trees+.15*edge,.44,1.69)[...,None]
    surface = mix(forest,stone,exposure)
    ambient = (.58+.42*occlusion)[...,None]*np.array([.50,.65,.76])
    key = direct[...,None]*np.array([1.01,.79,.53])
    light = surface*(ambient+key)+np.array([7.,18.,26.])
    # Humidity settles in the gap between the foothills and the summit.
    fog = .10+.43*ramp(.68,.04,land) if not spur else .055+.15*ramp(.59,.02,land)
    light = mix(light,np.array([122,179,203]),fog)
    if not spur:
        # Fragments of cloud hang where the slopes meet the warm air
        # over the lagoon. Wisps follow the saddle, clear of the peak.
        cloud = field(86,19,col,y) + .64*field(36,9,col,y)+.29*field(7,4,col,y)
        distance = (land-.415-.064*np.sin(10.*u))/.123
        veil = ramp(-.36,1.8,cloud-distance**2)
        light = mix(light,np.array([211.,231.,242.]),veil*.45)

    land = ridge*(1.-v)
    coordinates = [(1.-land/1.12)*(H-1),col]
    def drape(data):
        return ndi.map_coordinates(data,coordinates,order=1,mode='nearest')
    light = np.stack([drape(c) for c in light.transpose(2,0,1)],axis=-1)
    z = drape(z)
    cols,rows=SAMPLES
    coords=np.meshgrid(np.linspace(0,W-1,cols),np.linspace(0,H-1,rows))
    def sample(data):
        return ndi.map_coordinates(data,coords[::-1],order=1)
    h = sample(land)
    h[:,[0,-1]]=0
    data = np.stack((h,sample(z)),axis=-1).astype('<f4')
    assert np.isfinite(data).all() and np.isfinite(light).all()
    return np.uint8(np.clip(light,0,255)),data


if __name__ == '__main__':
    tiles = [terrain(i) for i in range(len(CRESTS))]
    Image.fromarray(np.vstack([t[0] for t in tiles])).save(ROOT/'ridges.png')
    np.stack([t[1] for t in tiles]).tofile(ROOT/'tests/ridges.bin')
