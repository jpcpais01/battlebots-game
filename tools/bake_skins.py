"""Generate twelve original, repeating wraps for the armor and garage swatches."""
import random
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

RNG = random.Random(83043)
SIDE = 224
S = 3
N = SIDE * S
Y, X = np.mgrid[0:N, 0:N].astype(np.float32) / N
TAU = np.pi * 2
out = Image.new("RGB", (1024, 768))


def rgb(color):
    return np.array(list(bytes.fromhex(color)), dtype=np.float32)


def gradient(t, *colors):
    palette = np.stack([rgb(c) for c in colors])
    span = np.linspace(0, 1, len(colors))
    return np.stack([np.interp(t, span, c) for c in palette.T], -1)


def tile(number, a):
    p = Image.fromarray(np.uint8(a.clip(0, 255))).resize((SIDE, SIDE), Image.Resampling.LANCZOS)
    # Pad the four edges with the opposite edge to feed bilinear and mip filtering.
    out.paste(Image.fromarray(np.pad(np.array(p), ((16, 16), (16, 16), (0, 0)), 'wrap')),
              (number % 4 * 256, number // 4 * 256))


def ink(a, test, color):
    a[test] = rgb(color)


def stars(a, count, color):
    im = Image.fromarray(np.uint8(a.clip(0, 255)))
    d = ImageDraw.Draw(im)
    for i in range(count):
        x, y = RNG.randrange(N), RNG.randrange(N)
        n = RNG.choice([1, 2, 2, 3])
        d.ellipse((x - n, y - n, x + n, y + n), '#' + color)
        if i % 9 == 0:
            d.line((x - 6, y, x + 6, y), '#' + color, 2)
            d.line((x, y - 10, x, y + 10), '#' + color, 2)
    return np.array(im)


# Overdrive • racing stripes with fine pinstripes
stripe = (X + Y * 2) % 1
t = gradient(stripe, 'fc4222', 'ef1034', '8d0021')
ink(t, stripe < .36, '161625')
ink(t, (stripe > .28) & (stripe < .34), 'fff5d5')
ink(t, (stripe > .40) & (stripe < .44), 'fbaa80')
tile(0, t)

# Tidepool • overlapping rings
t = gradient(Y, '084784', '46eefb')
for i in range(-2, 6):
    x = (X * 3 + .5 * i) % 1 - .5
    y = (Y * 4 - i) * .53
    r = np.hypot(x, y)
    sheet = (r < .65) & (y <= .02)
    t[sheet] = gradient(r, '064382', '049fa9', '102767')[sheet]
    ink(t, sheet & ((r * 7) % 1 < .26), '94fff7')
tile(1, t)

# Wildcat • offset fangs
t = gradient(np.cos(TAU * X) * .5 + .5, 'ffb52e', 'f5641e')
w = Y * 4 + .25 * np.sin(X * TAU) + .08 * np.sin((X * 3 - Y) * TAU)
blade = np.abs(w % 1 - .5)
ink(t, blade < .165 + .19 * np.cos((X * 2 + Y) * TAU), '241420')
ink(t, (blade > .475) & (np.sin((X - Y) * TAU) > .3), 'ffe192')
tile(2, t)

# Rally • tapered checks with a cyan speed rail
t = gradient(Y * 0, 'd7eaff', 'd7eaff')
ink(t, ((X * 6 + Y * 2) % 2 < 1) ^ ((Y * 6) % 2 < 1), '182237')
ink(t, (X + Y * 2) % 1 < .23, '00cdda')
ink(t, (X + Y * 2) % 1 < .06, 'f03a50')
tile(3, t)

# Signal • paired warning chevrons
t = gradient(X * 0, '151928', '151928')
q = (Y * 4 + abs((X * 2) % 1 - .5) * 1.6) % 1
ink(t, q < .55, 'ffcc21')
ink(t, (q > .63) & (q < .70), 'fff3a4')
tile(4, t)

# Volt • luminous circuit layout
im = Image.new("RGB", (N, N), '#092236')
d = ImageDraw.Draw(im)
for i in range(10):
    y = i * .1
    x = [.15, .41, .55, .25, .48][i % 5]
    for j in [-1, 0, 1]:
        k = round(N * (y + j))
        color = ['#77ff26', '#25f6d1', '#17988b'][i % 3]
        d.line([(0, k), (x*N, k), ((x+.09)*N, k+.09*N),
                ((x+.155)*N, k+.09*N)], color, 10)
        d.line([((x+.22)*N, k+.09*N), ((x+.35)*N, k+.09*N), ((x+.44)*N, k), (N, k)], color, 10)
        for cx in [x+.155, x+.22]:
            a, b = cx*N, k+.09*N
            d.ellipse((a-14, b-14, a+14, b+14), color)
            d.ellipse((a-6, b-6, a+6, b+6), '#062638')
tile(5, np.array(im))

# Petal drift • plum blossoms and fine copper stems
t = gradient(.5 + .5*np.cos((X-Y)*TAU), '4c1648', 'b9205f', 'fc6d9d')
branch = Y + X + .11*np.sin(X * TAU * 2)
ink(t, (branch * 3) % 1 < .039, 'ffac72')
for i in range(16):
    x = (X - RNG.random() + .5) % 1 - .5
    y = (Y - RNG.random() + .5) % 1 - .5
    r = np.hypot(x, y)
    theta = np.arctan2(y, x)
    rad = RNG.uniform(.045, .12)
    lobes = np.cos(theta * 5 + i) * .32 + .75
    ink(t, r < rad * lobes, 'ffdeed' if i % 2 else 'ff97ca')
    ink(t, r < rad * lobes * .52, 'ff669d')
    ink(t, r < rad * .15, 'ffd77c')
tile(6, t)

# Frostbite • crystalline triangular facets
x = X*6 + Y*3
y = Y*6
a = x % 1 + y % 1 > 1
t = gradient(.5 + .5 * np.sin(x.astype(int)%6 * 23 + y.astype(int)*16 + a*2),
             '1d2e7b', '2b73e4', '46dacf', 'f1fdff')
tile(7, t)

# Heatwave • sunset bands and scan lines
v = (Y + .15 * np.cos(X * TAU)) % 1
t = gradient(v, '421693', 'ed208f', 'ff7742', 'fff498', 'b22d7d', '421693')
ink(t, ((Y * 18) % 1 < .18) & (v > .36), '521446')
tile(8, t)

# Aftershock • fractured basalt
dist = np.full((N,N), 2.)
second = dist.copy()
for i in range(26):
    x = (X - RNG.random() + .5 + .016*np.cos(TAU*Y*5))%1 - .5
    y = (Y - RNG.random() + .5 + .012*np.sin(TAU*X*7))%1 - .5
    r = np.hypot(x,y)
    second = np.minimum(second, np.maximum(dist,r))
    dist = np.minimum(dist,r)
gap = (second - dist)
t = gradient(np.exp(-gap*29.),'1d1628','710e19','eb2b0d','ff7c15','ffec94')
tile(9, t)

# Polaris • iridescent curtains and white pin stars
v = np.sin(TAU*(Y*2+X+.32*np.sin(X*TAU) + .17*np.cos((X+Y)*TAU)))
t = gradient(v*.5+.5,'111d58','4b21ae','995cff','12f4dc','122377')
tile(10, stars(t, 125, 'e2ffff'))

# Imperial • layered dragon scales with a polished gilt edge
t = gradient(Y,'012e31','056f72')
for i in range(-2,7):
    x = (X * 4 + .5 * i) % 1 - .5
    y = (Y * 6 - i) * .49
    r = abs(x)*.20 + np.hypot(x, y)
    sheet = (r < .69) & (y <= .05)
    t[sheet] = gradient(r,'022229','017375','1bc6a5','00303e')[sheet]
    gilt = gradient(.5 + .5*np.sin((X*4+Y)*TAU),'ae6216','ffcb42','fff8c0')
    rim = sheet & ((r>.601)|((r>.494)&(r<.518)))
    t[rim] = gilt[rim]
    ink(t, sheet & (abs(x)*1.5 + abs(y+.37) < .097),'ffe277')
tile(11, t)
out.save(Path(__file__).resolve().parents[1] / 'skin_prints.png')
