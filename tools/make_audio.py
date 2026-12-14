"""Bake the original sound bank with Python 3, NumPy, SciPy and FFmpeg with libflite."""
from pathlib import Path
import struct
import numpy as np
from scipy import signal

RATE = 32000
rng = np.random.default_rng(120391)
tau = 2 * np.pi
bank = {}


def time(seconds):
    return np.arange(round(seconds * RATE)) / RATE


def band(n, lo, hi):
    white = rng.normal(size=n)
    filt = signal.butter(2, [lo, hi], btype="bandpass", fs=RATE, output="sos")
    out = signal.sosfilt(filt, white)
    return out / (np.std(out) + 1e-8)


def fade(t, attack, decay):
    return -np.expm1(-t / attack) * np.exp(-t / decay)


def room(length):
    """Early reflections from the hard floor, walls and overhead truss, then diffusion."""
    t = time(length)
    ir = band(len(t), 120, 4700) * np.exp(-6 * t / length) * (t > .048)
    ir *= .41 / np.linalg.norm(ir)
    for delay, gain in [(.012, .22), (.023, -.16), (.038, .18), (.066, -.12), (.091, .1)]:
        ir[round(delay * RATE)] = gain
    return ir


HALL = room(.87)
PIT = room(.31)


class Sound:
    def __init__(self, duration):
        self.t = time(duration)
        self.x = np.zeros_like(self.t)

    def start(self, at, duration=None):
        k = round(at * RATE)
        return slice(k, None if duration is None else k + round(duration * RATE))

    def air(self, at, amp, lo, hi, decay, attack=.001):
        sl = self.start(at, decay * 7 + attack)
        t = self.t[:len(self.x[sl])]
        self.x[sl] += amp * band(len(t), lo, hi) * fade(t, attack, decay)

    def note(self, at, amp, hz, decay, attack=.0008, bend=0., glide=.035):
        sl = self.start(at, decay * 8 + attack)
        t = self.t[:len(self.x[sl])]
        phase = tau * (hz * t - bend * glide * np.expm1(-t / glide))
        self.x[sl] += amp * np.sin(phase) * fade(t, attack, decay)

    def metal(self, at, amp, fundamental, decay, modes=(1, 1.53, 2.92, 4.19, 6.42, 9.71)):
        for i, ratio in enumerate(modes):
            freq = fundamental * ratio * rng.uniform(.98, 1.02)
            if freq < 12500:
                self.note(at + rng.uniform(0, .002), amp * rng.uniform(.65, 1.1) / (1 + i * .46),
                          freq, decay * rng.uniform(.65, 1.24) / ratio**.29, bend=freq*.023)

    def scrape(self, at, duration, level, freq):
        # Drag rough edges over each other. Successive short strikes excite
        # several modes together and space out as the sliding part slows.
        for u in rng.uniform(0, 1, 21):
            offset = at + duration * u**1.65
            amp = level * (1-u*.74) * rng.uniform(.22, 1.)
            self.air(offset, amp, 650, 8600, .0031, .00023)
            self.note(offset, amp*.94, freq*rng.uniform(.84, 1.15), .012)
            self.note(offset, amp*.5, freq*rng.uniform(1.7, 3.9), .007)

    def punch(self, at, amp, hz):
        # A quick pressure pulse, then the lower resonance of the frame.
        self.note(at, amp, hz, .093, bend=hz * 3.2, glide=.013)
        self.note(at+.003, amp*.61, hz*2.08, .061, bend=hz*3, glide=.015)
        self.air(at, amp*.56, 90, 530, .037)
        self.air(at, amp*.33, 1000, 6200, .009)

    def latch(self, at, amp, hz=550):
        self.air(at, amp, 1450, 8500, .006, .00018)
        self.air(at+.002, amp*.67, 320, 2200, .013)
        self.metal(at, amp*.87, hz, .027)

    def sweep(self, at, length, amp, start, end, harmonics=(1., .32, .12)):
        sl = self.start(at, length)
        t = self.t[:len(self.x[sl])]
        r = t / length
        phi = tau * t * (start + (end-start)*r*.5)
        env = np.sin(np.pi*r)**1.4
        for i, gain in enumerate(harmonics):
            self.x[sl] += amp * gain * env * np.sin(phi*(i+1) + .35*np.sin(73*t))

    def flex(self, at, level, base, decay, pressure=.018):
        # A dent flexes a plate at several inharmonic modes. A scatter of
        # secondary contacts excites the SAME modes, with different phases.
        sl = self.start(at, decay * 5 + pressure * 4)
        t = self.t[:len(self.x[sl])]
        drive = np.zeros_like(t)
        drive[0] = 1.
        for delay in np.sort(rng.uniform(.001, pressure*3., 22)):
            drive[round(delay*RATE)] += rng.uniform(-.84, .91) * np.exp(-delay / pressure)
        plate = np.zeros_like(t)
        for i, ratio in enumerate([1., 1.11, 1.79, 2.67, 3.91, 4.12, 6.32, 9.15, 11.46]):
            hz = base * ratio * rng.uniform(.965, 1.035)
            if hz < 12500:
                loss = decay * rng.uniform(.57, 1.14) / ratio**.48
                wave = np.sin(tau*hz*t - .6*np.expm1(-t/.008))
                plate += wave * np.exp(-t/loss) * rng.uniform(.54, 1.) / (1 + i*.27)
        self.x[sl] += level * signal.fftconvolve(drive, plate)[:len(t)] / 2.5

    def turbine(self, at, length, level, lo, hi, blades):
        # Rotor speed changes the blade-pass pitch, the gear mesh whine
        # and the periodic interruption of turbulent air in the casing.
        sl = self.start(at, length)
        t = self.t[:len(self.x[sl])]
        u = t / length
        phase = np.cumsum(tau / RATE * (lo + (hi-lo) * (3.-2.*u) * u*u))
        env = np.sin(np.pi*u)**.86
        stream = band(len(t), 221, 3700) * (.43 + .19*np.sin(phase*blades))
        wheel = .42*np.sin(phase*blades) + .21*np.sin(phase*(blades+1) + .7*np.sin(phase))
        self.x[sl] += level * env * (stream + wheel + .25*np.sin(phase*2))

    def tread(self, at, strength, length):
        # A textured rubber tread dragged over painted canvas.
        sl = self.start(at, length)
        t = self.t[:len(self.x[sl])]
        u = t/length
        grain = band(len(t), 220, 2100)
        chirp = .37*np.sin(tau*(430 + 244*u - 208*u*u)*t)
        env = np.sin(np.pi*u)**.8 * (.52 + .25*np.sin(tau*(8-4*u)*u))
        self.x[sl] += strength * env * (grain + chirp)

    def save(self, name, space=.42, ir=HALL, drive=1.6):
        # A pressure transient may include subsonic DC. Reserve headroom
        # for the audible octave and gently round off the sharpest hiss.
        x = signal.sosfilt(signal.butter(2, [35, 11900], btype="bandpass",
                                         fs=RATE, output="sos"), self.x)
        x = np.tanh(x * drive / np.max(abs(x)))
        if space:
            x += space * signal.fftconvolve(x, ir)[:len(x)]
        x *= np.clip((self.t[-1] - self.t)/.067, 0, 1)
        save(name, x)


