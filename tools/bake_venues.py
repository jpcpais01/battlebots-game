"""Generate the three venues offline. Requires numpy, embreex scipy and Pillow.
Run with one writable scratch directory argument, then tests/bake_venues.gd.
Coordinates below are metres, looking outwards from the mat along local +Z.
"""
import math
import random
import sys
from pathlib import Path
import numpy as np
from embreex.rtcore_scene import EmbreeScene
from embreex.mesh_construction import TriangleMesh
from scipy.ndimage import gaussian_filter
from math import sin, cos, pi, tau, sqrt

out = Path(sys.argv[1])
# Material codes shared with the architecture shader.
PLASTER, TILE, ROOF, IRON, GLASS, TIMBER, GILT, CLOTH, PINE, CITY, GLOW, RIVER = range(12)
SUN = (-.81, 1., .48)
rand = random.Random()
pick, between = rand.choice, rand.uniform
faces = []
eco = False
origin = (0,0,0)
cs, sn = 1, 0


def face(a, x=0, z=0, y=0):
    global cs, sn, origin
    cs, sn, origin = cos(a), sin(a), (x,y,z)


def world(p):
    x,y,z = p
    return (origin[0]+x*cs+z*sn,origin[1]+y,origin[2]-x*sn+z*cs)


def quad(p,q,r,s,col,m=0,uv=None):
    if uv is None:
        w=math.dist(p,q)
        h=math.dist(p,s)
        uv=((0,0),(w,0),(w,h),(0,h))
    faces.append(([world(v) for v in (p,q,r,s)],col,m,uv))


def rect(x,y,z,w,h,col,m=0):
    quad((x-w/2,y-h/2,z),(x+w/2,y-h/2,z),(x+w/2,y+h/2,z),(x-w/2,y+h/2,z),col,m)


def box(x,y,z,w,h,d,col,m=0,back=False):
    a,b=x-w/2,x+w/2
    l,u=y-h/2,y+h/2
    p,q=z-d/2,z+d/2
    rect(x,y,p,w,h,col,m)
    if back:
        rect(x,y,q,-w,h,col,m)
    quad((b,l,p),(b,l,q),(b,u,q),(b,u,p),col,m)
    quad((a,l,q),(a,l,p),(a,u,p),(a,u,q),col,m)
    quad((a,u,p),(b,u,p),(b,u,q),(a,u,q),col,m)
    if l > .08:
        quad((a,l,q),(b,l,q),(b,l,p),(a,l,p),col,m)


def beam(p,q,r,col,m=0):
    x,y,z=p
    u,v,w=q
    t=math.hypot(u-x,v-y)
    dx,dy=r*(v-y)/max(.001,t),-r*(u-x)/max(.001,t)
    quad((x-dx,y-dy,z),(x+dx,y+dy,z),(u+dx,v+dy,w),(u-dx,v-dy,w),col,m)
    if abs(u-x)<.01 or abs(w-z)>r:
        quad((x,y,z-r),(x,y,z+r),(u,v,w+r),(u,v,w-r),col,m)


def lathe(x,z,rows,n=12):
    for (y,r,_,_), (h,t,col,m) in zip(rows,rows[1:]):
        for i in range(n):
            a,b=i*tau/n,(i+1)*tau/n
            quad((x+sin(a)*r,y,z-cos(a)*r),(x+sin(b)*r,y,z-cos(b)*r),
                 (x+sin(b)*t,h,z-cos(b)*t),(x+sin(a)*t,h,z-cos(a)*t),col,m)


def garland(x0,x1,y,z,sag,n,colors,tri=False):
    def point(t):
        return x0+(x1-x0)*t,y-4*sag*t*(1-t),z
    for i in range(n):
        p,q=point(i/n),point((i+1)/n)
        beam(p,q,.012,'392d29')
        x,h,_=p
        u,v,_=q
        w=(u-x)*.85
        length=between(.5,.72)
        a,b=((x+w*.49),(x+w*.51)) if tri else (x+.06,x+w+.04)
        quad((a,h-length,z),(b,v-length,z),(x+w,v,z),(x,h,z),pick(colors),CLOTH,
             ((0,1),(1,1),(1,0),(0,0)))


