"""Bake the beach cloud strip and fibre textures. Terrain lives in bake_ridges.py."""
from pathlib import Path
import subprocess
import tempfile

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

ROOT = Path(__file__).resolve().parents[1]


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