def save(name, x, loop=False):
    # Keep one dB of source headroom. The gameplay mixer sets relative levels.
    assert name not in bank and np.isfinite(x).all() and np.max(abs(x)) > 0
    x = x * (.89 / np.max(abs(x)))
    pcm = np.rint(x * 32767).astype('<i2').tobytes()
    # The hangar loop passes through the overlap as an (N, 1) column.
    # Treating that array as stereo plays alternate samples at double speed.
    channels = 1 if x.ndim == 1 else x.shape[1]
    assert channels in [1, 2]
    bank[name] = (channels, loop, pcm)


def impacts():
    for k in range(4):
        # The four takes vary geometry and timing as well as pitch.
        pulse = rng.uniform(.87, 1.14)
        flex = rng.uniform(.86, 1.17)
        delay = rng.uniform(.007, .019)
        for kind, body, plate, decay, load in [
                ("strike", 91, 323, .078, .42), ("heavy", 58, 181, .126, .78),
                ("block", 136, 659, .148, .28), ("land", 64, 164, .095, .85),
                ("clash", 164, 868, .112, .21), ("skim", 180, 465, .082, .12)]:
            s = Sound(.94 if kind in ["heavy", "land"] else .54)
            # Contact crack, yielding plate and delayed frame compression.
            s.air(0, .92 if kind != "land" else .44, 1220, 9460, .006, .00012)
            s.air(.0006, .69, 410, 2890, .018)
            s.flex(.001, .97, plate*flex, decay, delay*1.6)
            s.punch(.002, load*1.75, body*pulse)
            s.note(.003, load*1.18, body*pulse*2.52, .064, bend=77, glide=.008)
            s.air(.007, load*.85, 140, 740, .048)
            if kind in ["heavy", "land"]:
                s.flex(delay, .73, plate*.74, .11, .047)
                s.punch(delay*1.8, .83, 87*pulse)
                # Translate weight into the phone speaker band. Leave a
                # lower mode for headphones under the hard initial crack.
                s.note(.004, .63, 326*pulse, .054, bend=177, glide=.011)
                s.air(.022, .42, 275, 2100, .062)
                for _ in range(5):
                    s.latch(rng.uniform(.047, .22), .18, rng.uniform(460, 1620))
            if kind == "land":
                # Spring-mounted deck through the chassis and a trailing limb.
                s.note(.033, .82, 77, .14, bend=34)
                s.tread(.028, .65, .21)
                s.punch(.121 + delay, .47, 105)
                s.flex(.125 + delay, .46, plate*1.5, .091)
            elif kind in ["clash", "block"]:
                s.metal(.009, .65, plate*.74, decay*.76)
                s.latch(delay, .67, 540*pulse)
                if kind == "clash":
                    s.flex(.037, .71, plate*1.37, .1)
                    s.air(.045, .36, 790, 2670, .03)
            elif kind == "skim":
                s.scrape(.001, .126, .67, 693)
                s.sweep(.007, .106, .37, 1710, 870)
            else:
                s.scrape(.003, .072, .36, 605)
                s.latch(delay, .56, 430 * pulse)
            s.save(kind+str(k), .56, drive=2.24)
        for kind, length, pitch in [("fist", .166, 206), ("kick", .263, 127)]:
            s = Sound(length+.17)
            # Doppler shift through a sweep of turbulent air. Quieter
            # high-frequency tip precedes the larger wake of the limb.
            s.air(0, .29, 1100, 4480, length*.15, length*.124)
            s.air(.017, .52, 460, 1700, length*.24, length*.41)
            s.air(.039, .89, 107, 720, length*.30, length*.27)
            s.sweep(0, length, .073, pitch*1.65, pitch*.49)
            s.turbine(.006, length*.87, .091, pitch*.25, pitch*.07, 7)
            s.save(kind+str(k), .22)
        s = Sound(.39)
        s.punch(0, .88, 110 * pulse)
        s.flex(.006, .48, 260*flex, .05)
        s.air(.006, .32, 800, 3700, .032)
        s.latch(.025 + delay, .26, rng.uniform(369, 664))
        s.tread(.023, .26, .091)
        s.save("step"+str(k), .31)
        s = Sound(.39)
        s.tread(0, .64, .19 * pulse)
        s.air(.024, .17, 860, 2780, .052)
        s.flex(.106, .18, 296*flex, .041)
        s.save("skid"+str(k), .24)
    # Struck panel resonance, indexed by manufacturer.
    for j, (hz, decay, modes) in enumerate([
            (246, .169, [1, 1.81, 3.74, 5.57, 8.6]),
            (810, .105, [1, 1.38, 2.11, 3.08, 4.3]),
            (132, .091, [1, 1.29, 1.85, 2.67, 5.39]),
            (501, .211, [1, 1.02, 2.49, 3.12, 4.42])]):
        s = Sound(.7)
        s.scrape(.005, .081, .41, hz*1.52)
        s.metal(.002, .47, hz, decay, modes)
        s.flex(.005, .61, hz*.78, decay, .043)
        s.air(.004, .34, hz, hz*6, .036)
        if j == 0:
            s.latch(.048, .36)
        if j == 2:
            s.punch(.016, .86, 106)
            s.note(.019, .56, 326, .074, bend=115, glide=.016)
        if j == 3:
            s.sweep(.007, .185, .19, 710, 279)
        s.save("shell"+str(j))
    for k in range(3):
        s = Sound(1.09)
        s.latch(0, .87)
        s.flex(.002, 1.15, 191, .128, .06)
        s.air(.016, .64, 270, 5100, .082)
        s.sweep(0, .151, .16, 859, 188)
        s.scrape(.008,.22,.61,721)
        for i in range(14):
            s.latch(rng.uniform(.039, .32), rng.uniform(.25, .6), rng.uniform(380, 1720))
        for i in range(6):
            at = .27 + rng.uniform(0, .18)
            for bounce in range(3):
                s.metal(at, .32 * .71**bounce, rng.uniform(600, 2400), .085)
                at += .13 * .56**bounce
        s.save("tear"+str(k), .64, drive=2.2)
        s = Sound(.46)
        for i in range(10):
            at = rng.uniform(.008, .22)
            s.air(at, .46, 1130, 10030, rng.uniform(.002, .015), .0002)
            s.note(at, .31, 120, .013, bend=2300, glide=.006)
        s.air(.003, .39, 355, 1675, .058)
        s.save("snap"+str(k), .22)
        s = Sound(.76)
        s.latch(0, .46, 914)
        s.air(.008, 1, 1240, 8300, .156, .019)
        s.air(.02, .56, 470, 2400, .16, .038)
        s.sweep(0, .37, .1, 1802, 1143)
        s.flex(.013, .42, 879, .058)
        s.air(.143, .35, 1770, 9100, .1)
        s.save("vent"+str(k), .24)
    s = Sound(.5)
    s.air(0, .56, 390, 2010, .112, .013)
    s.latch(.018, .5)
    s.latch(.092, .94, 225)
    s.punch(.082, .62, 115)
    s.tread(.033, .59, .183)
    s.flex(.087, .8, 217, .101)
    s.save("grip")


