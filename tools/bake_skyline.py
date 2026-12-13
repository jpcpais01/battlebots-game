"""Pearl estuary at sunset. Bake the distant city and its reflections offline."""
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


# The sun sits in the gap between the western spire and the low offices.
# Keep the upper sky cool. Thin wind-sheared clouds scatter warm light
# near the disc and turn to blue-grey as they recede across the channel.
sun_x, sun_y = 1200, 478
clouds = sum(noise(9 * 2**i, 17 * 2**i) * .63**i for i in range(7))
wisps = sum(noise(12 * 2**i, 77 * 2**i) * .6**i for i in range(5))
dist = np.hypot(x - sun_x, y - sun_y)
air = np.exp(-((x - sun_x) / 650)**2 - ((y - sun_y) / 264)**2)
sky = grade(y + 5 * clouds, [0, 300, 480, 634, 735, 940], [
    (22, 53, 87), (65, 122, 161), (140, 171, 190), (211, 192, 174),
    (227, 188, 148), (119, 147, 161)])
sky += air[..., None] * [73, 4, -37]
veil = np.clip(.46 * clouds + .28 * wisps - .09, 0, 1)
sky -= veil[..., None] * [17, 19, 16]
sky += ((.77 * wisps + .32 * clouds) * air)[..., None] * [13, 9, 6]
sky += np.exp(-dist[..., None] / 68) * [83, 36, 11]
sky += np.exp(-dist[..., None] / 24) * [62, 48, 34]
sky[dist < 14] = [255, 247, 217]
scene = image(sky)
del sky, clouds, wisps, air, veil, dist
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

# Curtain walls are drawn in strips between successive floors. Each rib
# follows a single line on the facade, even where the glass twists. Keep
# the shop's two flanking landmarks distinct at their 40–90 px screen size.
def landmark(cx, top, base, width, style):
    detail = random.Random(cx)
    count = 18 if style == 'sail' else 24
    floors = round((base-top)/7)

    def point(floor, bay):
        t = floor/floors
        u = bay/count
        cap = max(0., 1-t*3.1)
        if style == 'sail':
            center = cx + 9 - width*.12*(1-t)**3
            scale = .56 + .48*t**.75
            roof = 102 * (1-u)**1.4
        elif style == 'ribbon':
            center = cx + width*.115*np.cos(t*6.1)
            scale = .86 - .18*np.sin(5.1*t) + .13*t
            roof = 49 * np.sin(u*2.9 + .55) + 32*u
        else:
            center = cx
            scale = .82 + .11*np.cos(t*6.28)
            roof = 16*abs(u-.5)
        return (round(center + (u-.5)*scale*width), round(top + t*(base-top) + cap*roof))

    def band(start, end, a, b, color):
        pen.polygon([point(start,a), point(start,b), point(end,b), point(end,a)], color)

    for i in range(floors):
        ledge = [point(i,j) for j in range(count+1)]
        t = i/floors
        level = detail.uniform(.92, 1.05)
        # A changing strip of reflected sky, a narrow sun glint and
        # darker glazing as the facade turns away from the estuary.
        seam = (.36 + .23*np.sin(7*t+.3)) if style == 'ribbon' else .65-.32*t
        if style == 'sail':
            seam = 1-seam
        lit = 0
        for j in range(count):
            u = (j+.5)/count
            distance = (u-seam) * (-1 if style == 'sail' else 1)
            mirror = np.exp(-((distance+.13)*5)**2)
            flash = np.exp(-((distance+.04)*15)**2 - ((t-.42)/.24)**2)
            shade = level * (1-.52*t) * detail.uniform(.94, 1.06)
            glass = np.array([24, 50, 70]) + np.array([28, 42, 52]) * (1-t)
            glass += mirror * np.array([64, 77, 80]) + flash * np.array([126, 53, 16])
            if distance > 0:
                glass *= .59 + .31 * u
            # Warm horizon reflected along the sunward convex edge.
            edge = 1-u if style == 'sail' else u
            glass += np.exp(-((edge-.12)/.12)**2 - ((t-.46)/.29)**2) * np.array([146, 78, 28])
            rgb = tuple(np.clip(glass*shade + [10, 14, 17], 0, 255).astype(int))
            band(i, i+1, j, j+1, rgb)
            if lit == 0 and detail.random() < .065:
                lit = detail.randrange(1, 5)
                tint = detail.choice([gold, (255, 225, 178), white, (149, 199, 224)])
            if lit:
                band(i+.25, i+.63, j+.12, j+.84, tuple(int(c*.83) for c in tint))
                lit -= 1
            if j % 2 == 0:
                pen.line([point(i,j), point(i+1,j)], (35, 54, 68))
        pen.line(ledge, (24, 45, 59))
        if i % 16 == 3:
            pen.polygon(ledge + [point(i+1,j) for j in reversed(range(count+1))], (37, 51, 61))
            for j in range(0, count, 3):
                band(i+.12, i+.66, j, j+2, (153, 125, 92))
            pen.line(ledge, (238, 193, 128), 2)
    for j in (0, count):
        pen.line([point(i,j) for i in range(floors+1)], (198, 208, 211), 2)
    if style == 'sail':
        # Silver fins extend above a recessed, angled glass lantern.
        for j in range(0, count+1, 3):
            start = point(0,j)
            pen.line([(start[0],start[1]-16), point(0,j), point(11,j), point(22,j)],
                     (240, 218, 183), 2)
        pen.line([point(0,j) for j in range(count+1)], (255, 216, 145), 3)
        for j in (0, count):
            path = [point(i,j + (1 if j == 0 else -1)*min(3,i*.08)) for i in range(floors)]
            pen.line(path, (234, 178, 101), 2)
        tip = point(0,count)
        pen.line([tip,(tip[0],tip[1]-40)], white)
        pen.ellipse((tip[0]-1,tip[1]-42,tip[0]+1,tip[1]-40), (255, 80, 46))
    elif style == 'ribbon':
        # Wrap two brushed-metal spandrels around the observation floors.
        for k in range(3):
            path = []
            for i in range(floors+1):
                u = i/floors*2.15 - k
                if 0 <= u <= 1:
                    path.append(point(i, count*(.5-.5*np.cos(np.pi*u))))
            if len(path) > 1:
                pen.line(path, (43, 76, 96), 10)
                pen.line(path, (164, 190, 202), 6)
                pen.line(path, (249, 218, 178), 2)
        for i in [0, 9, 10, 11]:
            line = [point(i,j) for j in range(count+1)]
            pen.line(line, (239, 209, 157) if i in (0, 11) else white, 3)
    else:
        for i in range(1, floors, 6):
            a, b = point(i,0), point(i,count)
            pen.line([(a[0]-3,a[1]),(b[0]+3,b[1])], (168, 183, 181), 3)
            pen.line([(a[0]-2,a[1]+2),(b[0]+2,b[1]+2)], (40, 54, 62), 2)


