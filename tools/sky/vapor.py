"""Bake sixteen original lit smoke sprites for the summit's single particle batch."""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import map_coordinates, gaussian_filter

size = 128
atlas = np.zeros((size*4, size*4, 4), dtype=np.uint8)
rng = np.random.default_rng(945)
z, y, x = np.mgrid[-1:1:32j, -1:1:128j, -1:1:128j].astype(np.float32)
for index in range(16):
    noise = np.zeros_like(z)
    for freq in [4, 8, 16, 32, 64]:
        lattice = rng.normal(size=(freq,)*3).astype(np.float32)
        noise += map_coordinates(lattice, np.stack((z,y,x))*freq*.49, order=1, mode='wrap')*(4/freq)**.72
    rad = np.sqrt(x*x+y*y+z*z)
    density = np.clip(.7-rad+.34*noise, 0, .63) * np.clip((1-rad)*6,0,1)
    # Integrate sunlight from above and front, then composite front to back.
    density = gaussian_filter(density, (.39,.45,.45))
    light = np.exp(-.097*np.cumsum(density,axis=1)-.18*np.cumsum(density,axis=0))
    trans = np.exp(-.32*np.cumsum(density,axis=0))
    a = 1-trans[-1]
    lum = .43+.57*np.sum(light*trans*density*.32,axis=0)/np.maximum(.001,a)
    i,j = divmod(index,4)
    dst = atlas[size*i:size*(i+1),size*j:size*(j+1)]
    dst[:,:,:3] = np.clip(lum[:,:,None]*255,0,255)
    dst[:,:,3] = a*255
Image.fromarray(atlas).save(Path(__file__).resolve().parents[2]/'vapor.png')
