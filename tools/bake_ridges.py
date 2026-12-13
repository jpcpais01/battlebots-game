"""Generate two volcanic watersheds and their sunlight map, entirely offline.
Run from the root, followed by godot --headless -s tests/bake_cliffs.gd.
"""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
from scipy.interpolate import PchipInterpolator

ROOT = Path(__file__).resolve().parents[1]
W, H = 1024, 512
SAMPLES = (129, 25)
# The caldera rim and its saddle, expressed as fractions of the island span.
CRESTS = [
    [(0,0),(.07,.08),(.12,.2),(.2,.315),(.29,.64),(.32,.68),(.365,.495),
     (.41,.62),(.462,.918),(.49,1),(.511,.963),(.53,.73),(.556,.72),(.587,.813),
     (.63,.52),(.71,.34),(.765,.24),(.81,.248),(.87,.111),(.94,.064),(1,0)],
    [(0,0),(.07,.061),(.19,.185),(.27,.406),(.36,.49),(.43,.441),
     (.53,.69),(.57,.782),(.61,.721),(.651,.994),(.67,.927),(.73,.61),(.76,.625),
     (.81,.392),(.9,.141),(.975,.021),(1,0)]]


def ramp(lo, hi, x):
    t = np.clip((x-lo)/(hi-lo),0,1)
    return t*t*(3-2*t)


def mix(a, b, weight):
    return a+(b-a)*weight[...,None]


