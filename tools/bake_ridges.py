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


# The geometry is sampled at the original resolution. The colour atlas
# uses a uniform scale along each axis instead of pinching a whole
# vertical strip into the space between the water and the skyline.
WIDTH = 2048
WALL = 512
WOOD = 256
HEADROOM = 1.12


def crown_depth(rng, shape, spur):
    """Overlapping tree crowns at three scales, with a broken understory."""
    h, w = shape
    depth = np.zeros(shape, dtype='f')
    for radius in ([12, 6, 3] if spur else [9, 5, 2]):
        # A parabolic upper envelope gives each tree a round cap and
        # asymmetric boundaries where it meets a taller neighbour.
        seeds = np.full(shape, -100, dtype='f')
        points = int(h*w/(1.52*radius**2))
        seeds[rng.integers(h, size=points), rng.integers(w, size=points)] = (
            rng.uniform(.47, 1.18, points)*radius)
        curve = -np.arange(-radius, radius+1, dtype='f')**2/radius
        for line in (curve[None,:], curve[:,None]):
            seeds = ndi.grey_dilation(seeds, structure=line)
        depth += np.maximum(0, seeds)
    return depth


def finish(which, ridge, sun, x, rib, fissure, exposure, forest, stone,
           ambient, key, fog, cloud_cover):
    """Bake the fine relief and canopy lighting in elevation space."""
    spur = which >= 2
    rng = np.random.default_rng(591330+which)
    height = WOOD if spur else WALL
    row, col = np.indices((height, WIDTH), dtype='f')
    coords = (row*((H-1)/(height-1)), col*((W-1)/(WIDTH-1)))

    def expand(a):
        if a.ndim == 3:
            return np.stack([expand(channel) for channel in a.transpose(2,0,1)], axis=-1)
        return ndi.map_coordinates(a.astype('f'), coords, order=1)

    def noise(sx, sy, u=col, v=row):
        grid = rng.standard_normal((int(height/sy)+7, int(WIDTH/sx)+7), dtype='f')
        return ndi.map_coordinates(grid, [v/sy+3,u/sx+3], mode='reflect', order=1)

    # Jointed lava flows break along vertical ribs and thinner, dipping
    # bedding planes. The light is raking across the wall from the bay.
    if not spur:
        chip = noise(1.25, 1.25)
        fault = expand(x)*2 + 3.2*noise(17, 26) + .98*noise(4, 8) + .43*chip
        bed = row + sun*.103*col + 7*expand(rib) + 2.4*noise(15, 5) + .52*chip
        seam = noise(7, 45, fault, row)
        joint = noise(2.4, 18, fault, row)
        shelf = noise(15, 2.8, col, bed)
        cracks = ramp(.31, .035, abs(seam + .21*joint))
        # Breaks in the larger buttresses cast shadows on the smaller
        # stones. Sample along the solar direction in texture space.
        flutes = abs(noise(13, 37, fault, bed) + .28*joint)
        rock = (1.42*seam + .75*joint + .36*shelf - .91*cracks + .31*chip
                - 3.2*flutes + .62*noise(4, 6, fault, bed))
        dy, dx = np.gradient(rock)
        chisel = (-sun*dx + .67*dy) / np.sqrt(1 + dx*dx + dy*dy)
        horizon = np.zeros_like(rock)
        for k in (2, 4, 7, 11, 18):
            ahead = ndi.shift(rock, (round(k*.57), -sun*k), order=0, mode='nearest')
            horizon = np.maximum(horizon, (ahead-rock)/k)
        recess = ramp(.31, 1.36, horizon)
        basalt = expand(stone)
        value = 1.14 + .44*chisel + .13*seam - .26*cracks + .05*shelf - .39*recess
        basalt *= np.clip(value, .28, 1.78)[...,None]
    else:
        basalt = expand(stone)

    crowns = crown_depth(rng, row.shape, spur)
    speck = noise(1,1)
    clump = noise(2.4,2.)
    relief = crowns + .68*clump + .31*speck
    dy, dx = np.gradient(relief)
    face = (.8 - .74*sun*dx + .81*dy) / np.sqrt(1 + dx*dx + dy*dy)
    shade = np.zeros_like(row)
    for k in (1, 2, 4, 7, 11):
        towards_sun = ndi.shift(relief, (k, -sun*k), order=0, mode='nearest')
        shade = np.maximum(shade, (towards_sun-relief)/k)
    crown_light = ramp(-.39, 1.15, face) * ramp(1.48, .24, shade)
    canopy = expand(forest)
    canopy *= np.clip(.68 + .67*crown_light + .11*speck + .12*clump, .34, 1.66)[...,None]
    canopy += crown_light[...,None]**3 * np.array([24, 21, 3],dtype='f')
    bare = expand(exposure)
    if not spur:
        ledges = expand(fissure)*.13 + .09*joint - .04*relief
        bare = ramp(.17, .67, bare + ledges + .12)
    surface = mix(canopy, basalt, bare)
    light = surface*(expand(ambient) + expand(key)) + np.array([6,16,24],dtype='f')
    light = mix(light, np.array([122,179,203],dtype='f'), expand(fog))
    if not spur:
        light = mix(light, np.array([211,231,242],dtype='f'), expand(cloud_cover))

    # Fill unused sky with the last valid colour for filtered silhouette
    # edges. Keep a little extra around the sampled mesh's crest.
    crest = np.interp(coords[1][0], np.arange(W), ridge)
    limit = ((1-(crest+.055)/HEADROOM)*(height-1)).clip(0,height-1).astype(int)
    light = light[np.maximum(limit,np.arange(height)[:,None]),np.arange(WIDTH)]
    return np.uint8(np.clip(light,0,255))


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
    land = (1.-v)*HEADROOM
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
    ambient = (.58+.42*occlusion)[...,None]*np.array([.50,.65,.76])
    key = direct[...,None]*np.array([1.01,.79,.53])
    cloud_cover = None
    # Humidity settles in the gap between the foothills and the summit.
    fog = .10+.43*ramp(.68,.04,land) if not spur else .055+.15*ramp(.59,.02,land)
    if not spur:
        # Fragments of cloud hang where the slopes meet the warm air
        # over the lagoon. Wisps follow the saddle, clear of the peak.
        cloud = field(86,19,col,y) + .64*field(36,9,col,y)+.29*field(7,4,col,y)
        distance = (land-.415-.064*np.sin(10.*u))/.123
        veil = ramp(-.36,1.8,cloud-distance**2)
        cloud_cover = veil*.39

    light = finish(which, ridge, sun, x, rib, fissure, exposure, forest, stone,
                   ambient, key, fog, cloud_cover)

    land = ridge*(1.-v)
    coordinates = [(1.-land/HEADROOM)*(H-1),col]
    def drape(data):
        return ndi.map_coordinates(data,coordinates,order=1,mode='nearest')
    z = drape(z)
    cols,rows=SAMPLES
    coords=np.meshgrid(np.linspace(0,W-1,cols),np.linspace(0,H-1,rows))
    def sample(data):
        return ndi.map_coordinates(data,coords[::-1],order=1)
    h = sample(land)
    h[:,[0,-1]]=0
    data = np.stack((h,sample(z)),axis=-1).astype('<f4')
    assert np.isfinite(data).all() and np.isfinite(light).all()
    return light,data


if __name__ == '__main__':
    tiles = [terrain(i) for i in range(len(CRESTS))]
    Image.fromarray(np.vstack([t[0] for t in tiles])).save(ROOT/'ridges.png')
    np.stack([t[1] for t in tiles]).tofile(ROOT/'tests/ridges.bin')
