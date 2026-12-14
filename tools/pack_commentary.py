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


def machine(x, referee=False):
    """Keep the original diction. The synthetic layer follows the speaker's vowels."""
    t = np.arange(len(x)) / RATE
    # Pip projects through a little PA horn. The booth gets a deeper,
    # quieter subharmonic double that stays fixed across all stat calls.
    hz = 174 if referee else 92
    phase = 2*np.pi*hz*t + .34*np.sin(2*np.pi*3*t)
    carrier = signal.sawtooth(phase) + .4*signal.sawtooth(phase*1.5)
    synth = np.zeros_like(x)
    envelope = signal.butter(2, 46, fs=RATE, output="sos")
    edges = np.geomspace(105, 7400, 29)
    for lo, hi in zip(edges, edges[1:]):
        band = signal.butter(2, [lo, hi], btype="bandpass", fs=RATE, output="sos")
        drive = signal.sosfilt(band, carrier)
        level = signal.sosfilt(envelope, np.abs(signal.sosfilt(band, x)))
        synth += level*drive/(np.std(drive) + .005)
    synth *= np.std(x)/max(.0001, np.std(synth))
    delay = (.006 if referee else .011) + .0007*np.sin(t*2*np.pi*1.8)
    double = np.interp(t-delay, t, x, left=0.)
    if referee:
        return .72*x + .28*synth + .19*double
    return .82*x + .2*synth + .105*double + .064*x*np.sin(t*2*np.pi*41)


def master(x, key):
    role, _ = SCRIPT[key]
    if role == "robot":
        x = machine(x)
    # Preserve the actor's phrasing and dynamic range. A little upper
    # midrange helps phone speakers carry words over metal impacts.
    high = {"robot": 68, "lead": 80, "analyst": 74}[role]
    x[:160] *= np.linspace(0, 1, 160)
    x[-320:] *= np.linspace(1, 0, 320)
    filters = [
        f"highpass=f={high}", "equalizer=f=320:t=q:w=1:g=-1.2",
        "equalizer=f=2900:t=q:w=1.1:g=1.55", "lowpass=f=13700",
        "acompressor=threshold=0.11:ratio=2:attack=10:release=115:makeup=1.3",
        "loudnorm=I=-16:LRA=10:TP=-2.5", "aresample=32000"
    ]
    return ffmpeg([
        "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-",
        "-af", ",".join(filters), "-codec:a", "libmp3lame", "-b:a", "96k",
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