def terrain(which):
    rng = np.random.default_rng(71981+which)
    row,col = np.indices((H,W),dtype='f')
    u,v = col/(W-1),row/(H-1)

    def field(dx,dy,coordinate=col):
        grid = rng.standard_normal((int(H/dy)+6,int(W/dx)+7)).astype('f')
        return ndi.map_coordinates(grid, [row/dy+2, coordinate/dx+3], mode='reflect')

    # Spurlines fan out from the summit. Deflect the drainage lines at
    # several scales to form branches instead of a repeating rib pattern.
    q = col+(512-col)*v*.29+field(99,186)*19*v+field(48,81)*5+field(14,32)*1.9
    crest = PchipInterpolator(*zip(*CRESTS[which]))(np.clip(q/W,0,1)).astype('f')
    gullies = field(54,245,q)*.68+field(25,145,q)*.36+field(11,63,q)*.16
    rough = field(13,57,q)*.56+field(6,23,q)*.28+field(3,10,q)*.15
    rock = field(2,7,q)*.51+field(6,4,q)*.28+field(19,3)*.29
    # The outer rows go down to sea level along a winding coastal apron.
    shore = np.sin(u*np.pi).clip(0,1)**.7
    z = (.25+.75*shore)*(v-.39) + field(99,500)*.054
    z += field(44,280)*.023
    z = ndi.gaussian_filter(z, (5,8))*.51
    valley = ramp(.005,.46,v)*ramp(1.,.51,v)
    land = crest*(1-v)**1.89
    land *= 1+.028*rough+.027*rock
    land += valley*shore*(.086*gullies+.032*rough)
    land += (.019*field(54,48)+.0065*field(12,21))*np.sin(np.pi*v)
    land *= ramp(0,.14,u)*ramp(1,.86,u)
    land = np.maximum(land,.054*shore*(1-v))
    apron = (.023+.007*field(32,136)+.004*field(9,43))*shore
    land = (.5*(land+apron+np.sqrt(.0011+(land-apron)**2)))*ramp(1,.84,v)
    land += .011*shore*ramp(.992,.974,v)
    land *= ramp(0,.037,u)*ramp(1,.963,u)
    land[-1,:] = 0

    # Differentiate in world space, including the curvature of the shoreline.
    # A short path over the height field finds peaks between each cell and sun.
    height = land*W*.224
    def normal(scale):
        g = ndi.gaussian_filter(height,scale)
        gy,gx = np.gradient(g)
        zy,zx = np.gradient(z*W)
        dz = gy/np.maximum(.17,zy)
        dx = gx-dz*zx
        up = 1/np.sqrt(1+dx*dx+dz*dz)
        return -dx*up,up,-dz*up

    sun = 1 if not which else -1
    nx,ny,nz = normal(4.5)
    fx,fy,fz = normal(1.3)
    direct = (.82*sun*nx+.551*ny-.15*nz)*.58+(.82*sun*fx+.551*fy-.15*fz)*.42
    shadow = np.zeros_like(v)
    for k in (6,11,19,32,55,92,144,211,301,407):
        dz = np.roll(z,k*-sun,axis=1)-z
        obstacle = ndi.map_coordinates(height,[row-(dz*W+.19*k), col+k*sun],
                                        order=1, mode='constant')
        shadow = np.maximum(shadow,(obstacle-height)/k)
    sunlit = ramp(-.16,.97,direct)*ramp(1.15,.42,shadow)
    occlusion = ramp(11,-8,ndi.gaussian_filter(height,19)-height)
    ambient = (.44+.48*occlusion+.08*ny)
    # Smaller canopy clumps below the exposed rim. Shadow colours lean
    # towards the ocean. Sun-facing slopes take a warm, dry yellow-green.
    leaves = field(3,3)*.59+field(1.2,1.3)*.36+field(10,9)*.36
    variation = .48*field(34,31)+leaves*.32+.36*field(86,78)
    forest = mix(np.array([21,57,51]),np.array([94,129,54]),ramp(-1.6,1.29,variation))
    cliff = mix(np.array([45,43,51]),np.array([156,134,115]),ramp(-1.5,1.5,rock+rough))
    # Walls facing the lagoon expose long shelves of basalt at
    # altitude. Woody vegetation gathers inside sheltered folds.
    fracture = field(9,83,q)*.06+field(2,26,q)*.03 + rough*.046
    exposure = ramp(.84,.49,ny+fracture+.053*rock)*ramp(.15,.55,land)
    exposure = np.maximum(exposure,.54*ramp(.69,.98,land))
    surface = mix(forest,cliff,exposure)
    ambient_color = np.array([.48,.69,.88])*ambient[...,None]+np.array([.026,.082,.177])
    key = sunlit[...,None]*np.array([1.54,1.06,.51])
    light = surface*(ambient_color+key)+np.array([9.,20.,30.])
    # Canopy occlusion and light on individual crowns.
    canopy = field(4.5,6.1)*.52+field(2,3)*.27+leaves*.29
    crown_light = np.roll(canopy,-sun*2,axis=1)-canopy
    light *= (1+.168*leaves+.081*rock+.15*canopy-.148*crown_light)[...,None]
    light *= (1+.21*sunlit)[...,None]
    light += ramp(.26,.9,land)[...,None]*np.array([14,12,16])
    # Narrow band of beach and pale wet sand at the water's edge.
    light = mix(light,np.array([235.,212.,155.]),ramp(.972,.985,v+.004*leaves))
    # A little sky light in recessed valleys to lift the darkest cuts.
    light = mix(light,np.array([90.,144.,173.]),.11*ramp(.35,.03,land))

    # The same parameters drive UV and position on the device. Retain
    # extra samples near the crest and at the break in the beach slope.
    cols,rows=SAMPLES
    coords=np.meshgrid(np.linspace(0,W-1,cols),np.r_[np.linspace(0,.935,rows-2),.974,1.]*(H-1))
    def sample(data):
        return ndi.map_coordinates(ndi.gaussian_filter(data,(2.3,1.85)),coords[::-1],order=1)
    h = sample(land)
    h[0] = np.maximum(h[0],sample(ndi.maximum_filter(land,(3,6)))[0])
    h[-1] = 0
    h[:,[0,-1]]=0
    data = np.stack((h,sample(z)),axis=-1).astype('<f4')
    return np.uint8(np.clip(light,0,255)),data


if __name__ == '__main__':
    tiles = [terrain(i) for i in range(2)]
    Image.fromarray(np.vstack([t[0] for t in tiles])).save(ROOT/'ridges.png')
    np.stack([t[1] for t in tiles]).tofile(ROOT/'tests/ridges.bin')