def arch(x,y,z,r,depth,col):
    # Vault soffit, keystone and individual stone voussoirs.
    for i in range(12):
        def at(t,s,d):
            return x+cos(t*pi/12)*s,y+sin(t*pi/12)*s,z+d
        quad(at(i,r,0),at(i+1,r,0),at(i+1,r,depth),at(i,r,depth),'746359')
        outer=r+(.31 if i in (5,6) else .19)
        quad(at(i+.018,r,-.09),at(i+.982,r,-.09),at(i+.982,outer,-.09),at(i+.018,outer,-.09),col)
        a,b=at(i,r,0),at(i+1,r,0)
        quad(a,b,(b[0],y+r+.34,z),(a[0],y+r+.34,z),'d4b68b')


def window(x,y,z,w,h,shutter,balcony):
    frame='f4ddba'
    rect(x,y,z-.03,w+.24,h+.22,frame)
    rect(x,y,z-.06,w,h,'2b2727')
    rect(x,y,z-.07,w-.11,h-.09,pick(['484245','7595a2','355365','8599a1']),GLASS)
    rect(x,y,z-.08,.058,h,'e3d6c6')
    rect(x,y+.22,z-.09,w,.041,'c9b7a3')
    for s in (-1,1):
        a=x+s*(w*.5+.2)
        box(a,y,z-.12,.36,h,.11,shutter,TIMBER)
        if not eco:
            for t in (h*.39,0,-h*.39):
                rect(a,y+t,z-.18,.35,.052,'252e37')
    box(x,y+h/2+.11,z-.117,w+.47,.14,.27,frame)
    if balcony:
        box(x,y-.88,z-.34,w+.87,.15,.78,'e4c594')
        box(x,y-.2,z-.72,w+.78,.053,.064,'382a26',IRON)
        rect(x,y-.69,z-.73,w+.78,.044,'27212a')
        for s in (-1,1):
            box(x+s*.87,y-.2,z-.39,.052,.05,.68,'382a26',IRON)
        for k in range(-6,7,2 if eco else 1):
            rect(x+k*.143,y-.49,z-.738,.031,.61,'25212a',IRON)
        if not eco and rand.random()<.66:
            box(x+.25,y-.51,z-.79,.81,.19,.19,'ad4b2b')
            for j in range(14):
                rect(x+between(-.14,.65),y-between(.24,.42),z-.9-j*.003,.13,between(.12,.25),
                     pick(['d71c44','436029','587637','284a33','f3605b']))
        elif rand.random()<.56:
            rect(x,y-.71,z-.79,.91,.98,pick(['ab2433','b43832','126773','edd5a3']),TILE)
    else:
        box(x,y-h/2-.06,z-.09,w+.47,.14,.22,frame)


def belfry(x,z,base):
    box(x,base+2.7,z,3.98,5.4,3.8,'f1dfbf',back=True)
    for y in (base,base+1.49,base+4.92,base+5.33):
        box(x,y,z,4.36,.23,4.17,'c6a575',back=True)
    for s in (-1,1):
        box(x+1.76*s,base+3.1,z-1.94,.37,4.07,.27,'e1c492')
        box(x+1.85*s,base+5.72,z-1.86,.42,.71,.42,'efce93')
        lathe(x+1.85*s,z-1.86,[(base+6,.23,'',0),(base+6.6,.02,'f4dfb9',0)],6)
    arch(x,base+3.05,z-2.04,1.14,.11,'e0b276')
    rect(x,base+2.65,z-2.05,2.25,2.11,'272731')
    for i in range(14):
        angle=i*pi/14
        a,b=cos(angle)*1.13,sin(angle)*1.13
        quad((x+a,base+3.05+b,z-2.07),(x+cos(angle+pi/14)*1.13,base+3.05+sin(angle+pi/14)*1.13,z-2.07),
             (x,base+3.05,z-2.07),(x,base+3.05,z-2.07),'272731')
    lathe(x,z-2.14,[(base+2.12,.62,'',0),(base+2.26,.55,'a46e35',GILT),
                     (base+2.57,.38,'7c5931',GILT),(base+2.96,.29,'a2743c',GILT),(base+3.02,0,'846040',GILT)],10)
    rect(x,base+3.4,z-2.14,.1,.97,'704e32')
    lathe(x,z,[(base+5.41,1.93,'',0),(base+5.8,1.86,'246973',TILE),(base+6.64,1.58,'347a80',TILE),
        (base+7.13,1.14,'558d8d',TILE),(base+7.55,.47,'38858b',TILE),(base+7.62,.31,'d5b170',GILT),
        (base+8.41,.03,'cf9342',GILT)],18)


