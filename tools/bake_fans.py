"""Render the stands from original orthographic figures. Run from project root."""
import random
from math import sin, cos
import numpy as np
from PIL import Image

rng = random.Random(177)
pick, rand = rng.choice, rng.uniform
SIZE = 192
x, y = np.meshgrid(np.linspace(-.68, .68, SIZE), np.linspace(.92, -.44, SIZE))
vec = np.array


def fan(index):
    image = np.zeros((SIZE, SIZE, 4))
    zbuffer = np.full(x.shape, -3.)
    skin = vec(pick([(196, 123, 92), (250, 191, 142), (143, 87, 67), (229, 164, 125),
                     (247, 185, 157), (109, 72, 57)]))
    shirt = vec(pick([(42, 84, 121), (204, 55, 39), (16, 29, 48), (180, 193, 205),
                      (229, 136, 47), (52, 164, 170), (34, 45, 70), (66, 66, 91)]))
    hair = vec(pick([(30, 28, 29), (64, 42, 33), (28, 24, 21), (140, 103, 66)]))
    slim = rand(.82, 1.06)

    def form(center, r, color, angle=0., folds=False):
        # Tilt the long axis in the image plane, then solve the near intersection.
        a, b, depth = center
        rx, ry, rz = r
        c, s = cos(angle), sin(angle)
        radius = max(rx, ry)
        rect = np.s_[max(0, int((.92-b-radius)*140)):int((.92-b+radius)*142)+2,
                     max(0, int((a+.68-radius)*140)):int((a+.68+radius)*142)+2]
        dx, dy = x[rect]-a, y[rect]-b
        u, v = (dx*c-dy*s)/rx, (dy*c+dx*s)/ry
        w = np.sqrt(np.maximum(0, 1-u*u-v*v))
        z = depth+rz*w
        mask = (w > 0) & (z > zbuffer[rect])
        nx, ny, nz = c*u/rx+s*v/ry, c*v/ry-s*u/rx, w/rz
        inv = 1/np.sqrt(nx*nx+ny*ny+nz*nz+.0001)
        key = np.maximum(0, (-.56*nx+.74*ny+.38*nz)*inv)
        rim = np.maximum(0, (.79*nx+.59*ny-.15*nz)*inv)**2
        lum = .22 + .74*key + .19*w
        if folds:
            lum *= .88+.10*np.sin(23*v+9*u*u)+.07*np.cos(33*u+13*v)
        result = color*lum[..., None]+vec([104, 173, 235])*rim[..., None]
        image[rect][mask, :3] = result[mask]
        image[rect][mask, 3] = 255
        zbuffer[rect][mask] = z[mask]

    def limb(a, b, r, color):
        v = b-a
        form((a+b)*.5, (r, .5*np.linalg.norm(v[:2])+r*.7, r), color,
             np.arctan2(v[0], v[1]), color is shirt)

    form((0, -.13, 0), (.208*slim, .36, .12), shirt, folds=True)
    form((0, .111, .012), (.214*slim, .115, .121), shirt, folds=True)
    form((0, .187, .054), (.101, .067, .055), shirt*.4)
    form((0, .228, .065), (.074, .089, .065), skin*.65)
    if index % 4:
        for i in range(3):
            form((-.04+i*.038, .046, .131), (.011, .033, .007), vec([201, 218, 227]), .42)
    shift = rand(-.052, .052)
    yaw = rand(-.03, .03)
    def head(a, b, depth, width, height, radius, col, angle=0.):
        form((a+shift, b, depth), (width, height, radius), col, angle)
    head(0, .362, .047, .104, .134, .105, skin)
    head(yaw, .307, .089, .075, .077, .065, skin)
    for sign in (-1, 1):
        head(sign*.1, .34, .05, .02, .032, .027, skin)
        head(yaw+sign*.044, .363, .145, .029, .011, .012, hair*.55, -.13*sign)
        head(yaw+sign*.044, .345, .149, .022, .008, .012, skin*.25)
    head(yaw, .327, .145, .018, .033, .025, skin)
    head(yaw, .284, .155, .033, pick([.008, .019, .026]), .01, skin*.13)
    if index % 7 == 0:
        head(yaw, .346, .161, .101, .029, .019, vec([23, 28, 42]))
    if index % 3:
        head(0, .459, .031, .118, rand(.073, .127), .126, hair)
        for k in range(9):
            head(rand(-.085, .085), rand(.438, .51), .098, .036, .037, .031, hair)
        if index % 4 == 1:
            for sign in (-1, 1):
                head(sign*.096, .337, .078, .041, .177, .038, hair, -.14*sign)
    elif index % 2:
        head(0, .456, .06, .117, .085, .127, shirt)
        head(yaw, .421, .17, .14, .02, .041, shirt)
    for side in (-1, 1):
        lift = rand(-.22, .39) if index % 4 == 1 else rand(-.14, 1.)
        shoulder = vec([side*.18*slim, .13, 0])
        elbow = shoulder+vec([side*(.10+.084*lift), .42*lift-.173, .077])
        hand = elbow+vec([side*rand(-.173, .087), .092+lift*.15, .11])
        limb(shoulder, elbow, .058, skin)
        limb(shoulder, .37*shoulder+.63*elbow, .084, shirt)
        limb(elbow, hand, .045, skin)
        form(hand, (.046, .061, .041), skin)
        for finger in range(4):
            h = .07 if finger == 0 and index % 5 == 0 else .024
            form(hand+vec([.02*finger-.03, .043, .025]), (.011, h, .017), skin)
    return Image.fromarray(np.uint8(image.clip(0, 255))).resize((128, 128), Image.Resampling.LANCZOS)


if __name__ == "__main__":
    atlas = Image.new("RGBA", (1024, 1024))
    for k in range(64):
        atlas.paste(fan(k), (128*(k % 8), 128*(k//8)))
    atlas.save("supporters.png")
