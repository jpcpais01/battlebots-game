"""Master original individual speech takes offline into the game's VOX1 bank.

Run with a folder containing a WAV or MP3 per commentary key. The game and
Android build only need the finished voice.bank. No network or credentials.
"""
import argparse
import json
from pathlib import Path
import struct
import subprocess

import numpy as np
from scipy import signal


ROOT = Path(__file__).resolve().parents[1]
SCRIPT = json.loads((ROOT / "tools/commentary.json").read_text())
RATE = 32000


def ffmpeg(args, data=None):
    return subprocess.run(
        ["ffmpeg", "-v", "error", "-threads", "1", *args, "-"],
        input=data, stdout=subprocess.PIPE, check=True
    ).stdout


def decode(path):
    pcm = ffmpeg(["-i", str(path), "-ac", "1", "-ar", str(RATE), "-f", "f32le"])
    x = np.frombuffer(pcm, "<f4").astype(float)
    # Trim only the outer silence. Preserve quiet consonants and breaths.
    env = signal.fftconvolve(x*x, np.ones(320)/320, mode="same")
    active = np.flatnonzero(env > np.max(env)*.00014)
    if not len(active):
        raise ValueError(f"Silent take {path}")
    return x[max(0, active[0]-960):active[-1]+2640]


def robot(x, key):
    # A low metallic double with a dry center for consonants and numbers.
    x = signal.resample_poly(x, 107, 100)
    n = np.arange(len(x))
    phase = n * (2*np.pi/RATE)
    metal = x * (.78 + .13*np.cos(phase*47))
    for delay, freq in ((.006, 1.33), (.012, 2.21), (.018, .89)):
        tap = n - RATE*(delay + .0007*np.sin(phase*freq))
        metal += .16*np.interp(tap, n, x, left=0.)
    # Follow the voice's energy in each frequency band with a synthetic
    # carrier. Leave a parallel human channel for the consonants.
    edges = np.geomspace(85, 9100, 27)
    fundamental = 91 + sum(key.encode()) % 9
    carrier = signal.sawtooth(phase*fundamental) + .55*signal.sawtooth(phase*(fundamental + 2.4))
    synth = np.zeros_like(x)
    envelope = signal.butter(2, 34, fs=RATE, output='sos')
    for lo, hi in zip(edges, edges[1:]):
        band = signal.butter(2, [lo, hi], btype='bandpass', fs=RATE, output='sos')
        drive = signal.sosfilt(band, carrier)
        level = signal.sosfilt(envelope, np.abs(signal.sosfilt(band, x)))
        synth += level*drive/(np.std(drive) + .005)
    metal = .54*metal + .58*synth*np.std(x)/max(.0001, np.std(synth))
    # Short rising servo sound at the mic switch.
    t = np.arange(int(.073*RATE))/RATE
    hz = (196, 220, 247)[sum(key.encode()) % 3]
    sweep = 2*np.pi*hz*(t + 8*t*t)
    cue = .07*(np.sin(sweep) + .42*np.sin(sweep*2))*np.hanning(len(t))
    return np.concatenate((cue, metal))


def master(x, key):
    role, text = SCRIPT[key]
    if role == "robot":
        x = robot(x, key)
    # Leave space for breaths and stress, especially on the analyst mic.
    goal = .45 + len(text.split()) * (.265 if role == "lead" else .306)
    limit = {"lead": 1.12, "analyst": 1.055, "robot": 1.13}[role]
    tempo = np.clip(len(x)/(RATE*goal), 1., limit)
    if key == "short":
        tempo = max(tempo, len(x)/(RATE*2.85))  # Fit the 3.19 second evacuation window.
    high = {"robot": 72, "lead": 84, "analyst": 78}[role]
    x[:160] *= np.linspace(0, 1, 160)
    x[-480:] *= np.linspace(1, 0, 480)
    filters = [
        f"highpass=f={high}", "equalizer=f=290:t=q:w=1:g=-1.9",
        "equalizer=f=2550:t=q:w=1.1:g=1.35", "lowpass=f=11600",
        f"atempo={tempo:.4f}",
        "acompressor=threshold=0.075:ratio=2.3:attack=6:release=90:makeup=1.4",
        "loudnorm=I=-16:LRA=7:TP=-2.5", "aresample=32000"
    ]
    return ffmpeg([
        "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-",
        "-af", ",".join(filters), "-codec:a", "libmp3lame", "-b:a", "64k",
        "-map_metadata", "-1", "-write_xing", "0", "-id3v2_version", "0", "-f", "mp3"
    ], x.astype("<f4").tobytes())


def pack(entries, dest):
    if set(entries) != set(SCRIPT):
        raise ValueError("Incomplete commentary manifest")
    data = bytearray(struct.pack("<4sI", b"VOX1", len(entries)))
    for key in SCRIPT:
        clip = entries[key]
        if len(key.encode("ascii")) >= 24 or len(clip) < 512:
            raise ValueError(key)
        data.extend(struct.pack("<24sI", key.encode("ascii"), len(clip)))
        data.extend(clip)
    dest.write_bytes(data)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    parser.add_argument("--output", type=Path, default=ROOT / "voice.bank")
    args = parser.parse_args()
    clips = {}
    for name in SCRIPT:
        source = args.folder / (name + ".wav")
        if not source.exists():
            source = source.with_suffix(".mp3")
        clips[name] = master(decode(source), name)
    pack(clips, args.output)