def praca():
    for side in range(4):
        face(side*pi/2)
        # One block per house. They share a sheltered public arcade.
        for j in range(10):
            x=(j-4.5)*3.63
            z=16.95
            box(x-1.815,1.59,z+.38,.65,3.18,1.09,'f0d7b1')
            for y in (.39,2.46,2.7):
                box(x-1.815,y,z+.32,.94,.207,1.34,'ddba87')
            arch(x,2.71,z,1.49,.97,'ffe6c3')
            rect(x,2.,18.32,3.67,4.32,'493332')
            rect(x,1.94,18.3,1.92,2.98,'252533')
            for s in (-1,1):
                rect(x+s*.77,1.91,18.25,.04,2.94,'ae8451')
            box(x,4.53,z+.17,3.64,.25,.82,'f6d5aa')
        for j in range(5):
            x=(j-2)*7.26
            z=17.08
            h=10.12+pick([0,.31,2.17,.23])
            wall=pick(['e0a155','f1dcc7','ce6043','f1ba55','f7e5cd','6a98a6','dc8a74'])
            shutter=pick(['263f37','24474e','762e23','3f6064'])
            box(x,(h+4.56)/2,z+1.64,7.27,h-4.56,3.31,wall)
            rect(x,4.99,z-.04,7.25,.69,'23568f',TILE)
            for s in (-1,1):
                box(x+3.5*s,(h+4.6)/2,z-.036,.21,h-4.6,.22,'eed8aa')
            for k in (-1,0,1):
                for floor in range(2+int(h>11)):
                    window(x+k*2.28,6.12+floor*2.16,z,1.13,1.53,shutter,floor==0)
            for k in (0,1):
                box(x,h+.18*k,z+.17,7.3,.185,.86+.3*k,'edc997' if k else 'dfad72')
            quad((x-3.68,h+.27,z-.51),(x+3.68,h+.27,z-.51),(x+3.68,h+1.86,z+2.97),(x-3.68,h+1.86,z+2.97),'b84d2d',ROOF)
            box(x,h+1.89,z+2.92,7.38,.14,.25,'ab3820')
            box(x+2,h+1.84,z+1.92,.79,1.64,.64,'e2d4b9')
            box(x+2,h+2.71,z+1.92,1.,.22,.84,'b25e3b')
            if j in (0,2,4):
                quad((x-3,4.24,z-2.21),(x+3,4.24,z-2.21),(x+3,5.25,z-.11),(x-3,5.25,z-.11),'ae302a' if j else '1c6e69',TILE)
                rect(x,4.11,z-2.21,6,.26,'c53426' if j else '1c6e69',TILE)
        if side%2==0:
            belfry(5.4 if side else -5.4,19.5,10.)
        for k in (-1,1):
            garland(0,12.4*k,6.5,11.9,1.14,20,['f5c35a','a5142b','f2ece1','136661','cb3b23'],True)
        # Wrought street lights hang in front of the shaded colonnade.
        for k in (-2,-1,0,1,2):
            x=k*7.26
            beam((x,4.27,16.56),(x,3.12,16.56),.028,'362c2a')
            lathe(x,16.56,[(2.46,.01,'',0),(2.59,.16,'493731',IRON),(2.66,.14,'282624',IRON),
                           (3.,.21,'ffb861',GILT),(3.04,.23,'362b29',IRON),(3.2,.03,'40312b',IRON)],6)
        box(0,3.21,11.96,.099,6.63,.105,'42362d')
    for side in range(8):
        face(side*pi/4)
        # Striped canvas above the curva, with a timber valance and iron struts.
        for j in range(15):
            x=(j-7)*.63
            col='a2302d' if j%2 else 'f6e2b9'
            quad((x-.32,3.26,10.64),(x+.32,3.26,10.64),(x+.32,4.15,13.4),(x-.32,4.15,13.4),col)
            rect(x,3.16,10.64,.64,.21,col)
        for x in (-4.2,0,4.2):
            box(x,1.59,10.95,.104,3.38,.104,'554234')
            beam((x,3.21,10.57),(x,4.15,13.4),.065,'462523')


