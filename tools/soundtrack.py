"""Render a 32-bar original synth loop at 128 BPM."""
from pathlib import Path
import subprocess
import numpy as np
rate=32000
beat=60/128
length=int(rate*beat*128)
mix=np.zeros(length,dtype=np.float32)
rng=np.random.default_rng(300)
def add(start,samples):
    pos=int(start*beat*rate)%length
    n=min(len(samples),length-pos)
    mix[pos:pos+n]+=samples[:n]
    mix[:len(samples)-n]+=samples[n:]
def voice(start,key,beats,vol,kind):
    t=np.arange(int(beats*beat*rate))/rate
    f=440*2**((key-69)/12)
    a=t*f*np.pi*2
    if kind=='pad':
        s=np.sin(a)+np.sin(a*1.004)*.68+np.sin(a*2)*.3
        env=np.sin(np.linspace(0,np.pi,len(t)))**1.7
    elif kind=='bass':
        s=np.tanh(np.sin(a)*1.8+np.sin(a*2)*.6+np.sin(a*3)*.28)
        env=np.exp(-t*5)
    else:
        s=np.sin(a+.67*np.sin(a*2)*np.exp(-t*7))+np.sin(a*2)*.23
        env=np.exp(-t*6)
    add(start,vol*env*s*np.clip(t*160,0,1)*np.clip((t[-1]-t)*90,0,1))
for bar in range(32):
    root,third=[(38,3),(34,4),(41,4),(36,4),(38,3),(34,4),(31,3),(36,4)][bar%8]
    chord=[root+12,root+12+third,root+19,root+26]
    for key in chord:
        voice(bar*4,key,5,.056,'pad')
    for j in range(16):
        at=bar*4+j*.25
        if j in [0,6,8,11] or (bar%8==7 and j in [13,14]):
            t=np.arange(9800)/rate
            add(at,np.sin(2*np.pi*(t*48-3.2*np.exp(-t*54)))*np.exp(-t*15)*.46)
        if j in [4,12] and bar>=2:
            t=np.arange(7400)/rate
            add(at,(rng.normal(size=len(t))*.12+.16*np.sin(t*1180))*np.exp(-t*19))
        if j%2==0 or (bar%4==3 and j>12):
            t=np.arange(2600)/rate
            add(at,np.diff(rng.normal(size=len(t)+1))*np.exp(-t*65)*(.036 if j%4 else .012))
        if j in [0,3,6,8,10,12,14]:
            voice(at,root+(12 if j in [3,10] else 0),.48,.18,'bass')
        if j%2==1:
            key=chord[[0,1,2,1,3,2,1,2][j//2]]+12
            voice(at,key,.95,.066,'arp')
            voice(at+.75,key,.9,.031,'arp')
        if 8<=bar<28 and j in [0,6,10]:
            lead=[74,72,69,67,65,69,70,72,77,76,72,69,67,64,67,69,74,76,77,81,79,77,74,72]
            key=lead[(bar%8)*3+[0,6,10].index(j)]
            voice(at,key,1.55,.12,'lead')
            voice(at+.75,key,1.4,.05,'lead')
path=Path(__file__).resolve().parents[1]/'assets/jetstream.ogg'
subprocess.run(['ffmpeg','-loglevel','error','-f','f32le','-ar',str(rate),'-ac','1','-i','-','-c:a','libvorbis','-q:a','4','-y',str(path)],input=np.tanh(mix*1.45).astype('<f4').tobytes(),check=True)