# Pairs of sculpted supertalls and a sky lobby overlooking the channel.
for params in [
    (607, 334, 849, 128, 4, .11, gold), (796, 463, 830, 103, 2, .14, ice),
    (914, 354, 852, 80, 3, .11, gold), (1096, 301, 865, 111, 1, .075, white),
    (1179, 568, 865, 71, 0, .08, white), (1349, 487, 841, 92, 3, .15, gold),
    (1546, 562, 826, 76, 0, .18, white), (1757, 183, 866, 127, 2, .05, ice),
    (1916, 407, 850, 102, 4, .1, gold), (2086, 321, 862, 98, 1, .11, white),
    (2210, 500, 831, 88, 3, .08, gold)]:
    cx, top, base, width, *_ = params
    if cx == 1096:
        landmark(cx, 244, base, 115, 'sail')
    elif cx == 1757:
        landmark(cx, 211, base, 143, 'ribbon')
    elif cx in (914, 1916):
        landmark(cx, top, base, width, 'terrace')
    else:
        tower(*params)
for a, b, top in [(1792, 1886, 538), (1114, 1167, 624)]:
    pen.rectangle((a, top, b, top+15), (50, 77, 89))
    for k in range(a, b-6, 8):
        pen.line((k, top+1, k+4, top+12, k+8, top+1), (174, 178, 165))
    pen.line((a, top, b, top), (201, 202, 183), 2)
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
# Break up the reflection of the low sun in the channel.
glints = np.exp(-((x-sun_x)/(53+145*v))**2) * np.maximum(.11, ripples+.16)
data[river:] += glints[..., None]*[103, 53, 12]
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
lights = image((data-181)*1.75)
for size, weight in [(3, .28), (12, .29), (36, .21)]:
    data += np.asarray(lights.filter(ImageFilter.GaussianBlur(size)))*weight
image(data).resize((2400, 1050), Image.Resampling.LANCZOS).save(
    Path(__file__).resolve().parents[1]/'harbor.jpg', quality=95, subsampling=0)