def bridge():
    # The upper viaduct carries a moving train. Tension stays lead to
    # twin A frames, with two planes of cables spanning the harbour.
    for sign in (-1,1):
        x=sign*30
        for z in (58,65):
            for s in (-1,1):
                beam((x+s*3.1,-3,z),(x+s*.43,24,z),.64,'62829e',IRON)
                beam((x+s*2.7,1,z-.14),(x+s*.41,24,z-.16),.117,'9deaff',GLOW)
                for k in range(1,13,2 if eco else 1):
                    beam((x,23-.51*k,z),(x+s*(5+k*1.86),3.39,z),.043,'96aacd')
            box(x,24.53,z,.61,.41,.69,'ff2041',GLOW)
            box(x,11,z,3.8,.73,.75,'91b5ca')
        box(x,0,61,8,2,11,'293b53')
    box(0,2.7,61,196,1.3,6.45,'42597a')
    for y,c in ((3.28,'72d2ef'),(2.07,'f47948')):
        rect(0,y,57.66,194,.13,c,GLOW)
    for k in range(-10,11):
        box(k*10,-.5,61,1.81,5.2,3.2,'273047')
        beam((k*10,3.3,58),(k*10,5.6,58),.08,'506080')
        box(k*10,5.56,58,.68,.14,.53,'ffcca1',GLOW)


def tower():
    # Open tubular steel trusses, paired observation galleries.
    for y,h,w,v,c in [(-6,18,8.6,3.6,'e8583a'),(18,26,3.6,2.1,'f6eee9'),(26,41,2.,.7,'f95436')]:
        for side in (-1,1):
            beam((side*w,y,87),(side*v,h,87),.38,c,GLOW)
        for k in range(6):
            a,b=k/6,(k+1)/6
            for side in (-1,1):
                beam((side*(w+(v-w)*a),y+(h-y)*a,87),(-side*(w+(v-w)*b),y+(h-y)*b,87),.11,c,GLOW)
    for y,w in ((18,10),(33,4)):
        box(0,y,87,w,2.1,w,'5d3c4e')
        for j in (-1,1):
            box(0,y+j*.77,87,w+.3,.36,w+.2,'ffae66',GLOW)
    for k in range(6):
        box(0,41+k*2,87,.66,2,.73,'fff6d8' if k%2 else 'ff4147',GLOW)


def tokyo():
    for s in range(4):
        face(s*pi/2)
        for k in range(-14,15):
            x=k*9
            h=between(11,45)
            z=between(119,176)
            box(x,h/2,z,between(6,15),h,10,pick(['3e547e','485588','305378']),CITY)
        for i in range(-8,9):
            x=i*10.4
            if s==2 and abs(x)<7:
                continue
            z=between(71,99)
            h=between(6,29)
            w=between(5.5,11)
            color=pick(['364678','284877','1f4965','193455','424872'])
            box(x,h/2-2,z,w,h+4,w,color,CITY)
            box(x,h+.5,z,w*.74,1.1,w*.75,'222940')
            col=pick(['70d6ff','ff5898','88ddff','ffc987','386be4'])
            for k in (-1,1):
                box(x+k*w*.5,h+.27,z-w*.5,.16,.26,.23,'eb2834',GLOW)
                if i%3==0:
                    rect(x+k*w*.48,h/2,z-w*.5-.07,.13,h,col,GLOW)
            if i%2==0:
                rect(x,h-.41,z-w*.5-.04,w,.14,col,GLOW)
            if i%4==0:
                box(x,h+1.9,z,.19,4.2,.19,'323956')
                box(x,h+4.1,z,.16,.21,.16,'ff3856',GLOW)
        # Small warehouse lights break up the skyline along the wharves.
        for j in range(36):
            x=(j-18)*4.3
            z=between(50,56)
            h=between(-.5,1.6)
            box(x,h-2,z,5.2,4,4,'172139')
            rect(x,h-1.09,z-2.03,5.12,.78,'0b1021')
            rect(x,h-1.85,z-2.05,5.15,.082,'579099')
            if not eco:
                for k in range(7):
                    tint=['cf9262','6ed5ed','507793','113250','574360','24324c'][(k*j+3*k+s)%6]
                    rect(x+(k-3)*.65,h-1.09,z-2.08,.54,.45,tint,GLOW)
                if j%3==0:
                    box(x,h+.84,z-1.92,.094,1.9,.15,'697795')
                    box(x,h+1.79,z-2.,.48,.21,.3,'ffcf9c',GLOW)
            rect(x,h-.25,z-2.1,between(.19,3.8),.093,pick(['fb9961','738ffc','6ef9fa']),GLOW)
        if s in (2,0):
            bridge()
        if s==2:
            tower()
        # Extend the quays to the waterline and give the reflections
        # a varied field of warm/cool light below the railway.
        box(0,-2.36,45.8,94,1.18,3.8,'121932')
        for k in range(-19,20):
            rect(k*2.37,-2.02,43.81,.71,.084,'f59752' if k%4 else 'a2f9fa',GLOW)
    # Nearby light gantries and architectural fins frame views of the port.
    for s in range(8):
        face(s*pi/4)
        for sign in (-1,1):
            a=5.16*sign
            b=a+sign*2.3
            for offset in (-.17,.17):
                beam((a+offset,-2,14),(b+offset,6.25,14),.102,'354267',IRON)
            beam((a,.1,13.97),(b,6.14,13.97),.065,'59edfc' if s%2 else 'f05587',GLOW)
            box(a+.41*sign,1.23,13.93,.84,3.,.84,'14243d',IRON)
            for k in range(7):
                rect(a+.41*sign,.56+k*.28,13.47,.74,.032,'568299',GLOW)
            for k in range(4):
                x=b+k*.33*sign
                box(x,6.21,14,.32,.153,.65,'91ddfd',GLOW)
        if s%2:
            box(0,6.25,14,14.7,.45,.51,'17293f')
            rect(0,6.22,13.7,13.9,.05,'70b2ff',GLOW)
    face(0)
    quad((-175,-2.61,-175),(175,-2.61,-175),(175,-2.61,175),(-175,-2.61,175),'1e425c',RIVER)


