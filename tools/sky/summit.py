"""Bake the original Skybreak panorama. Run with Python, NumPy, SciPy and Pillow."""
import sys
from pathlib import Path
import numpy as np
from scipy.ndimage import map_coordinates, gaussian_filter
from PIL import Image

tiger = "--tiger" in sys.argv
rng = np.random.default_rng(52793 if tiger else 35872)
W, H = 4096, 1024 if tiger else 1536
theta = np.arange(W, dtype='f') * (2*np.pi / W)
sun = -2.104 if tiger else -0.88
x = np.cos(theta - sun)
z = np.sin(theta - sun)
height = 1.07 if tiger else 1.5
top = .811 if tiger else .75
slope = (top - np.arange(H, dtype='f') * height / H)[:, None]
def mix(a, b, t):
    return a + (b - a) * t
def sat(a):
    return np.clip(a,0,1)
def noise(h, w, sy, sx, octaves, gain=.56, ridge=False):
    yy, xx = np.mgrid[:h,:w].astype('f')
    out = np.zeros_like(yy)
    for i in range(octaves):
        gh, gw = min(h, int(sy*2**i)), min(w, int(sx*2**i))
        src = rng.standard_normal((gh,gw),dtype='f')
        f = map_coordinates(src, (yy * (gh/h), xx * (gw/w)), order=1, mode='grid-wrap')
        if ridge: f = .6 - np.abs(f)
        out += f * gain**i
    return out

sky = np.zeros((H,W,3),dtype='f')
blue = np.array([21.,86.,148.])
gold = np.array([255.,175.,87.])
glare = np.sqrt((slope-(.892 if tiger else .125))**2 + (1.-x)*1.75)
cloud = noise(H,W,24,7,9)
wisp = noise(H,W,54,10,7)
fog = np.exp(-np.maximum(slope,0)*4.6)
silk = sat((cloud+.4*wisp-1.10)*1.32)*sat((slope-.015)*3)*.65
for k in range(3):
    channel = mix(blue[k],(220,229,234)[k],fog)
    channel = mix(channel,(255,207,151)[k],.93*np.exp(-glare*3.35))
    channel = mix(channel,(252,244,227)[k],silk)
    sky[:,:,k] = channel
# March down each ridge from the back to the near face. Interpolate the
# illuminated rock and snow vertically to avoid contour bands at the horizon.
columns = np.arange(W)
for layer in range(4):
    R = 650
    t = np.linspace(0,1,R,dtype='f')[:,None]
    mass = noise(R,W,3,6+layer,7,.47)
    folded = noise(R,W,5,16,8,.549,True)
    seam = noise(R,W,21,98,6,.68,True)
    strata = noise(R,W,66,8,5,.65)
    a = [.102,.127,.144,.181][layer]
    profile = (1-abs(t-.37)*1.85)
    y = a*(.78*mass+.58*folded+.032*seam+.014*strata)*.53
    y += profile*.257 - .115 - layer*.039
    y *= (.9-.44*np.exp(-8*(1-x)))
    y -= .25*(t-.44)**2 + .23*t**5
    # valley and sun gaps
    y -= (.032+layer*.024)*np.cos(3*theta+layer*.47)
    y -= .095*np.exp(-8*(1-x))
    y = (y*.55 - .036) - .04*layer/3
    if tiger:
        # Tall massifs behind two lower, wooded spurs. Glacial cirques
        # and projecting ridges are oriented along the down-valley fall line.
        skirt = np.maximum(0.,1.-abs(t-.37)*1.71)
        peaks = .5+.5*np.cos(13*theta+layer*2.7+.61*np.sin(theta*6))
        spur = noise(R,W,3,44,7,.524,True)
        y = (.065*mass+.08*folded+.036*spur+.008*seam+.006*strata)
        y += [.24,.261,.147,.089][layer]+skirt*(.226+.145*peaks)
        y -= [.15,.204,.272,.357][layer]+.77*t**3
        y -= .115*np.sin(4*theta+layer*.42)
        y = y*.83-.031
    y = gaussian_filter(y,.54)
    gy,gx = np.gradient(gaussian_filter(y,.54))
    nx,nz = -gx*W/(2*np.pi), -gy*R/.52
    upward = 1./np.sqrt(1+nx*nx+nz*nz)
    sunward = (-z*nx - x*nz + .235)*upward
    lit = sat(sunward*1.35)
    # Shadows cast by adjacent spurs.
    shadow = np.zeros_like(y)
    for d in (4,10,21,44,74):
        other = map_coordinates(y, (np.arange(R)[:,None]-d*x,np.broadcast_to(columns-d*z,(R,W))), mode='grid-wrap',order=1)
        shadow = np.maximum(shadow,sat((other-y-d*.00049)*58))
    lit *= 1-.86*shadow
    snow = sat((upward*.67+.11*folded + .045*strata + 3.7*y-.72+(.148-.049*layer))*6.2)
    haze = sat((.57-.127*layer)+sat((.023-y)*5.5)*.57+.29*np.exp(-glare[600]*3.))
    if tiger:
        snow=sat((.38*upward+.053*folded+.041*strata+1.57*y-.569)*8.71)
        haze=sat(.355-.086*layer+sat((.29-y)*3.)*.419+.142*np.exp(-glare[448]*3.))
    rgb = np.empty((R,W,3),dtype='f')
    for k in range(3):
        rock = (14,32,55)[k]+upward*18 + (163,106,65)[k]*lit + seam*7 + strata*4
        ice = (120,162,200)[k]+(173,98,48)[k]*lit + upward*30
        if tiger:
            pine=(16,49,47)[k]+lit*(89,86,47)[k]+seam*13.+strata*5.
            rock=mix(rock,pine,sat((.218-y+upward*.045)*9))
            ice=(94,132,174)[k]+lit*(147,109,66)[k]+upward*15.
        rgb[:,:,k] = mix(mix(rock,ice,snow), (200,216,232)[k],haze)
    v = (top-y)*H/height
    for j in range(R-1):
        lo = np.ceil(v[j]).astype(int)
        hi = np.ceil(v[j+1]).astype(int)
        for step in range(max(0,(hi-lo).max())):
            py = lo+step
            col = columns[(py<hi)&(py>=0)&(py<H)]
            if len(col):
                f = ((py[col]-v[j,col])/(v[j+1,col]-v[j,col]))[:,None]
                sky[py[col],col] = mix(rgb[j,col],rgb[j+1,col],f)
# Sunlit cloud inversion below the rock line.
banks = noise(H,W,38,12,8,.68)
base = gaussian_filter(banks, (6,3))
body = sat((-slope+(.077 if tiger else -.075)+base*.038+banks*.013)*10.5)
scatter = sat(.46+base*.29+np.gradient(gaussian_filter(banks,2),axis=0)*1.85+.085*wisp)
for k in range(3):
    high = mix((72,119,164)[k],(253,239,218)[k],scatter)
    sky[:,:,k] = mix(sky[:,:,k],high,body)
    sky[:,:,k] += rng.standard_normal((H,W),dtype="f")*1.7 + (114,68,31)[k]*np.exp(-glare*5.7)+(230,226,194)[k]*np.exp(-(glare/.027)**2)
path = Path(__file__).resolve().parents[2] / ("venues/himalaya.jpg" if tiger else "summit.jpg")
Image.fromarray(np.clip(sky,0,255).astype('uint8')).save(path,quality=95,subsampling=0)
