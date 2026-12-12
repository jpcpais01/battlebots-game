"""Pearl estuary at blue hour. Bake the distant city and its reflections offline."""
from pathlib import Path
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

rng = np.random.default_rng(7464)
r = random.Random(901)
W, H = 2880, 1260
river = 884
x = np.arange(W, dtype=np.float32)[None, :]
y = np.arange(H, dtype=np.float32)[:, None]


def noise(w, h):
    field = rng.normal(size=(h, w)).astype(np.float32)
    return np.asarray(Image.fromarray(field).resize((W, H), Image.Resampling.BICUBIC))


def grade(value, stops, colors):
    return np.stack([np.interp(value, stops, c) for c in zip(*colors)], -1).astype('f')


def image(data):
    return Image.fromarray(data.clip(0, 255).astype('uint8'))


# Broken stratus layers pick up the last warm light toward the west.
clouds = sum(noise(9 * 2**i, 17 * 2**i) * .63**i for i in range(7))
air = np.exp(-((x - 990) / 610)**2 - ((y - 618) / 260)**2)
sky = grade(y + 9 * clouds, [0, 410, 610, 762, 940], [
    (28, 54, 80), (93, 136, 158), (166, 182, 186), (227, 197, 164), (119, 147, 161)])
sky += air[..., None] * [64, 21, 4]
sky -= np.maximum(0, clouds - .52)[..., None] * [8, 6, 4]
scene = image(sky)
del sky, clouds, air
pen = ImageDraw.Draw(scene)
for i in range(4):
    ridge = sum(rng.normal(size=16 * 2**k).repeat(256 // 2**k)[:W] * .52**k for k in range(7))
    ridge = np.convolve(ridge, np.ones(29) / 29, 'same')
    crest = 669 + 34*i + ridge * 24 - 95*np.cos(x[0]/386 + i*.27)
    pen.polygon([(0, H), *enumerate(crest), (W, H)], (159-i*23, 167-i*17, 167-i*13))

# Build office towers a storey at a time. Sun-facing glazing, shadowed
# returns and plant floors share one taper and setback profile.
ice, gold, white = (149, 220, 244), (255, 195, 110), (221, 240, 242)


def tower(cx, top, base, width, style, haze, light):
    pitch = max(3, int(width ** .52 * .67))
    angle = r.uniform(.26, .77)
    glass = r.choice([(23, 43, 62), (36, 66, 83), (15, 32, 48), (54, 77, 89)])
    height = base - top
    strength = r.uniform(.10, .45)
    def color(c, energy=1):
        return tuple(min(255, int(v*energy*(1-haze)+a*haze)) for v, a in zip(c, (174, 178, 175)))

    def edges(v):
        curve = [1, .52+.48*v, .71+.32*np.sin((v+.3)*2.1),
                 .56+int(v*5)*.11, .71+.3*np.cos(v*5.2+.63)][style]
        a = cx-width*curve*.5
        b = a + width*curve
        return round(a), round(a+angle*(b-a)), round(b)
    for j, yy in enumerate(range(top, base, pitch)):
        t = (yy-top)/height
        a, m, b = edges(t)
        sky_reflect = 1.4-.78*t
        pen.rectangle((a, yy, b, yy+pitch-1), color(glass, sky_reflect*.7))
        pen.rectangle((a, yy, m, yy+pitch-1), color(glass, sky_reflect*1.35))
        if j % 19 == 0 or j == 2:
            pen.line((a, yy, b, yy), color(light, .84 if j < 3 else .47))
            continue
        if style == 2:
            pen.line((a, yy, b, yy), color(glass, 1.68))
        step = max(2, int(pitch*.72))
        density = strength * r.uniform(.08, 2.)
        for k in range(a+1, b-1, step):
            if r.random() < density:
                c = color(r.choice([gold, white, ice, light]), r.uniform(.32, 1.26))
                pen.rectangle((k, yy+1, min(k+step-2, b), yy+max(1, pitch-3)), c)
        if width > 43:
            pen.line((m, yy, m, yy+pitch), color(ice, .49))
            if style in (1, 4):
                pen.line((a+1, yy, a+1, yy+pitch), color(light, .88))
                pen.line((b-2, yy, b-2, yy+pitch), color(light, .65))
            if style == 3 and j % 7 == 0:
                pen.line((a, yy, b, yy), color(gold, .94))
    a, m, b = edges(0)
    if style == 1 or width > 105:
        mast = max(11, int(height * .113))
        pen.polygon([(a, top), (cx, top-mast//2), (b, top)], color(glass, 1.2))
        for i in range(4):
            pen.line((a+i*3, top, cx, top-mast//2, b-i*3, top), color(light, .62))
        pen.line((cx, top-mast, cx, top), color(white))
        pen.ellipse((cx-1, top-mast-1, cx+1, top-mast+1), (255, 82, 49))
    else:
        pen.rectangle((a+1, top-pitch, m, top-1), color(glass))
        pen.line((a, top, b, top), color(light))

for layer in range(4):
    for i in range(100-layer*18):
        pos = r.randrange(W)
        floor = 766+layer*31+r.randrange(21)
        tower(pos, floor-r.randrange(32, 163+layer*42), floor, r.randrange(11, 40+layer*10),
              r.randrange(5), .65-layer*.18, r.choice([gold, white, ice]))

# Pairs of sculpted supertalls and a sky lobby overlooking the channel.
for params in [
    (607, 334, 849, 128, 4, .11, gold), (796, 463, 830, 103, 2, .14, ice),
    (914, 354, 852, 80, 3, .11, gold), (1096, 301, 865, 111, 1, .075, white),
    (1179, 568, 865, 71, 0, .08, white), (1349, 487, 841, 92, 3, .15, gold),
    (1546, 562, 826, 76, 0, .18, white), (1757, 183, 866, 127, 2, .05, ice),
    (1916, 407, 850, 102, 4, .1, gold), (2086, 321, 862, 98, 1, .11, white),
    (2210, 500, 831, 88, 3, .08, gold)]:
    tower(*params)
for a, b, top in [(1804, 1886, 538), (1114, 1167, 624)]:
    pen.rectangle((a, top, b, top+15), (50, 77, 89))
    for k in range(a, b, 5):
        pen.line((k, top+1, k+4, top+12), white)
    pen.line((a, top+15, b, top+15), gold, 2)
for i in range(108):
    tower(r.randrange(W), r.randrange(713, 839), 879, r.randrange(15, 72), r.randrange(4), 0, gold)
for i in range(1700):
    a, b = r.randrange(W), r.randrange(869, river)
    pen.line((a, b, a+r.randrange(1, 6), b), r.choice([gold, gold, white, ice, (255, 96, 42)]))
# River light streaks broken by horizontal wavelets.
data = np.array(scene, dtype='f')
v = (y[river:] - river)/(H-river)
ripples = noise(228, 910)[river:]
u = x + (3+13*v)*ripples
sample = river - 1 - v*426 - (7+100*v)*rng.normal(size=u.shape)
water = data[sample.clip(0,river-1).astype(int), u.clip(0,W-1).astype(int)]
data[river:] = water*(.77-.54*v[...,None])+np.array([9, 24, 33])+ripples[...,None]*4
scene = image(data)
pen = ImageDraw.Draw(scene)
# Cable stayed bay crossing with fan stays and commuter traffic.
for px in (1024, 1820):
    for side in (-1, 1):
        for i in range(1, 23):
            pen.line((px+side*7, 717+i*5, px+side*(331-13*i), 940), (176, 176, 154))
        pen.line((px+side*22, 963, px+side*5, 705), (28, 47, 59), 9)
        pen.line((px+side*18, 933, px+side*2, 706), gold, 2)
pen.rectangle((0, 938, W, 950), (17, 37, 51))
for yy, color in [(938, white), (943, (255, 107, 47)), (949, gold)]:
    for i in range(470):
        k = r.randrange(W)
        pen.line((k, yy, k+r.randrange(2, 18), yy), color, 2)
data = np.asarray(scene).astype('f')
lights = image((data-156)*2.2)
for size, weight in [(3, .28), (12, .29), (36, .21)]:
    data += np.asarray(lights.filter(ImageFilter.GaussianBlur(size)))*weight
image(data).resize((2400, 1050), Image.Resampling.LANCZOS).save(
    Path(__file__).resolve().parents[1]/'harbor.jpg', quality=95, subsampling=0)