def roof(x,y,z,w,d):
    # Curved flared eaves with deep overhangs and gilded ridge terminals.
    def ring(t):
        span=w*(1-.42*t)
        run=d*(1-.87*t)
        return [(x+u*span, y+1.72*t**1.57+.63*abs(u)**4*(1-t), z+v*run)
                for v in (-1,1) for u in (-1,-.8,-.52,0,.52,.8,1)]
    for j in range(3):
        a,b=ring(j/3),ring((j+1)/3)
        for k in list(range(6))+list(range(7,13)):
            quad(a[k],a[k+1],b[k+1],b[k],'2c4443',ROOF)
            if j==0:
                quad(a[k],a[k+1],(a[k+1][0],a[k+1][1]-.21,a[k+1][2]),
                     (a[k][0],a[k][1]-.21,a[k][2]),'a33720',TIMBER)
                beam(a[k],a[k+1],.047,'eabe66',GILT)
        for k in (0,6):
            quad(a[k],a[k+7],b[k+7],b[k],'47595a',ROOF)
    box(x,y+1.75,z,1.28*w,.24,.31*d,'6d3420',TIMBER,True)
    box(x,y+1.92,z,1.25*w,.076,.31*d,'e0a13d',GILT,True)
    for s in (-.57,0,.57):
        lathe(x+s*w,z,[(y+1.96,.21,'',0),(y+2.18,.24,'bf8537',GILT),(y+2.68,.016,'f6cc52',GILT)],8)


def dzong(x,y,z,w,n):
    box(x,y+1.14,z,w,2.41,w*.73,'eee0c2',back=True)
    for f in range(n):
        h=y+2.29+f*3.71
        v=z-w*.365
        box(x,h+1.23,z,w,2.5,w*.73,'982f1c',TIMBER,True)
        box(x,h+.24,z,w+.14,.29,w*.73+.12,'a14b1e',TIMBER,True)
        box(x,h+.47,z,w+.22,.094,w*.73+.24,'ecaa42',GILT,True)
        for j in range(-2,3):
            px=x+j*w*.186
            rect(px,h+1.37,v-.12,w*.15,1.51,'331e20')
            rect(px,h+1.35,v-.15,w*.13,1.17,'291e1a' if j%2 else 'a3692b',GLASS)
            box(px,h+1.9,v-.17,w*.175,.33,.23,'c5652c',TILE)
            for k in range(-2,3,2 if eco else 1):
                rect(px+k*w*.024,h+1.19,v-.22,.047,1.1,'8f5429',TIMBER)
            box(px,h+.66,v-.19,w*.17,.12,.24,'e1bc6c')
        for j in range(-5,6):
            box(x+j*w*.098,h+2.27,v-.22,.156,.52,.8,'72312b')
            rect(x+j*w*.098,h+2.26,v-.632,.137,.16,'dba639',GILT)
        roof(x,h+2.59,z,w*.71,w*.55)
        w*=.79


