"""Bake the beach swell normals, height and foam into one periodic texture."""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as ndi

N = 512
ROOT = Path(__file__).resolve().parents[1]
rng = np.random.default_rng(41125)
y, x = np.indices((N, N), dtype='f')


def noise(count):
    grid = rng.standard_normal((count, count))
    return ndi.map_coordinates(grid, (y*count/N, x*count/N), mode='grid-wrap')


def swell():
    # A directional wave spectrum. Reject the long DC terms and attenuate
    # capillary frequencies before sampling. The shorter wind chop is a
    # second, rotated sample of this same map at runtime.
    ky, kx = np.meshgrid(np.fft.fftfreq(N)*N, np.fft.rfftfreq(N)*N, indexing='ij')
    k2 = kx**2 + ky**2 + 1.e-5
    power = np.exp(-52/k2 - k2/2400) / k2**2.25
    power *= .075 + ((ky+.13*kx)**2/k2)**2
    z = np.fft.irfft2(np.fft.rfft2(rng.standard_normal(x.shape))*np.sqrt(power))
    z /= z.std()
    # Compress the windward face. Take derivatives after the warp so light
    # turns at the crest and breaks up in the trough.
    z = ndi.map_coordinates(z, (y + 2.8*z + 3.1*noise(7), x + 3.6*noise(6)), mode='grid-wrap')
    z = np.maximum(-2., z + .085*z*z)
    dy, dx = [ndi.gaussian_filter(z, 1.15, order=o, mode='wrap') for o in [(1,0),(0,1)]]
    return .5-.176*dx/dx.std(), .5-.176*dy/dy.std(), .5+.17*(z-z.mean())/z.std()


def froth():
    # Distorted cell boundaries at three sizes form aerated ribbons.
    # Combine them offline, avoiding neighbour searches in the shader.
    u = x + 12*noise(9) + 2.2*noise(38) + .57*noise(174)
    v = y + 11*noise(8) + 2.4*noise(36) + .63*noise(160)
    def rims(count):
        locations = rng.random((count,count,2))*.9+.05
        a, b = u*count/N, v*count/N
        i, j = np.floor(a).astype(int), np.floor(b).astype(int)
        one = np.full(x.shape, 4.)
        two = one.copy()
        for r in (-1,0,1):
            for c in (-1,0,1):
                jitter = locations[(j+r)%count, (i+c)%count]
                d = (a-i-c-jitter[...,0])**2 + (b-j-r-jitter[...,1])**2
                two = np.minimum(two, np.maximum(one, d))
                one = np.minimum(one, d)
        return np.exp(-10*(np.sqrt(two)-np.sqrt(one)))
    return (.43*rims(15) + .29*rims(39) + .23*rims(94)
            + .09*noise(11) + .069*noise(43) + .051*noise(180) + .18)


def sky_reflection():
    # The reflected sky is blurred by small unresolved ripples. Store its
    # already lit colour in a tiny lookup to avoid sampling the 3K sky
    # strip with incoherent coordinates across neighbouring fragments.
    clouds = Image.open(ROOT/'trade_winds.png').resize((384, 64), Image.Resampling.BOX)
    cover, light = np.asarray(clouds, dtype='f').transpose(2, 0, 1)[:2] / 255.
    elev = (63.5-np.arange(64)[:,None]) / (64.*2.28)
    a = np.clip(elev/.36,0,1)
    sky = np.array([.938,.989,1.]) - (a*a*(3-2*a))[...,None]*[.812,.469,.14]
    cotton = np.array([.49,.64,.76]) + .5*light[...,None]
    result = sky + (cotton-sky)*cover[...,None]
    Image.fromarray(np.clip(result*255+.5, 0, 255).astype('uint8')).save(ROOT/'sky_bounce.png')


if __name__ == '__main__':
    sky_reflection()
    data = np.stack((*swell(), froth()), axis=-1)
    assert np.isfinite(data).all()
    pixels = np.clip(data*255+.5, 0, 255).astype('uint8')
    Image.fromarray(pixels).save(ROOT/'surf.png')
