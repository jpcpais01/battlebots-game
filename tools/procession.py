"""Render the entrance cue. Original synthesis at the camera cut tempo."""
from pathlib import Path
import wave
import numpy as np
from scipy.signal import butter, sosfilt

rate = 32000
rng = np.random.default_rng(59)
audio = np.zeros((round(8.32*rate),2))

def layer(start, end, pan, render):
    a, b = round(start*rate), round(end*rate)
    t = np.arange(b-a)/rate
    def noise(low, high):
        x = rng.normal(size=t.size)
        y = sosfilt(butter(3,[low, high],fs=rate,btype='bandpass',output='sos'),x)
        return y/y.std()
    def osc(f):
        return np.sin(np.cumsum(f+t*0.)*(2*np.pi/rate))
    y = render(t,osc,noise)*np.clip(t*400,0,1)*np.clip((t[-1]-t)*19,0,1)
    audio[a:b] += y[:,None]*np.sqrt([1.-pan,1.+pan])

for beat in range(15):
    s = beat*.53
    if beat < 12:
        for i in [0,1]:
            f = [55,55,82.407,65.406,55,55,98,82.407,110,130.81,164.81,146.83][beat]
            detune = 1.+(i-.5)*.009
            def brass(t,osc,n):
                v = f*detune*(1-.03*np.exp(-30*t)+.002*np.sin(29*t))
                env = (1.-np.exp(-21*t))*np.exp(-t*(2.5 if beat%4==0 else 6))
                return env*(.31*np.tanh(osc(v)+.52*osc(2*v)+.26*osc(v*3)+.19*osc(v*4))+.09*osc(v*6))
            layer(s,s+1.41,.63*(2*i-1),brass)
    if beat in [0,2,3,4,6,7,8,9,10,11,14]:
        def drum(t,osc,n):
            return (.71*osc(47+128*np.exp(-48*t))+.22*n(85,240))*np.exp(-7*t)+.13*n(450,4800)*np.exp(-41*t)
        layer(s,min(8.32,s+.8),0.,drum)
for j in range(2):
    s = j*2.12
    def wash(t,osc,n):
        return (.096*n(700,8400)+.16*n(100,480))*np.clip(t*10,0,1)*np.exp(-1.83*t)
    layer(s+.19,s+1.84,.44*(2*j-1),wash)
for cut in [2.12,4.24,6.53,8.29]:
    layer(cut-.78,cut,0.,lambda t,o,n: (.09*n(140,3100)+.09*o(95.+330*t*t))*t*t)
for dt,gain in [(.059,.16),(.124,.13),(.209,.11),(.298,.07),(.401,.052)]:
    delay=round(dt*rate)
    audio[delay:] += audio[:-delay,::-1]*gain
audio *= np.clip(np.arange(len(audio))[::-1,None]/(rate*.21),0,1)
with wave.open(str(Path(__file__).resolve().parents[1]/'procession.wav'),'wb') as out:
    out.setparams((2,2,rate,0,'NONE','NONE'))
    out.writeframes((np.tanh(.94*audio)*28400).astype('<i2').tobytes())