def forest_texture():
    # Build a small cutout atlas of needled branches at print resolution.
    from PIL import Image, ImageDraw
    rng=random.Random(384)
    u=rng.uniform
    image=Image.new("L",(2048,2048))
    draw=ImageDraw.Draw(image)
    for i in range(4):
        x=i*512+256
        draw.line((x,2047,x,48),82,7)
        for j in range(195):
            t=j/195
            y=1910-t*1880
            d=(-1 if j%2 else 1)*u(.39,1)*(1-t)**.74*215
            h=u(-.47,.62)*abs(d)-13
            tint=rng.randint(70,170)
            for k in range(20):
                f=k/20
                a=x+f*d
                b=y+h*f+abs(d)*.11*sin(f*pi)
                scale=3+abs(d)*.28*(1-f*.67)
                e=a+u(-.42,1.05)*scale
                g=b+u(-1.1,.83)*scale
                draw.line((a,b,e,g),tint,5)
                for l in range(8):
                    m=l/8
                    v=a+(e-a)*m
                    w=b+(g-b)*m
                    draw.line((v,w,v+u(-11,11),w+u(-15,8)),tint+rng.randint(-9,55),3)
    (out/'pine.raw').write_bytes(image.resize((1024,1024),Image.Resampling.LANCZOS).tobytes())


def fir(x,y,z,h):
    i=rand.randrange(4)
    col=pick(['245947','234539','386649','1c4436'])
    for a in [between(-.36,.36),between(1.2,1.9)]:
        dx=cos(a)*h*.152
        dz=sin(a)*h*.152
        quad((x-dx,y,z-dz),(x+dx,y,z+dz),(x+dx,y+h,z+dz),(x-dx,y+h,z-dz),
             col,PINE,[(i*.25,1),((i+1)*.25,1),((i+1)*.25,0),(i*.25,0)])


def bhutan():
    if not eco:
        forest_texture()
    for i in range(8):
        face(i*pi/4)
        box(0,-.8,11.91,10.05,3.6,1.21,'c8b596',back=True)
        for y,c in ((1.02,'9a3530'),(1.27,'452821')):
            box(0,y,11.91,10.06,.22,1.54,c,TIMBER,True)
        for side in (-1,1):
            # Whitewashed corner chortens with stepped plinths.
            x=side*4.82
            for y,w,c in ((1.38,1.04,'eacbae'),(1.61,.91,'fce8ce'),(1.8,.82,'9e4236')):
                box(x,y,11.67,w,.22,w,c,back=True)
            lathe(x,11.67,[(1.91,.28,'',0),(2.21,.36,'f3e9ce',0),(2.44,.32,'fde8d3',0),
                          (2.47,.36,'b95424',TIMBER),(2.53,.32,'f1a339',GILT),
                          (2.57,.14,'b74c28',TIMBER),(2.99,.052,'db9537',GILT),(3.1,.008,'ffe6aa',GILT)],8)
        if i%2:
            dzong(.4,-1.23,19.1,7.61,3 if i in (3,7) else 2)
        else:
            for k in (-1,1):
                for j in range(3):
                    fir((4.92+between(-1.6,1.3))*k,-2.,between(13.71,17.),between(5,11))
                lathe(k*3.89,11.52,[(1.26,.105,'',0),(5.87,.064,'714124',TIMBER),(6.13,.14,'e4a241',GILT),(6.33,.012,'edc99a',GILT)],7)
                rect(k*3.89,4.23,11.48,.57,2.95,'e8a234' if k<0 else 'be311a',TILE)
            garland(-3.89,3.89,5.42,11.51,1.56,22,['195983','db4032','e6e3c9','dfa22c','1e8173'])
        for j in range(7 if eco else 13):
            fir(between(-14,14),-9.,between(24,38),between(10,20))