def drives():
    # Forge: valve opening and a pair of ratcheting hydraulic locks.
    s = Sound(.67)
    s.latch(0, .87, 660)
    s.air(.017, .52, 520, 4550, .128)
    s.sweep(.003, .216, .38, 96, 260)
    for at in [.086, .139, .173, .198]:
        s.latch(at, .49, 280)
    s.punch(.227, .83, 115)
    s.flex(.184, .49, 248, .087)
    s.air(.226, .32, 1250, 7700, .075)
    s.save("drive0")
    # Kite: a rising induction field interrupted by individual arcs.
    s = Sound(.57)
    s.sweep(0, .258, .25, 204, 1293)
    s.sweep(.04, .233, .14, 390, 2017)
    for i in range(19):
        at = .254*(i/19)**.67
        s.air(at, .57, 1700, 9800, .006, .0003)
        s.note(at, .27, 187, .017, bend=1820, glide=.007)
    s.turbine(.006, .21, .29, 42, 142, 8)
    s.save("drive1", .48)
    # Bastion: sequential heavy locks seating under load.
    s = Sound(.78)
    for i, at in enumerate([.0, .12, .29]):
        s.punch(at, .8, 142-i*32)
        s.latch(at, .91, 321-i*60)
        s.metal(at, .57, 155, .087)
    s.air(0, .48, 73, 780, .29, .137)
    s.flex(.249, .59, 236, .092)
    s.save("drive2", .57)
    # Vector: tuned rails energise in sequence.
    s = Sound(.68)
    for i, hz in enumerate([130, 196, 293, 440]):
        s.sweep(.036*i, .174, .19, hz, hz*2.7)
        s.latch(.037*i, .26, hz*4.1)
    s.air(.098, .46, 253, 3492, .081, .049)
    s.turbine(.013, .238, .24, 12, 129, 10)
    s.save("drive3", .64)
    s = Sound(.82)
    s.latch(.025, .86, 344)
    s.punch(.145, .97, 68)
    s.air(.142, .88, 52, 680, .134, .015)
    s.air(.166, .41, 910, 4550, .121, .017)
    s.sweep(.09, .434, .42, 315, 71)
    s.turbine(.003, .343, .48, 27, 119, 7)
    s.save("drive4", .59, drive=2.2)
    s = Sound(.7)
    for i in range(3):
        at = i*.106
        s.sweep(at, .195, .09, 750-i*140, 179)
        s.air(at, .61, 460, 2700, .068, .04)
    s.scrape(0, .14, .14, 540)
    s.air(.116, .42, 123, 460, .088, .04)
    s.turbine(.002, .341, .38, 42, 149, 5)
    s.save("drive5", .47)
    s = Sound(.79)
    s.latch(0, .8, 248)
    for i in range(5):
        s.punch(.071*i, .28+.1*i, 137-11*i)
    s.sweep(.03, .352, .45, 93, 52)
    s.air(.266, .55, 134, 750, .109, .032)
    s.flex(.23, .42, 146, .073)
    s.save("drive6", .61)
    s = Sound(.76)
    s.sweep(.004, .37, .16, 176, 1540)
    s.scrape(.196, .147, .18, 1239)
    s.sweep(.045, .394, .32, 219, 108)
    s.air(.068, .36, 212, 1356, .187, .109)
    s.air(.304, .29, 1000, 4910, .076, .012)
    s.turbine(.009, .31, .43, 21, 142, 11)
    s.save("drive7", .63)
    # Brief servo noises preceding a change in direction.
    for j, (lo, hi) in enumerate([(112, 256), (498, 965), (152, 94), (397, 768)]):
        s = Sound(.323)
        s.sweep(0, .19, .23, lo, hi)
        s.air(0, .55, 320, 2360, .075, .029)
        if j in [0, 2]:
            s.latch(.015, .57, 412)
            s.latch(.087, .4, 279)
        else:
            s.sweep(.035, .137, .11, lo*1.52, hi*1.52)
        s.turbine(.005, .19, .23, lo/10, hi/10, 7)
        s.save("motor"+str(j), .21)


