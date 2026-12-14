"""Generate paint recesses, inspection hatches and milled ribs. No source artwork."""
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter
import numpy as np


def panel(maker, shape):
    # Height, shadow in recesses, exposed undercoat. Four blank texels at
    # every cell boundary keep the features inside the pressed surface.
    part = Image.new("RGB", (256, 256), (128, 0, 0))
    pen = ImageDraw.Draw(part)
    seam = (52, 209, 0)
    lip = (158, 10, 78)
    well = (79, 103, 5)
    alloy = (142, 0, 215)

    def cut(path, width=3):
        pen.line(path, lip, width+5, joint="curve")
        pen.line(path, seam, width, joint="curve")

    def latch(x, y, r=7):
        for size, color in [(r+2, lip), (r, seam), (r-2, alloy), (r-4, seam)]:
            pen.ellipse([x-size, y-size, x+size, y+size], color)

    if shape == 0:  # pressed box
        for sign in (-1, 1):
            x = 128+sign*101
            cut([(x, 7), (x, 49), (x-12*sign, 63), (x-12*sign, 197),
                 (x, 209), (x, 248)])
            for y in (34, 222):
                latch(x-17*sign, y)
        if maker == 4:
            for y in (95, 119, 143):
                cut([(82, y+20), (106, y), (174, y)], 4)
        elif maker == 5:
            for x in (94, 162):
                pen.rounded_rectangle((x-13, 61, x+13, 195), 13, well, lip, 3)
                latch(x, 81)
        elif maker == 2:
            for x in (74, 161):
                pen.rounded_rectangle((x, 15, x+20, 239), 6, (166, 35, 2), seam, 2)
        elif maker == 3:
            for x in (67, 178):
                cut([(x, 12), (x, 74), (x+16, 94), (x+16, 155), (x, 182), (x, 243)])
        else:
            for y in (32, 217):
                pen.rectangle((87, y, 167, y+6), well)
                pen.rectangle((90, y, 128, y+2), alloy)
    elif shape == 1:  # wrapped composite or carbon fairing
        for i in range(2):
            x = i*124+5
            v = [70, 32, 85, 128, 48, 96][maker]
            cut([(x, 44), (x+24, 44), (x+44, v), (x+77, v), (x+105, 44), (x+122, 44)], 2)
            cut([(x, 209), (x+17, 209), (x+30, 222), (x+94, 222), (x+107, 209), (x+122, 209)], 3)
            pen.polygon([(x+20, 54), (x+32, v+20), (x+52, 194), (x+31, 168)], well)
            pen.polygon([(x+101, 57), (x+92, v+18), (x+66, 194)], alloy)
            for k in range(4):
                pen.line([(x+61, 189+5*k), (x+79, 183+5*k)], seam, 2)
            for u in (18, 106):
                latch(x+u, 199, 5)
    elif shape == 2:  # stamped polygons
        cut([(7, 86), (69, 86), (100, 54), (151, 54), (172, 86), (248, 86)])
        cut([(7, 161), (76, 161), (102, 194), (155, 194), (178, 161), (248, 161)])
        if maker in (0, 2):
            for x in (98, 158):
                latch(x, 109, 9)
            for i in range(4):
                x = 98+i*17
                pen.polygon([(x, 143), (x+9, 143), (x+1, 164), (x-9, 164)], well)
        else:
            pen.polygon([(98, 90), (157, 90), (128, 166)], well)
            pen.polygon([(109, 97), (146, 97), (128, 127)], lip)
    else:  # rotational castings
        for y in (32, 213):
            cut([(5, y), (250, y)], 6)
        for i in range(8):
            x = i*30+17
            pen.rectangle((x, 48, x+9, 61), well)
            pen.rectangle((x, 48, x+6, 51), alloy)
            if i % 2:
                latch(x+4, 192, 6)
            else:
                cut([(x+4, 83), (x+4, 183)], 2)

    height, ao, steel = np.array(part, dtype=float).transpose(2, 0, 1)
    dy, dx = np.gradient(gaussian_filter(height, 1.65))
    return np.uint8(np.stack([128-dx*5, 128-dy*5, ao, 16+steel], axis=-1).clip(0, 255))


if __name__ == "__main__":
    atlas = np.vstack([np.hstack([panel(i, j) for j in range(4)]) for i in range(6)])
    Image.fromarray(atlas).save("pressings.png")
