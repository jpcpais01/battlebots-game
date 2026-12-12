"""Original screen print, worn down by treads and skids. Run at project root."""
from math import cos, sin, pi
from random import Random

from PIL import Image, ImageDraw, ImageFont, ImageChops

size = 1536
half = size // 2
rng = Random(1977)
mask = Image.new("RGB", (size, size))
draw = ImageDraw.Draw(mask)
ink = (228, 0, 0)
light = (0, 205, 0)
accent = (0, 0, 255)


def point(r, angle):
    return (half+r*cos(angle), half+r*sin(angle))


# Match the angles of the game's B monogram.
mark = [25,21,74,21,86,32,83,44,74,50,80,57,76,71,65,79,13,79,19,52,35,44,31,63,
        59,63,63,57,39,57,42,43,66,43,69,37,22,37]
draw.polygon([(half+(x-50)*3.76, half+(y-50)*3.76) for x, y in zip(mark[::2], mark[1::2])], ink)
for radius, stroke, color in [(204, 3, ink), (246, 8, ink), (251, 2, light), (278, 2, ink)]:
    draw.ellipse((half-radius, half-radius, half+radius, half+radius), outline=color, width=stroke)
for i in range(120):
    a = i*pi/60
    length = 16 if i % 5 == 0 else 6
    draw.line([point(255, a), point(255+length, a)], light if i % 15 == 0 else ink, 3)
for i in range(8):
    a = i*pi/4
    for j in range(9):
        b = a+(j-4)*.068
        draw.polygon([point(213, b), point(239, b-.037), point(239, b+.01), point(213, b+.048)],
                     accent if i % 2 else ink)
    draw.ellipse([v-5 for v in point(227,a+pi/8)]+[v+5 for v in point(227,a+pi/8)], light)
    stripe = Image.new("RGB", mask.size)
    pen = ImageDraw.Draw(stripe)
    text = ["BATTLEBOTS", "FORGE", "BATTLEBOTS", "KITE", "BATTLEBOTS", "BASTION",
            "BATTLEBOTS", "VECTOR"][i]
    font = ImageFont.truetype("pitlane.ttf", 46 if i % 2 == 0 else 36)
    pen.text((half, 200), text, fill=(0, 120, 0), anchor="mm", font=font)
    for sign in (-1, 1):
        for j in range(3):
            x = half+(201+j*13)*sign
            pen.polygon([(x, 185), (x+7, 185), (x-1, 214), (x-8, 214)], accent)
    mask = ImageChops.lighter(mask, stripe.rotate(45*i, resample=Image.Resampling.BICUBIC))
    draw = ImageDraw.Draw(mask)

# Broad rubbed areas plus individual toe and heel marks. Filtered mip levels
# retain the long scratches on glancing camera angles.
rub = Image.new("L", mask.size, 255)
tool = ImageDraw.Draw(rub)
for i in range(3300):
    cx, cy = rng.gauss(half, 285), rng.gauss(half, 285)
    radius = rng.uniform(27, 269)
    a = rng.uniform(0, 360)
    for k in range(rng.randrange(1, 6)):
        r = radius+rng.uniform(-7, 7)
        tool.arc((cx-r, cy-r, cx+r, cy+r), a, a+rng.uniform(3, 54),
                 rng.randrange(36, 245), width=rng.choice([1, 1, 1, 2, 4]))
red, green, blue = mask.split()
# Encode wear in the unused bottom half of the blue channel.
Image.merge("RGB", (red, green, ImageChops.add(blue, rub, scale=2))).save("canvas.png")