def bake(name):
    target=out/(name+('_eco' if eco else ''))
    xyz=np.array([f[0] for f in faces],np.float32)
    center=xyz.mean(axis=1)
    n=np.cross(xyz[:,1]-xyz[:,0],xyz[:,3]-xyz[:,0])
    n/=np.maximum(1e-7,np.linalg.norm(n,axis=1)[:,None])
    dot=(n*(center-[0,1.8,0])).sum(axis=1)
    n[dot>0]*=-1
    norm=np.repeat(n,4,0)
    pts=xyz.reshape(-1,3)
    rgb=np.repeat(np.array([list(bytes.fromhex(f[1])) for f in faces],np.float32)/255,4,0)
    kind=np.repeat([f[2] for f in faces],4)
    flat=np.asarray([f[3] for f in faces],np.float32).reshape(-1,2)
    if name!='tokyo':
        # Static sun projection and cosine-weighted two-radius sky occlusion.
        scene=EmbreeScene()
        opaque=xyz[~np.isin(kind[::4],[PINE,CLOTH])]
        mesh=TriangleMesh(scene,np.ascontiguousarray(opaque[:,[0,1,2,2,3,0],:].reshape(-1,3,3)))
        start=np.ascontiguousarray(pts*.96+np.repeat(center,4,0)*.04+norm*.021,np.float32)
        sky=np.zeros(len(start))
        for i in range(24):
            y=(i+.5)/12-1
            r=sqrt(1-y*y)
            d=np.tile([r*cos(i*2.4),y,r*sin(i*2.4)],(len(pts),1)).astype('f')
            weight=(norm*d).sum(axis=1)
            d[weight<0]*=-1
            dist=scene.run(start,d,query='DISTANCE')
            sky+=abs(weight)*(.62*np.exp(-dist/.6)+.38*np.exp(-dist/3.6))
        rgb*=np.clip(1.-sky[:,None]*.064,.36,1.)
        if not eco:
            size=1536
            proj=np.empty((size,size,3),'f')
            proj[:,:,0]=np.linspace(-36,36,size)+SUN[0]*32
            proj[:,:,1]=32
            proj[:,:,2]=np.linspace(-36,36,size)[:,None]+SUN[2]*32
            p=proj.reshape(-1,3)
            d=np.tile(-np.array(SUN,'f'),(len(p),1))
            h=32-scene.run(p,d,query='DISTANCE')
            np.clip((h+4)*8,0,255).astype('u1').tofile(str(out/name)+'.sun')
    if name=='tokyo' and not eco:
        # Capture the actual illuminated towers from the waterfront for
        # the moving surface. Rays below the skyline return deep blue.
        scene=EmbreeScene()
        mesh=TriangleMesh(scene,np.ascontiguousarray(xyz[:,[0,1,2,2,3,0],:].reshape(-1,3,3)))
        ang=np.linspace(-pi,pi,2048)
        d=np.empty((384,2048,3),'f')
        d[:,:,0]=np.sin(ang)
        d[:,:,1]=np.linspace(0, .66,384)[:,None]
        d[:,:,2]=np.cos(ang)
        rays=d.reshape(-1,3)
        p=np.zeros_like(rays)
        p[:,1]=-2.48
        ids=scene.run(p,rays,query='INTERSECT')
        idx=np.maximum(0,ids//2)*4
        c=rgb[idx]*np.where((kind[idx]==GLOW)[:,None],1.45,.64)
        c[(kind[idx]==CITY)&(np.random.default_rng(42).random(len(ids))<.143)]=[.67,.75,.88]
        c[ids<0]=[.07,.15,.34]
        haze=gaussian_filter(c.reshape(384,2048,3),(.91,2.1,0))
        np.clip(haze*255,0,255).astype('u1').tofile(str(out/name)+'.water')
    # Pack four vertices per face. Split large models by sector for culling.
    angles=np.arctan2(center[:,0],center[:,2])
    sector=np.floor((angles+pi/8)*4/pi).astype(int)%8
    sector[np.array([f[2]==RIVER for f in faces])]=8
    code=np.column_stack((rgb,kind/16))
    with open(str(target)+'.bin','wb') as file:
        for i in range(9):
            use=np.repeat(sector==i,4)
            np.array([use.sum()],'<i4').tofile(file)
            for data in (pts,norm,code,flat):
                data[use].astype('<f4').tofile(file)
    print(target,len(faces)*2,'triangles',flush=True)


for name,build in [('praca',praca),('tokyo',tokyo),('bhutan',bhutan)]:
    if len(sys.argv)>2 and name not in sys.argv[2:]:
        continue
    for eco in [False,True]:
        faces.clear()
        rand.seed(1583)
        build()
        bake(name)
