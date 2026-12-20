"""Generate the original star field and planet texture with NumPy and Pillow."""
from pathlib import Path
import numpy as np
from PIL import Image

rng = np.random.default_rng(81)
w, h = 1800, 1125
y, x = np.mgrid[:h,:w].astype('f')
def noise(n):
    layer = rng.normal(size=(n, int(n*1.6))).astype('f')
    return np.array(Image.fromarray(layer).resize((w,h), Image.Resampling.BICUBIC))
cloud = sum(noise(4*2**i)*0.65**i for i in range(9))
stripe = np.exp(-((x+1.42*y-1310+82*cloud)/360)**2)
gas = np.exp(cloud*.62)*stripe
def rgb(v, col):
    return v[:,:,None]*np.array(col,dtype='f')
sky = rgb(1+0.09*cloud,[5,10,20])+rgb(gas,[10,21,36])+rgb(np.exp(-((x-470)**2+(y-440)**2)/300**2),[12,27,51])
sky += rgb(gas*np.clip(x/w-.2,0,1),[33,-6,9])
for _ in range(3500):
    a,b = rng.integers(4,w-4),rng.integers(4,h-4)
    size = rng.choice([.4,.65,1,1.3], p=[.48,.39,.11,.02])
    star = np.exp(-((x[b-3:b+4,a-3:a+4]-a)**2+(y[b-3:b+4,a-3:a+4]-b)**2)/size**2)
    sky[b-3:b+4,a-3:a+4] += rgb(star,[181,218,255])*rng.uniform(.16,1.0)
dist = np.hypot(x-1780,y-1490)-1050
glow = np.exp(-((x-1120)/540)**2)
sky = np.where((dist<0)[:,:,None],rgb(1+cloud*.12,[5,10,22])+rgb(np.exp(np.minimum(0,dist/120))*glow*(1+cloud*.18),[28,42,78]),sky)
sky += rgb(glow*(.55*np.exp(-abs(dist)/53)+.9*np.exp(-abs(dist)/5)),[71,143,212])
Image.fromarray(np.uint8(np.clip(sky,0,255))).save(Path(__file__).resolve().parents[1]/'sky.png')