def releases():
    # Motor sound is tied to windup. This second, separately triggered
    # layer is heard ONLY when the powered limb makes contact.
    for i in range(8):
        s = Sound(.81)
        if i == 0:  # Piston rebound and return valve
            s.punch(0, .98, 117)
            s.flex(.012, .72, 273, .101)
            s.air(.056, .36, 530, 6600, .065)
            s.latch(.132, .85, 475)
            s.latch(.174, .52, 665)
        elif i == 1:  # Arcing capacitor discharge
            s.air(0, .72, 710, 8030, .019)
            for at in (.006, .017, .023, .049, .066, .112, .175, .249):
                s.note(at, .89, 124, .041, bend=2380, glide=.005)
                s.air(at, .46, 500, 9300, .011)
            s.sweep(.007, .26, .24, 1520, 177)
        elif i == 2:  # Three nested stops
            for k, at in enumerate([0, .039, .097]):
                s.punch(at, .93-k*.14, 89-k*7)
                s.flex(at, .82-k*.18, 215-k*31, .092)
                s.latch(at, .46, 357-k*38)
        elif i == 3:  # Retracting magnetic rails
            s.sweep(0, .225, .32, 2120, 93)
            s.sweep(.005, .209, .21, 1743, 83)
            s.turbine(.02, .31, .31, 183, 15, 9)
            s.air(0, .65, 1100, 7420, .026)
            s.flex(.174, .49, 1040, .08)
        elif i == 4:  # Thrust cut and exhaust
            s.punch(.016, 1., 83)
            s.air(0, .69, 160, 1700, .11)
            s.air(.032, .56, 830, 5970, .077)
            s.turbine(.002, .33, .42, 94, 21, 6)
        elif i == 5:  # Braking flywheel
            s.turbine(0, .346, .51, 147, 11, 7)
            for at, level in [(0, .65), (.07, .4), (.17, .24)]:
                s.air(at, level, 670, 4400, .043)
                s.sweep(at, .131, level*.36, 1410, 203)
        elif i == 6:  # Broad deck resonance and rippling loose panels
            s.punch(0, .97, 63)
            s.note(.014, .77, 54, .147, bend=133)
            s.flex(.031, .66, 122, .16, .081)
            s.air(.012, .51, 120, 450, .119)
            for at in [.04, .072, .096, .138, .19]:
                s.flex(at, .34, rng.uniform(340, 820), .053)
        else:  # Jet whine fades into two bands of turbulent air
            s.sweep(0, .37, .31, 1190, 131)
            s.turbine(.003, .26, .37, 123, 32, 8)
            s.air(.003, .68, 109, 932, .066)
            s.air(.035, .46, 950, 5100, .09)
            s.flex(.017, .59, 570, .099)
        s.save("release" + str(i), .55, drive=1.98)


