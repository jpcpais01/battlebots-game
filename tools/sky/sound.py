"""Generate the three original Skybreak effects. No source recordings."""
from pathlib import Path
import wave
import numpy as np
from scipy.signal import butter, sosfilt

rate = 32000
rng = np.random.default_rng(815)

def air(lo, hi):
    data = rng.standard_normal(len(t))
    noise = sosfilt(butter(3,[lo,hi],fs=rate,btype='bandpass',output='sos'),data)
    return noise / np.std(noise)

def tone(f):
    return np.sin(np.cumsum(f)*np.pi*2/rate)

def save(name, y):
    envelope = np.minimum(1,t/.005)*np.minimum(1,(t[-1]-t)/.055)
    signal = np.tanh(.51*y)*envelope
    path = Path(__file__).resolve().parents[2] / (name+'.wav')
    with wave.open(str(path),'wb') as f:
        f.setparams((1,2,rate,0,'NONE','NONE'))
        f.writeframes((signal*28900).astype('<i2').tobytes())

t = np.arange(int(rate*1.41))/rate
spool = 1 - np.exp(-10*t)
turbine = tone(264+476*spool-242*t)+.43*tone(543+928*spool-481*t)
flare = np.maximum(0,t-.127)
blast = (.67*air(55,210)+.31*air(320,1350)+.17*air(1800,6800))*(1+.11*np.sin(t*84))
save('kestrel',.22*turbine*spool*np.exp(-1.5*t) + blast*(1-np.exp(-132*flare))*np.exp(-2.41*flare) +
     .82*tone(51+153*np.exp(-24*flare))*np.exp(-6*flare)*(t>.127))

t = np.arange(int(rate*.72))/rate
spark = .74*air(470,3200)*np.exp(-48*t)
tail = (.55*air(95,530)+.31*air(1900,4600)+.19*tone(850+570*np.exp(-9*t)-665*t))
save('comet',spark+.94*tone(67+244*np.exp(-42*t))*np.exp(-13*t)+tail*np.exp(-4.3*t))

t = np.arange(int(rate*.55))/rate
gust = (.6*air(80,480)+.23*air(660,1550)+.14*air(6200,9600))
save('mirage',gust*np.exp(-((t-.155)/.13)**2)+.55*tone(233+146*np.cos(t*10))*np.exp(-6*t)+
     .44*air(360,1190)*np.exp(-abs(t-.346)*38))

# Air compression giving way to turbulent wake as the wings fold.
t = np.arange(int(rate*.79))/rate
whoosh = .41*air(86,480)+.31*air(540,2100)+.16*air(4000,7400)
curve = np.exp(-((t-.45)/.22)**2)
save('skydive',whoosh*curve+.29*tone(740-597*t+.39*curve)*curve+
     .63*tone(45+145*curve)*np.exp(-abs(t-.49)*12))

# Short pressure crack, tuned deck panel and a low, diffuse rolling tail.
t = np.arange(int(rate*1.16))/rate
rumble = .9*air(42,160)+.38*air(160,520)
crack = .73*air(1000,6200)*np.exp(-22*t)+.47*air(600,2800)*np.exp(-6*t)
save('skyburst',rumble*np.exp(-4.3*t)+crack+1.11*tone(46+188*np.exp(-36*t))*np.exp(-8*t)
     +.22*tone(348+56*np.exp(-70*t))*np.exp(-10*t))
