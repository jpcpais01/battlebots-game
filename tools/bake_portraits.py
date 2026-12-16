"""Generate cylindrical diffuse maps for the 64 original spectator heads.
Outputs the face and jersey atlas. No source photographs, fonts or downloads.
"""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

rng = np.random.default_rng(815)
rand = rng.uniform
size=128
yy,xx=np.mgrid[0:size,0:size]/(size-1)
# Front is the centre of each unwrapped head. Compress features around the temples.
x=np.sin((xx-.5)*np.pi*2)*.5
y=yy
front=np.clip((.29-abs(xx-.5))*24,0,1)
a=abs(x)


def fade(d,k=.012):
    return np.clip(.5+d/k,0,1)


def spot(cx,cy,w,h):
    return np.exp(-((x-cx)/w)**2-((y-cy)/h)**2)*front


def apply(img,mask,color):
    f=np.clip(mask[...,None],0,1)
    img+=f*(color-img)


def portrait(i):
    female=i%3==0
    hair=np.array([rng.choice([.092,.12,.143,.16,.21,.33,.41]),.0,.0])
    hair=hair[0]*np.array([1.,rand(.64,.88),rand(.5,.71)])
    skin=np.array([1.,rand(.69,.789),rand(.532,.658)])*rand(.48,1.)
    img=np.ones((size,size,3))*skin
    noise=rng.normal(size=xx.shape)
    # Shadows of brow, temples, cheeks and philtrum.
    img*= (.79+.23*front+.09*spot(0,.35,.36,.15)-.23*(1-fade(y-.64,.17))
           *spot(0,.56,.47,.154)-.21*fade(y-.86,.14))[...,None]
    for side in (-1,1):
        cx=side*rand(.171,.195)
        cy=rand(.508,.518)
        img+=spot(cx,.647,.16,.069)[...,None]*[.058,-.012,-.009]
        img-=spot(side*.307,.727,.129,.054)[...,None]*.086
        img-=spot(cx,.517,.113,.044)[...,None]*.22
        img+=spot(cx,.579,.136,.021)[...,None]*.093
        eye=spot(cx,cy,.084,.013)
        apply(img,eye*1.35,[.9,.81,.736])
        apply(img,spot(cx,cy,.035,.02)*1.75,[.034,.022,.021])
        apply(img,spot(cx-.013,cy-.005,.009,.006),[1.,.96,.89])
        curve=cy-.012+.018*((x-cx)/.093)**2
        apply(img,spot(cx,curve,.089,.009)*1.3,[.115,.071,.052])
        brow=cy-.062-.019*np.sin((a-.08)*11)+rand(-.012,.013)
        apply(img,spot(cx,brow,.128,.012 if female else .017)*1.57,hair*.61)
        img-=spot(side*.074,.626,.033,.059)[...,None]*.128
        img-=spot(side*.051,.675,.029,.012)[...,None]*.36
        img+=spot(side*.282,.453,.1,.047)[...,None]*.074
    img+=spot(-.009,.61,.038,.071)[...,None]*.167
    img-=spot(0,.686,.1,.019)[...,None]*.164
    img+=spot(0,.869,.134,.038)[...,None]*.106
    # Mouth corners lift differently on each face.
    lip=.77-rand(-.012,.042)*(a/.162)**2
    opening=rand(.006,.035) if i%4 else .056
    apply(img,spot(0,lip,.156,.033+opening)*.82,skin*[.76,.39,.39])
    apply(img,spot(0,lip,.138,opening)*2.1,[.115,.047,.048])
    if opening>.021:
        apply(img,spot(0,lip-opening*.5,.123,opening*.44)*1.44,[.88,.836,.744])
    if not female and i%5<3:
        beard=fade(y-.76+a*.22+noise*.014)*fade(a-.196+(y-.782)*1.59)
        beard=np.maximum(beard,fade(y-.72+noise*.008)*fade(.756-y)*fade(.169-a))
        apply(img,beard*(rand(.39,.92)+.14*noise),hair*.67)
    edge=rand(.235,.344)+.031*np.cos(xx*31+i)+a**3*3.94
    edge+=gaussian_filter(noise,(4,.64))*.093
    edge=np.maximum(edge,.821-(.567 if female else .813)*front)
    if i%23!=1:
        apply(img,fade(edge-y,.03),hair*(.93+.31*gaussian_filter(noise,(4,.56))+
            .18*np.sin(xx*76+y*9)+.09*noise)[...,None])
    if i%9==1:
        lens=fade(.153-abs(a-.202))*fade(.055-abs(y-.525))*front
        apply(img,np.maximum(lens,fade(.012-abs(y-.51))*front),[.046,.058,.081])
        img+=lens[...,None]*np.clip((.524-y)*4.,0,.18)[...,None]
    return img+noise[...,None]*.014


def jersey(i):
    u=xx-.5
    noise=rng.normal(size=x.shape)
    v=yy+.004*noise
    img=.83+.11*np.sin(71*u+v*5)*np.abs(u)+.025*noise
    img+=.18*np.sin(v*68+12*u+2*np.sin(51*u))*np.maximum(0,v-.4)
    img-=.36*np.exp(-((abs(u)-.174+.11*v)/.021)**2)*np.maximum(0,.8-v)
    img-=.39*np.exp(-((v-.062+abs(u)*.37)/.021)**2)
    marking=np.zeros_like(img)
    if i%4==0:
        marking+=(abs(abs(u)-.11)<.017)*.76
    if i%4==1:
        marking+=((v>.225)&(v<.413))*.89
        marking+=(abs(v-.466)<.017)*.75
    if i%4==2:
        marking+=(abs(u)>.063)*.32
        img-=np.exp(-(u/.008)**2)*.6
    if i%4==3:
        marking+=np.maximum(0,np.cos(77*u))*.18
    marking+=((abs(u-.054)<.019)&(abs(v-.26)<.044))*.93
    return np.stack((img,marking,img),axis=2)


if __name__=="__main__":
    data=np.concatenate([
        np.concatenate([fn(i) for i in range(row*8,row*8+8)],axis=1)
        for fn in (portrait,jersey) for row in range(8)])
    Image.fromarray(np.uint8(np.clip(data*255,0,255))).resize((768,1536),Image.Resampling.LANCZOS).save(
        Path(__file__).parents[1]/"venues"/"portraits.png")