def interface():
    s = Sound(.273)
    s.turbine(.006, .086, .26, 91, 163, 7)
    s.air(.002, .67, 1700, 7900, .042)
    s.note(.026, .56, 803, .04)
    s.save("swatch", .19, PIT)
    s = Sound(1.46)
    for i in range(6):
        s.latch(.047*i, .23+i*.077, 442+i*97)
    s.air(.014, .33, 329, 3280, .17, .19)
    s.punch(.334, 1., 89)
    s.flex(.351, .61, 442, .12)
    for k, hz in enumerate([293.66, 440, 554.37, 659.26, 880, 1174.66]):
        at = .349+k*.066
        s.note(at, .46, hz, .196, .004, bend=29)
        s.note(at+.013, .18, hz*2.01, .139)
    s.save("reveal", .74)
    for name, hz in [("tap", 970), ("back", 613), ("select", 1220), ("error", 217)]:
        s = Sound(.22)
        s.latch(.001, .35, hz)
        s.note(.004, .61, hz*.53, .038, bend=59)
        s.note(.018, .24, hz*.795 if name != "error" else 98, .032)
        s.flex(.002, .24, hz*.8, .023)
        s.save(name, .16, PIT)
    s = Sound(.367)
    s.latch(.003, .5, 720)
    s.air(.017, .74, 800, 8240, .061, .016)
    s.air(.056, .38, 1030, 4250, .063)
    s.save("spray", .19, PIT)
    s = Sound(.563)
    s.air(0, .48, 290, 1820, .071, .016)
    s.latch(.01, .46)
    s.latch(.106, .82, 413)
    s.punch(.133, .84, 121)
    s.metal(.149, .34, 386, .07)
    s.turbine(.01, .119, .34, 52, 17, 8)
    s.flex(.132, .48, 215, .096)
    s.save("fit", .43, PIT)
    for name, notes in [("buy", [587, 880, 1175]), ("attack", [392, 784]),
                        ("defend", [523, 349]), ("head", [587, 880]), ("call", [440, 554])]:
        s = Sound(.464)
        s.air(0, .15, 700, 3000, .036)
        for i, hz in enumerate(notes):
            s.note(i*.072, .67, hz, .055, .004, bend=29)
            s.note(i*.072, .19, hz*2.008, .041, .005)
        s.latch(.001, .16, notes[0])
        s.save(name, .27, PIT)
    for name, length, start, end in [("replay", .92, 465, 54), ("live", .31, 82, 285),
                                     ("walkout", 1.5, 74, 204), ("lift", 2.98, 76, 195)]:
        s = Sound(length)
        s.sweep(0, length*.92, .26, start, end, [1., .48, .25, .08, .04])
        s.sweep(.036, length*.79, .17, start*1.51, end*1.512)
        s.air(.018, .64, 105, 1290, length*.29, length*.22)
        s.air(.08, .27, 750, 3980, length*.22, length*.17)
        if name == "walkout":
            s.punch(.09, .87, 64)
            s.punch(.84, .72, 81)
        s.turbine(.003, length*.92, .09, start/8, end/8, 5)
        s.save(name, .69)
    s = Sound(2.42)
    # A bronze ring bell with slightly detuned partners that beat as it decays.
    s.latch(.002, .78, 683)
    s.metal(.001,.46,803,.48)
    for hz, amp, decay in [(689, .65, .49), (697, .32, .41), (872, .47, .38),
                           (1301, .37, .46), (1522, .31, .29), (2480, .24, .26), (3200, .17, .11)]:
        s.note(.002, amp, hz, decay)
    s.flex(.004, .36, 727, .253)
    s.latch(.041, .21, 942)
    s.save("bell", .68, drive=1.27)
    for name, chord in [("win", [146.83, 220, 293.66, 369.99, 440, 587.33]),
                        ("loss", [146.83, 220, 261.63, 196, 146.83]),
                        ("cup", [146.83, 220, 293.66, 440, 587.33, 739.99, 880])]:
        s = Sound(2.53)
        s.punch(.008, .82, 74)
        for i, hz in enumerate(chord):
            at = i*.121
            s.note(at, .32, hz, .46, .023)
            s.note(at, .16, hz*2.01, .29, .006)
            s.note(at, .2, hz*.997, .38, .011)
            if i % 2 == 0:
                s.punch(at, .32, 96)
        s.air(.003, .112, 520, 2820, .236)
        s.note(.039, .25, chord[0]*.5, .31)
        s.save(name, .81)


