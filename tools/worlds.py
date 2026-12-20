"""Build the seamless terrain, distant city and orbital scenery for the three routes."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import map_coordinates, gaussian_filter

out = Path(__file__).resolve().parents[1] / "assets"
out.mkdir(exist_ok=True)
rng = np.random.default_rng(473)
w,h = 1080, 1620
y,x = np.mgrid[:h,:w].astype('f')
def noise(n):
    return map_coordinates(rng.normal(size=(3*n,2*n)).astype('f'),(y*(3*n/h),x*(2*n/w)),order=3,mode='grid-wrap')
def color(weight, rgb):
    return weight[:,:,None]*np.array(rgb,dtype='f')
def image(layer):
    return Image.fromarray(np.clip(layer,0,255).astype('uint8'))
def emit(a,name):
    a.save(out / (name+'.webp'),quality=92,method=5)
f = sum(noise(2**i)*.61**i for i in range(8))
d = sum(noise(2**i)*.72**i for i in range(9))
t = y*(2*np.pi/h)
# A band of ionized dust over the rotating planet.
band = np.exp(-((x-460-290*np.sin(t)+66*f)/265)**2)
light = band*np.exp(.56*d)
sky = color(1+f*.2,[6,13,28])+color(light,[9,21,33])+color(np.exp(.68*f)*band,[10,7,20])
for j in range(3600):
    u,v = rng.integers(2,w-2),rng.integers(2,h-2)
    sky[v,u] += rng.uniform(35,205)*np.array([.64,.82,1])
    if j%27==0:
        sky[v-2:v+3,u]+= [22,36,48]
        sky[v,u-2:u+3]+= [22,36,48]
dist=np.hypot(x+530,y-825)-850
g = np.clip(-dist/380,0,1)
planet = color((1-g)**1.7*(.88+.09*f+.08*d),[22,59,107])+color(1+g,[4,7,15])
planet+=color((np.sin(t*34+d*.2+dist*.084)+1)*np.maximum(0,f*.45)*(.9-g),[13,22,32])
sky = np.where((dist<0)[:,:,None],planet,sky)
sky+=color(np.exp(-abs(dist)/27)*.48+np.exp(-abs(dist)/3)*.64,[72,151,201])
emit(image(sky),'orbit')
# Terraced canyon walls, shadowed gullies and glowing fissures.
river = abs(x-w/2+np.sin(3*t)*102+f*65+d*13)
banks = np.minimum(x,w-x)
height = (1-banks/510)*4.6+f*1.3+d*.32
steps = np.floor(height*1.75)/1.75
rough = steps+f*.44+d*.23
sx = rough-np.roll(rough,4,axis=1)
sy = rough-np.roll(rough,7,axis=0)
shade = np.clip(.5+sx*.6+sy*.7,.1,1.6)
wall = color(shade*(1+np.clip(height,-2,6)*.11),[37,19,20])+color(1+d*.13,[21,11,20])
gas = np.exp(-abs(river-58)/74)
magma = np.clip((57-river)/21-f*.33,0,1)*np.clip(.7+d*.29,.08,1.25)
wall+=color(gas,[43,10,2])+color(magma,[66,23,2])+color(np.exp(-abs(river-52)/3),[91,38,5])
wall+=color(np.clip(.25-abs(height-1.05),0,1)*np.clip(f*3,0,2),[118,37,0])
emit(image(wall),'fault')
# Lit districts around an elevated expressway.
city = Image.new('RGB',(w,h),(3,16,28))
p = ImageDraw.Draw(city)
for layer in range(3):
    for i in range(620):
        a,b=rng.integers(-20,w),rng.integers(-20,h)
        r,s=rng.integers(18,80),rng.integers(24,112)
        if layer>0 and abs(a-510)<145: continue
        c=int(rng.integers(11,21))+layer*6
        p.rectangle((a+10,b+10,a+r+14,b+s+9),(2,9,18))
        p.rectangle((a,b,a+r,b+s),(c//3,c+5,c+16),outline=(18,c+19,c+23))
        p.rectangle((a+4,b+4,a+r-5,b+s-5),(c//3,c,c+7))
        if i%5==0:
            p.rectangle((a+8,b+8,a+r-9,b+s-9),outline=(18,c+24,c+28))
        for j in range(0,r-5,6):
            if rng.random()<.44:
                p.line((a+j+2,b+2,a+j+5,b+2),[(40,152,147),(115,87,47),(32,67,75)][i%3],2)
        if i%9==0:
            p.ellipse((a+3,b+3,a+15,b+15),(6,18,28),outline=(21,117,131),width=2)
for base in [173,892]:
    for width,col in [(66,(4,12,20)),(49,(16,58,64)),(42,(5,21,30)),(3,(25,67,70))]:
        p.line((base,0,base,h),col,width)
    for j in range(0,h,14):
        c = (193,114,39) if j%42==0 else (67,153,172)
        p.line((base+10,j,base+10,j+6),c,2)
        p.line((base-10,j+4,base-10,j+8),c,2)
night=np.asarray(city)*.79+color(np.clip(f*.5,.08,1.35),[6,27,29])
night+=color(gaussian_filter(np.maximum(night[:,:,1]-60,0),7),[.16,1.42,1.7])
# Fade the ends of the district into clouds for a smooth looping transition.
fade=np.clip(np.minimum(y,h-1-y)/112,0,1)[:,:,None]
emit(image(night*fade+color(1+f*.21,[9,39,45])*(1-fade)),'city')
