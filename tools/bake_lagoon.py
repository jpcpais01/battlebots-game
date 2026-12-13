"""Original tropical cumulus, refracted light and ripples. Run offline only."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage as ndi

ROOT = Path(__file__).resolve().parents[1]
rng = np.random.default_rng(945887)


def field(shape, scale):
    step = np.maximum(2, np.rint(np.array(shape) / scale).astype(int))
    seed = rng.normal(size=step).astype('f')
    uv = np.indices(shape, dtype='f')
    uv *= (step / shape)[:, None, None]
    return ndi.map_coordinates(seed, uv, mode='grid-wrap')


def encode(name, *channels):
    pixels = np.clip(np.stack(channels, axis=-1)*255+.5, 0, 255).astype('uint8')
    Image.fromarray(pixels).save(ROOT/name)


def cloudbank():
    # A longitude strip. Stack ellipsoids on the same condensation level,
    # erode the contours, then shade the volume facing the afternoon sun.
    shape = (512, 3072)
    y, x = np.indices(shape, dtype='f')
    y = 511-y
    warp = sum(field(shape, s)*s**.77 for s in (68, 32, 16, 8, 4, 2))
    nx = x + .52*warp
    ny = y + .46*np.roll(warp, 231, axis=1)
    cover = np.zeros_like(y)
    light = np.zeros_like(y)
    # A gap around the sun and a high crown over the eastern headland.
    for cx, base, span, height in [(205,63,246,94),(675,70,226,149),(1090,48,176,77),
                                   (1460,31,116,38),(1830,57,330,182),(2380,82,285,150),
                                   (2800,52,209,111)]:
        for i in range(72):
            t = rng.uniform(-1,1)
            r = height*rng.uniform(.09,.43)*(1-.52*abs(t))
            px = cx + span*t
            py = base + (height-r)*(1-t*t)**2*rng.uniform(.13,1.)
            area = np.s_[max(0,int(510-py-r-40)):min(512,int(512-py+r+40)),
                         max(0,int(px-1.6*r-44)):min(3072,int(px+1.6*r+44))]
            u = (nx[area]-px)/(r*1.45)
            v = (ny[area]-py)/r
            z = 1-u*u-v*v
            density = np.clip(z*r*.09, 0, 1)*np.clip((ny[area]-base+16)/24,0,1)
            lighting = .46+.29*v+.19*u*np.sign(1250-cx)+.26*(ny[area]-base)/height
            lighting += .18*np.exp(-np.abs(z)*4) + warp[area]*.004
            light[area] += (lighting-light[area])*density
            cover[area] += (1-cover[area])*density
    high = field(shape, (29, 185))+.47*field(shape,(8,80))+.22*field(shape,(3,37))
    encode("cumulus.png", cover, light, .44+.14*high)


def lagoon():
    shape = (512,512)
    # The first two channels are surface slopes, the third is irradiance.
    waves = sum(field(shape,(s, s*1.7))*s**.77 for s in (44,24,13,7,4))
    sy,sx = [ndi.gaussian_filter(waves,1.05,order=o,mode='wrap') for o in [(1,0),(0,1)]]
    yy,xx=np.indices((1536,1536),dtype='f')/3.
    water = field(shape,35)+.5*field(shape,17)
    coords=[]
    for axis,order in [(yy,(1,0)),(xx,(0,1))]:
        slope=ndi.gaussian_filter(water,3.,order=order,mode='wrap')
        pos=axis+ndi.map_coordinates(slope,[yy,xx],order=1,mode='grid-wrap')*102
        coords.append(np.rint(pos).astype(int)%512)
    light=np.bincount((coords[0]*512+coords[1]).ravel(),minlength=512**2).reshape(shape)
    caustic=ndi.gaussian_filter(light.astype('f'),.89,mode='wrap')
    encode('ripples.png',.5+.18*sx/sx.std(),.5+.18*sy/sy.std(),caustic/30)


def shade():
    # Fronds projected across a four metre patch of sand.
    mask=Image.new("L",(1024,1024))
    draw=ImageDraw.Draw(mask)
    for start in [np.array([32,100]),np.array([900,-25]),np.array([1088,630])]:
        for a in range(13):
            r=a*2.4
            d=np.array([np.cos(r),np.sin(r)])
            cross=np.array([-d[1],d[0]])
            length=rng.uniform(225,523)
            def root(t):
                return start + length*t*(d+cross*t*.18)
            draw.line([tuple(root(t)) for t in np.linspace(0,1,24)],202,5)
            for t in np.linspace(.035,.97,37):
                for side in (-1,1):
                    end=root(t)+length*(.035+.16*np.sin(t*np.pi))*(cross*side+d*rng.uniform(.44,1.22))
                    draw.polygon([tuple(root(t-.02)),tuple(root(t+.025)),tuple(end),tuple(.8*end+.2*root(t-.024))],230)
    mask.filter(ImageFilter.GaussianBlur(4)).resize((512,512)).save(ROOT/'fronds.png')


def reflections():
    # Same folded direction coordinates and HDR encoding as the robot shader.
    y,x=(np.indices((384,384),dtype='f')+.5)/192-1
    h=1-np.abs(x)-np.abs(y)
    x,z=np.where(h<0,(1-np.abs(y))*np.sign(x),x), np.where(h<0,(1-np.abs(x))*np.sign(y),y)
    d=np.stack([x,h,z],axis=-1)
    d/=np.linalg.norm(d,axis=2,keepdims=True)
    x,h,z=d.transpose(2,0,1)
    t=np.clip(h*1.6,0.,1.)[...,None]
    light=np.array([1.66,1.94,1.96])*(1-t)+np.array([.14,.47,1.13])*t
    sky=np.array(Image.open(ROOT/'cumulus.png'))[:,:,0]/255.
    u=np.arctan2(x,-z)/np.pi+.5
    a=ndi.map_coordinates(sky,[(1.-np.clip(h*1.94,0,1))*511,u*3072],order=1,mode='grid-wrap')
    light+=a[...,None]*.78
    light+=np.maximum(0,d@np.array([-.294,.149,-.944]))[...,None]**68*np.array([6.7,5.2,3.8])
    water=(h<.014)&(h>-.18)
    light[water]=np.array([.03,.86,.97])
    light[h<=-.18]=np.array([.68,.46,.27])
    shade=np.array(Image.open(ROOT/'fronds.png'))/255.
    mask=ndi.map_coordinates(shade,[(z+.99)*256,(x+1)*256],order=1,mode='reflect')
    light*=1-.87*mask[...,None]
    light[(abs(x)>.72)&(h<.32)&(h>-.12)]*=.075
    encode('sunroom.png',*np.sqrt(light/8.).transpose(2,0,1))


if __name__ == '__main__':
    cloudbank()
    lagoon()
    shade()
    reflections()