def stadium(seconds, lively):
    # A distant wash of overlapping vowels, with individual rising voices,
    # whistles and scattered claps. No recordings or speech samples.
    s = Sound(seconds)
    t = s.t
    for lo, hi, gain in [(89, 226, .42), (279, 488, .56), (560, 810, .59),
                         (956, 1230, .35), (1560, 1870, .19), (2100, 4050, .15)]:
        motion = np.interp(t, np.linspace(0, seconds, int(seconds*4)), rng.uniform(.53, 1, int(seconds*4)))
        s.x += gain * band(len(t), lo, hi) * motion
    for i in range(round(seconds * (57 if lively else 37))):
        start = rng.uniform(-1.35, seconds)
        length = rng.uniform(.57, 1.51)
        sl = slice(max(0, round(start*RATE)), max(0, round((start+length)*RATE)))
        u = t[sl]-start
        freq = rng.uniform(138, 344) * (1.18 if lively else .88)
        formant = rng.uniform(440, 859)
        drift = rng.uniform(.11, .38) * np.sin(np.pi * u/length)
        phase = np.cumsum(tau/RATE * freq * (1 + drift + .019*np.sin(34*u)))
        voice = np.zeros_like(u)
        for h in range(1, 8):
            amp = .27/h + .55*np.exp(-((freq*h-formant)/189)**2) + .27*np.exp(-((freq*h-1220)/290)**2)
            voice += amp*np.sin(phase*h)
        s.x[sl] += voice * np.sin(np.pi*u/length)**2 * rng.uniform(.31, .87)
    for i in range(int(seconds*(32 if lively else 7))):
        s.air(rng.uniform(0, seconds-.046), rng.uniform(.34, 1.25), 700, 5090, .013)
    if lively:
        # Nearby supporters throw their voices up over the wider crowd.
        for i in range(24):
            at = rng.uniform(.05, 1.17)
            hz = rng.uniform(225, 488)
            duration = rng.uniform(.38, 1.13)
            n = round(duration*RATE)
            u = np.arange(n) / n
            f = hz*(1+.44*np.sin(np.pi*u**.61)+.019*np.sin(29*u))
            phase = np.cumsum(tau/RATE*f)
            vowel = np.sin(phase)+.61*np.sin(phase*2)+.18*np.sin(phase*3)
            start = round(at*RATE)
            s.x[start:start+n] += rng.uniform(.44,1.35)*vowel*np.sin(np.pi*u)**1.5
        s.sweep(rng.uniform(.39, .87), .38, .59, 1667, 1862, [1., .11])
    # Nearby fans clap in short, asynchronous trains. Broader, slower
    # swells keep the low crowd bed from becoming stationary hiss.
    for _ in range(13 if lively else 9):
        at = rng.uniform(.1, seconds-1.6)
        spacing = rng.uniform(.184, .29)
        freq = rng.uniform(830, 1500)
        for clap in range(5):
            strength = rng.uniform(.57, 1.8)
            s.air(at, strength, 620, 4580, .008, .00021)
            s.air(at+.002, strength*.58, 450, 1600, .013)
            s.note(at, strength*.47, freq, .008, bend=-270)
            at += spacing*rng.uniform(.91, 1.1)
    s.x *= np.interp(t, np.linspace(0, seconds, 9), rng.uniform(.67, 1.08, 9))
    return s.x + .97*signal.fftconvolve(s.x, HALL)[:len(t)]


