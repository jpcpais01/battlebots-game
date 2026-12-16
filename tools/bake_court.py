"""Pack tileable granular relief, hardwood grain and worn metal into a shared map."""
import numpy as np
from scipy.ndimage import gaussian_filter
from PIL import Image

rng=np.random.default_rng(6259)
n=1024
y,x=np.mgrid[:n,:n]/n
tau=2*np.pi


def noise(dx,dy):
    field=gaussian_filter(rng.normal(size=x.shape),(dy,dx),mode='wrap')
    return field/field.std()


def gradient(field,bump):
    return field+np.roll(field,1,1)*bump-np.roll(field,-1,0)*bump


def sand():
    # Scattered stones with a lip and a shallow directional depression.
    field=noise(1,1)*.059+noise(4,4)*.03+noise(12,12)*.024+noise(59,59)*.045
    for _ in range(6700):
        i,j=rng.integers(0,n,2)
        r=min(int(rng.exponential(1.05))+1,6)
        a,b=np.mgrid[-r:r+1,-r:r+1]
        field[(i+a)%n,(j+b)%n]+=np.exp(-2.*(a*a+b*b)/r**2)*rng.uniform(-.39,.31)
    return gradient(field,.97)+.5


def oak():
    u=y+noise(86,28)*.0032+noise(49,4)*.0011
    for _ in range(19):
        a,b=rng.uniform(size=2)
        d=((x-a+.5)%1-.5)**2+(((y-b+.5)%1-.5)*2.6)**2
        u+=.0052*np.exp(-d/.0011)
    g=np.sin(82*tau*u+1.23*np.sin(11*tau*x)+noise(42,5)*1.32)
    return .503+g*.082+.072*noise(38,1.3)+.046*noise(8,.72)+.08*noise(81,11)+.046*noise(2,.32)


def steel():
    a=.48+.048*noise(6,.44)+.034*noise(.51,.68)+.076*noise(28,39)
    for _ in range(5800):
        x0,y0=rng.integers(0,n,2)
        l=min(int(rng.exponential(22))+2,127)
        t=np.arange(l)
        u=rng.normal()*.58
        a[(x0+t)%n,(y0+(u*t).astype(int))%n]+=rng.uniform(-.34,.31)*np.sin(t*np.pi/l)
    return a


if __name__=='__main__':
    data=np.stack((sand(),oak(),steel()),axis=2)
    Image.fromarray(np.uint8(np.clip(data*255,0,255))).save('venues/relief.jpg',quality=95,subsampling=0)
