"""Bake the distant harbor for the skin shop. Foreground is built in skyline.gd."""
from pathlib import Path
from random import Random

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

rng = Random(52347)
random = rng.random
W,H = 2048,896
Y,X = np.ogrid[:H,:W]
def palette(stops):
    return np.array([list(bytes.fromhex(c)) for c in stops])
sky = palette(['070c25','16153f','36306b','93559a','f57b99','ffb886','e6639a'])
p = np.linspace(0,594,len(sky))
sky = np.stack([np.interp(Y,p,c) for c in sky.T],-1)
r = np.hypot(X-1222,Y-287)
sky = sky + np.exp(-r[:,:,None]/124)*[154,49,42]
sky[r<85]=np.stack([np.interp(Y[:,0], [200,375], c) for c in palette(['fffbd9','ffa787']).T],-1)[np.where(r<85)[0]]
sky += np.random.default_rng(128).normal(0,1.35,(H,W,1))
im=Image.fromarray(np.uint8(sky.clip(0,255)))
d=ImageDraw.Draw(im,'RGBA')
for i in range(1650):
    x,y=rng.randrange(W),rng.randrange(380)
    d.point((x,y),(255,253,237,rng.randrange(40,235)))
    if i%69==0:
        d.line((x,y-3,x,y+3),'#fffddba0')
        d.line((x-2,y,x+2,y),'#ffedfd98')
for i in range(95):
    x,y=rng.randrange(W),rng.randrange(227,459)
    w=rng.randrange(16,123)
    d.polygon([(x-w,y),(x-w*.4,y-2),(x,y-5),(x+w*1.1,y)],(255,195,172,rng.randrange(20,92)))
for i in range(3):
    x=-40
    base=613
    while x<W:
        w=rng.randint(9,24)*(i+1)
        top=base-rng.randint(43,130+i*76)
        if i==2 and (x-680)%611<101: top-=106
        color=['#ab6094','#543576','#1d1c46'][i]
        shadow=['#8b5387','#372d62','#141730'][i]
        d.rectangle((x,top,x+w,base),color)
        d.rectangle((x,top,x+w//3,base),shadow)
        neon=rng.choice(['#f357ab','#fb924b','#39bef5','#9869ff','#fed0a0'])
        if random()<.48:
            d.rectangle((x+3,top-w//5,x+w-5,top),shadow)
            d.line((x+w//2,top-w//5,x+w//2,top-w),shadow,2)
            d.ellipse((x+w//2-1,top-w-1,x+w//2+1,top-w+1),'#ff525d')
        if random()<.48:
            d.line((x+2,top,x+2,top+w*2),neon,2)
            d.line((x,top,x+w,top),neon,2)
        step=rng.randrange(4,9)
        for k in range(top+7,base,step):
            if random()<.22:
                continue
            if random()<.055:
                d.line((x+2,k,x+w-3,k),neon,1)
                continue
            for j in range(x+4,x+w-3,6):
                if random()<.51:
                    c=rng.choice([neon,'#ffc397','#5adfff','#babae5'])
                    d.rectangle((j,k,j+2,k+step//3),c+('%02x'%rng.randint(47,180)))
        if i==2 and random()<.55:
            a=x+w//2
            d.rectangle((a,top+22,a+13,top+103),shadow,neon,1)
            for k in range(5):
                d.line((a+4,top+28+k*15,a+9,top+31+k*15,a+4,top+35+k*15),neon,2)
        x+=w+rng.randint(-2,6)
for i in range(470):
    x=rng.randrange(W)
    d.rectangle((x,608,x+3,611),rng.choice(['#fff9cc','#f75956','#eee4b6']))
# Long vertical traces in the water, broken by small ripples.
a=np.array(im)
y,x=np.mgrid[0:H-613,0:W]
noise=np.random.default_rng(34)
dx=noise.normal(0,3,y.shape)+noise.normal(0,4,(H-613,1))
dy=noise.normal(0,16,y.shape)+noise.normal(0,13,(H-613,1))
a[613:]=a[np.clip((612-y*.84+dy).astype(int),0,612),np.clip((x+dx).astype(int),0,W-1)]*.68
im=Image.fromarray(a)
glow=im.point(lambda v:max(0,v-127)).filter(ImageFilter.GaussianBlur(5))
im=ImageChops.add(im,glow)
im.filter(ImageFilter.GaussianBlur(.68)).save(Path(__file__).resolve().parents[1]/'harbor.jpg',quality=95)