def seamless(x):
    # Overlap the last second with the pre-roll, then start just after it.
    r = np.linspace(0, np.pi*.5, RATE)[:, None]
    x[-RATE:] = x[-RATE:]*np.cos(r) + x[:RATE]*np.sin(r)
    return x[RATE:]


def ambience():
    bed = np.column_stack([stadium(12., False) for _ in range(2)])
    save("crowd", seamless(bed), True)
    for i in range(3):
        t = time(2.94)
        swell = np.clip((t-.072)/.304, 0, 1)**1.37 * np.exp(-np.maximum(t-.64, 0)*1.23)
        swell *= np.clip((t[-1]-t)/.43, 0, 1)
        save("cheer"+str(i), np.column_stack([stadium(2.94, True)*swell for _ in range(2)]))
    s = Sound(9.)
    t = s.t
    s.x += band(len(t), 73, 281)*.54 + band(len(t), 340, 1420)*.19
    s.x += np.sin(tau*86*t)*.26 + np.sin(tau*173*t+.37*np.sin(t*2.7))*.17
    for at in [1.32, 3.46, 6.72]:
        s.latch(at, .9, 435)
        s.air(at+.06, .65, 217, 2403, .46, .09)
        s.sweep(at+.08, .73, .47, 372, 136)
    s.turbine(2.42, 1.56, .31, 84, 15, 6)
    s.turbine(5.03, .86, .21, 15, 68, 11)
    save("hangar", seamless(s.x[:, None]), True)


def referee():
    # A two-note electronic whistle and a playful echo of the exit salute.
    for name, notes in [("pip_ready", [(990, 1410), (1350, 1570)]),
                        ("pip_salute", [(1046, 878), (787, 1175), (1175, 1568)])]:
        s = Sound(.64)
        for i, (start, end) in enumerate(notes):
            at = i*.106
            s.sweep(at, .125, .53, start, end, (1., .16, .046))
            s.air(at, .069, 980, 3350, .051, .012)
        s.turbine(0, .39, .061, 71, 130, 6)
        s.note(.247, .12, 783, .096, bend=97)
        s.save(name, .45, drive=1.1)


def flare():
    # Mechanical anticipation, ignition and contact have independent
    # timestamps. A missed burst still roars, without the hot armor hiss.
    s = Sound(.45)
    s.latch(0, .52, 420)
    s.latch(.073, .33, 680)
    s.sweep(.025, .24, .18, 188, 662)
    s.air(.08, .27, 2500, 7700, .117, .045)
    s.save("drive8", .45)

    s = Sound(1.11)
    t = s.t
    s.punch(0, .66, 83)
    envelope = (1 - np.exp(-t*79)) * np.exp(-np.maximum(t-.398, 0)*11)
    gust = np.clip(.81 + .19*band(len(t), 6, 19), .35, 1.18)
    s.x += envelope * gust * (.49*band(len(t), 47, 166) +
                               .24*band(len(t), 170, 680) +
                               .092*band(len(t), 620, 4100))
    for tap in rng.uniform(.03, .61, 43):
        s.air(tap, rng.uniform(.12, .48), 1100, 9300, rng.uniform(.0018, .009))
    s.save("flare", .83, drive=1.6)

    s = Sound(.65)
    s.air(0, .59, 510, 2100, .076)
    s.air(.014, .26, 3200, 11100, .113)
    s.metal(0, .17, 570, .125)
    s.save("release8", .54)


