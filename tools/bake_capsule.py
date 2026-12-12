"""Original 3.35-second mechanical spool, latch, and glass chord for the reveal."""
from pathlib import Path
import wave
import numpy as np
from scipy import signal

rate = 32000
t = np.arange(int(rate * 3.35)) / rate
tau = np.pi * 2
rng = np.random.default_rng(1284)


def air(low, high):
    sos = signal.butter(2, (low, high), btype='bandpass', fs=rate, output='sos')
    return signal.sosfilt(sos, rng.normal(size=t.size))


def envelope(offset, attack, decay):
    age = np.maximum(0., t - offset)
    return (1 - np.exp(-age / attack)) * np.exp(-age / decay)


# Ratchet accelerates and brakes with the spinning outer shell.
turn = np.clip(t / 1.43, 0, 1)
spin = turn**2 * (3 - 2*turn)
pressure = np.sin(np.pi * turn)**2
sound = (.24*np.sin(tau*(110*t + 149*spin)) + .29*air(115, 570)) * pressure
teeth = np.maximum(0., np.sin(tau*spin*24))**7
sound += teeth * pressure * (.32*air(1600, 6500) + .11*np.sin(tau*733*t))
for i, hz in enumerate((293.66, 369.99, 440., 554.37)):
    age = t - .27 - i*.285
    sound += .21*envelope(t[0]-age[0], .005, .25)*np.sin(tau*age*hz + .61*np.sin(tau*hz*2.01*age))

u = np.maximum(t-1.46, 0.)
sound += .87*envelope(1.46, .003, .26)*np.sin(tau*(69*u - 5.2*np.exp(-41*u)))
sound += .78*envelope(1.46, .018, .22)*air(600,6800)
for i, hz in enumerate((146.83, 293.66, 440., 587.33, 739.99, 880., 1108.73, 1174.66)):
    age = t - 1.51 - .073*i
    tone = np.sin(tau*hz*age) + .32*np.sin(tau*hz*1.003*age)
    glass = np.sin(tau*hz*3.018*age)*np.exp(-np.maximum(age,0.)*12)
    sound += envelope(1.51+.073*i, .006, .58) * (.31-.021*i)*(tone+.51*glass)
for delay in (.114,.19,.273):
    n = round(delay*rate)
    sound[n:] += .13*sound[:-n]
sound = np.tanh(sound*1.25)*np.clip((3.35-t)/.33,0.,1.)
with wave.open(str(Path(__file__).resolve().parents[1]/'capsule.wav'), 'wb') as f:
    f.setparams((1,2,rate,0,'NONE',''))
    f.writeframes((sound*30000).astype('<i2').tobytes())
