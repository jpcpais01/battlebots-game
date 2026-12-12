"""Generate twenty original, repeating wraps for the armor and garage swatches."""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

SIDE = 224
S = 3
N = SIDE * S
Y, X = np.mgrid[0:N, 0:N].astype(np.float32) / N
out = Image.new("RGB", (1024, 1280))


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


# Restrict contrast to a few large panels. The centered region covers
# the breastplates and cheek plates on each manufacturer's rig.
def paint(n, field, colors, lines=()):
    coat = gradient(field, *colors.split())
    for test, color in lines:
        ink(coat, test, color)
    tile(n - 1, coat + grain)


grain = np.random.default_rng(907).normal(size=(N, 1, 1)) * 1.8
tau = np.pi*2
s = np.sin
c = np.cos
u = (X+Y) % 1
v = (Y-X) % 1
grain_field = .5+.21*c(tau*X)+.22*s(tau*Y)
# Competition enamels, aviation stencils and composite cloth.
paint(1, grain_field, '791d20 c5362c', [
    (v < .21, '23282a'), (abs(v-.241)<.009, 'dbbc96')])
paint(2, .5+.5*c(tau*(Y+.12*c(tau*X))), '123445 287578', [
    (abs(X-.66)<.041, 'abc7bd'), (abs(X-.60)<.008, '92bbb6')])
paint(3, grain_field, 'b77a38 d3a257', [
    ((u < .32) & (v > .27), '2a3033'), (abs(u-.34)<.008, '522d20')])
paint(4, grain_field, 'c9c7bc e4dfd4', [
    (abs(X-.44)<.107, '293d58'), (abs(X-.58)<.018, 'b13825')])
paint(5, .5+.45*s(tau*32*X)*s(tau*32*Y), '252e32 384447', [
    (abs(Y-.69)<.059, 'e29a37'), (abs(Y-.77)<.008, 'c7cbc1')])
paint(6, grain_field, '444d31 828957', [
    (v < .23, '1f2623'), (abs(v-.24)<.011, 'aabd70')])
# Diffusion lines in tinted steel and fine etched ridges under ceramic glaze.
flow = X+.22*s(tau*Y)+.031*c(tau*(2*Y+X))
paint(7, .5+.48*c(tau*flow), '442831 945b5e', [
    ((flow*8)%1 < .054, 'bc8c75'), ((flow%1) < .02, 'dcb08f')])
paint(8, grain_field, '9aaab5 d0dcda', [
    ((v<.35) & (X>.35), '587587'), (u<.089, '33495b')])
paint(9, .5+.5*s(tau*u), '421a19 ad4322 ce753f', [(u<.16, '292523')])
fault = .46*c(tau*u)+.21*s(tau*2*X)+.27*s(tau*Y)+.058*s(tau*(5*X+2*Y))
paint(10, .45+fault*.5, '1f2020 373234 544544', [
    (abs(fault)<.041, 'b45a30'), (abs(fault)<.014, 'f2a765')])
paint(11, .5+.48*c(tau*(flow+.16*s(tau*X))), '1c2041 464668 436779', [
    (abs(v-.72)<.009, 'b1bccb')])
paint(12, grain_field, '191c21 353638', [
    ((abs(u-.45)<.014) | (abs(v-.45)<.014), 'b78b47'),
    (abs(u-.51)<.005, 'f3d9a1'), (abs(v-.51)<.005, 'f3d9a1')])
# Lacquer, offshore racing blue, endurance silver and red oxide.
paint(13, grain_field, 'cdc4b1 f5ede1', [
    (u<.22, '982e21'), (abs(u-.233)<.012, 'cb9753')])
paint(14, .5+.46*s(tau*(Y-.08*c(tau*X))), '0d2f47 235485', [
    (v<.138, '508c9b'), (abs(v-.151)<.012, 'e4e6d9')])
paint(15, .55+.38*c(tau*X), '697173 a8b0af', [
    (u<.23, '242832'), (abs(u-.253)<.015, 'cd5d28')])
paint(16, .5+.46*c(tau*Y), '55151a 9e1d24', [
    (abs(X-.5)+.52*abs(Y-.5)>.49, '281e22'), (abs(v-.171)<.007, 'da8764')])
# Mineral layering, concentric tool paths, carbon layup and gilt jade.
paint(17, .5+.5*s(tau*(fault*1.6)), '203040 596384', [
    ((fault*6)%1<.054, '8593a9'), (abs(fault)<.017, 'c8c0b9')])
rings = np.hypot(X-.5,Y-.5)
paint(18, .5+.24*c(tau*X)+.19*c(tau*rings*19), '8a572d d6ab66', [
    (rings>.53, '3e3228'), (abs(rings-.4)<.008, 'f1d8a4')])
weave = ((np.floor(u*12)+np.floor(v*12))%2)
paint(19, .45+.37*weave+.17*c(tau*Y*22), '302b40 62546e', [
    (abs(u-.41)<.048, '997682'), (abs(u-.34)<.008, 'dfb796')])
jade = .5+.32*c(tau*flow)+.16*s(tau*fault)
paint(20, jade, '0b2e31 12534c 3e7868', [
    (abs(fault)<.024, 'b18e57'), (abs(fault)<.009, 'f2dc99'),
    (abs(fault-.081)<.006, 'a68e60')])

out.save(Path(__file__).resolve().parents[1] / "skin_prints.png")