def count_in():
    """Use offline Flite only for articulation. Resynthesize on Pip's own oscillators."""
    from scipy.ndimage import gaussian_filter1d
    import subprocess

    def spectrum(x):
        return signal.stft(x, RATE, nperseg=1024, noverlap=896)[2]

    def envelope(z):
        return np.sqrt(gaussian_filter1d(abs(z)**2, 2.2, axis=0))

    carrier_rng = np.random.default_rng(4)
    words = "one two three four five six seven eight nine ten".split()
    lengths = [.38, .36, .41, .40, .43, .46, .51, .38, .47, .54]
    for beat, (word, seconds) in enumerate(zip(words, lengths), 1):
        raw = subprocess.check_output([
            "ffmpeg", "-v", "error", "-f", "lavfi", "-i", f"flite=text={word}:voice=rms",
            "-ar", str(RATE), "-f", "f32le", "-"
        ])
        src = np.frombuffer(raw, dtype="<f4")
        voiced = np.flatnonzero(abs(src) > .007 * max(abs(src)))
        shape = envelope(spectrum(src[max(0, voiced[0]-480):voiced[-1]+480]))
        # The second register steps higher as the count tightens. Ten resolves low.
        t = time(seconds)
        u = t / seconds
        contour = np.interp(u, [0, .13, .18, .62, .68, 1], [-2, 0, 2, 2, 0, -2])
        pitch = 167 * 2**((contour + .46*beat) / 12)
        if beat == 10:
            pitch = np.interp(u, [0, .23, .62, .68, 1], [190, 213, 176, 141, 122])
        phase = np.cumsum(pitch) / RATE
        carrier = (phase % 1 - .5) + .36*((phase*.5) % 1 - .5) + .22*((phase*1.5) % 1 - .5)
        z = spectrum(carrier + .025*carrier_rng.standard_normal(len(t)))
        # Retain short sibilants and stops without copying any waveform.
        pos = np.linspace(0, shape.shape[1]-1, z.shape[1])
        a = pos.astype(int)
        target = shape[:, a]*(1-(pos-a)) + shape[:, np.ceil(pos).astype(int)]*(pos-a)
        freq = np.fft.rfftfreq(1024, 1/RATE)
        presence = 1 + .68*np.exp(-((freq-2900)/1850)**2)
        z *= target * presence[:, None] / (envelope(z) + 1e-8)
        x = signal.istft(z, RATE, nperseg=1024, noverlap=896)[1][:len(t)]
        x = signal.sosfilt(signal.butter(2, [82, 10200], 'bandpass', fs=RATE, output='sos'), x)
        x = np.tanh(.39*x/np.std(x)) * np.clip((seconds-t)*100, 0, 1)
        x = np.pad(x, (0, round(.15*RATE)))
        x += .43*signal.fftconvolve(x, HALL)[:len(x)]
        save("pip"+str(beat), x)

    # A nearby shout, then a second wave from the back rows as the bot stands.
    t = time(3.55)
    swell = np.interp(t, [0, .06, .34, .58, 1.08, 1.65, 2.4, 3.55],
                      [0, .82, 1, .72, 1.18, 1, .6, 0])
    save("miracle", np.column_stack([stadium(3.55, True)*swell for _ in range(2)]))


def series_two():
    # Keep these independent of the legacy bank's noise stream.
    global rng
    rng = np.random.default_rng(2835)
    for maker, base in ((5, 245), (6, 436)):
        s = Sound(.38)
        s.sweep(.0, .17, .27, base*.45, base*1.52)
        s.latch(.025, .24, base*1.5)
        s.air(.062, .14, 640, 3500, .063)
        s.save("motor"+str(maker), .22)
        s = Sound(.64)
        s.metal(0., .62, base, .12)
        s.flex(.008, .22, base*.52, .072)
        s.save("shell"+str(maker))
    for k, span, tone in ((9, .28, 222), (10, .23, 428), (11, .27, 154), (12, .36, 349)):
        s = Sound(.61)
        if k in (9, 11):
            for i in range(3):
                s.latch(.016+i*.066, .28+i*.1, tone*(2+i*.4))
            s.scrape(.08, .135, .23, tone*3)
        else:
            s.sweep(.016, span, .32, tone, tone*2.43)
            s.sweep(.04, span*.82, .21, tone*1.51, tone*3)
        s.air(.05, .26, 220, 2900, .118, .078)
        s.sweep(0, span, .33, tone*.33, tone)
        s.save("drive"+str(k), .32)
        s = Sound(.71)
        s.punch(0, .69, tone*.23)
        s.metal(.003, .63, tone, .139)
        if k in (9, 11):
            s.scrape(.01, .138, .42, tone*1.4)
            s.latch(.076, .38, tone*3)
        else:
            s.sweep(.01, .19, .45, tone*1.8 if k==12 else tone*.6,
                    tone*.43 if k==12 else tone*2.)
        s.save("release"+str(k), .52)


def bake():
    impacts()
    drives()
    releases()
    interface()
    ambience()
    referee()
    flare()
    count_in()
    series_two()
    path = Path(__file__).resolve().parents[1] / "sound.bank"
    with path.open("wb") as out:
        out.write(struct.pack("<4sII", b"BOT1", RATE, len(bank)))
        for key, (channels, loop, pcm) in bank.items():
            assert 0 < len(key) < 16
            out.write(struct.pack("<16sIII", key.encode(), channels, int(loop), len(pcm)))
            out.write(pcm)
    print(f"{len(bank)} sounds, {path.stat().st_size/1048576:.2f} MiB")


if __name__ == "__main__":
    bake()
