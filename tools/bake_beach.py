"""Generate tileable sea/sand noise, shore ambience and an original phone ringtone."""
from pathlib import Path
import wave
import numpy as np
from PIL import Image
from scipy import ndimage, signal

root = Path(__file__).resolve().parents[1]
rng = np.random.default_rng(8149)
n = 512
grid = np.indices((n, n)) / n
noise = []
for k in (4, 8, 16, 32, 64, 128, 256):
    noise.append(ndimage.map_coordinates(rng.normal(size=(k, k)), grid*k, mode="grid-wrap"))
texture = np.stack([sum(o*.59**i for i, o in enumerate(noise)),
                    sum(o*.67**i for i, o in enumerate(noise[3:])), rng.normal(size=(n, n))], axis=-1)
Image.fromarray(np.clip(128 + texture*39, 0, 255).astype('uint8')).save(root/'tide.png')

rate = 24000
def write(name, x):
    with wave.open(str(root/(name+'.wav')), 'wb') as f:
        f.setparams((1, 2, rate, 0, 'NONE', ''))
        f.writeframes((x*(28500/max(abs(x)))).astype('<i2').tobytes())

t = np.arange(12*rate)/rate
def band(a, b):
    x = signal.sosfilt(signal.butter(2,[a,b],fs=rate,btype='bandpass',output='sos'),rng.normal(size=len(t)))
    return x/np.std(x)

wash = .5+.5*np.cos(t*np.pi*.5+.35*np.sin(t*np.pi/3))
surf = band(51, 330)*(.55+.55*wash)+band(330, 1650)*(.23+.65*wash**2)
surf += band(2200, 7740)*(.08+.27*np.roll(wash, 12770)**3)
for start in (2.31, 2.67, 8.15):
    u = np.maximum(0,t-start)
    surf += .18*np.sin(2*np.pi*(1700*u + 65*np.sin(10*u)))*np.sin(np.clip(u*9,0,np.pi))**2
fade = np.linspace(0, 1, rate)
surf[:rate] = surf[-rate:]*(1-fade)+surf[:rate]*fade
write('lagoon', surf[:-rate])
t = np.arange(int(rate*1.55))/rate
ring = np.zeros_like(t)
for i, hz in enumerate((784,1175,1568,988,784,1175,1568,1976)):
    u = np.maximum(0, t-i*.132-(.155 if i>=4 else 0))
    ph = 2*np.pi*hz*u
    ring += (1-np.exp(-420*u))*np.exp(-11*u)*(np.sin(ph)+.28*np.sin(2.01*ph)+.1*np.sin(3*ph))
    ring += .12*np.sin(2*np.pi*146*u)*np.exp(-22*u)
write('summons', ring)
