"""Render the campaign's original stereo synth score. Requires NumPy, SciPy and FFmpeg."""
from functools import lru_cache
from pathlib import Path
from subprocess import run
import numpy as np
from scipy.signal import butter, sosfilt

RATE = 32000
TAU = 2 * np.pi
ROOT = Path(__file__).resolve().parents[1] / "assets" / "score"
ROOT.mkdir(exist_ok=True)

def filter_audio(wave, limit, band="lowpass"):
    return sosfilt(butter(2, limit, fs=RATE, btype=band, output="sos"), wave)

def envelope(t, attack, decay):
    return np.clip(t/attack, 0, 1) * np.clip((t[-1]-t)/decay, 0, 1)

@lru_cache(maxsize=800)
def render(name, key, samples):
    t = np.arange(samples) / RATE
    a = 440 * 2**((key-69)/12) * TAU * t
    # Two-operator voices. The modulation envelope decays separately from
    # the carrier. Slow vibrato and the initial glide follow a tracker tick.
    tick = np.floor(t*69.5)/69.5
    vib = np.sin(TAU*5.25*tick)*np.minimum(.084,tick*.24)
    def fm(phase, ratio, index):
        return np.sin(phase + index*np.sin(phase*ratio))
    if name == "glass":
        fm = 2.18*np.sin(a*2.002)*np.exp(-t*11)
        s = np.sin(a+fm) + .24*np.sin(a*3.01) + .11*np.sin(a*.5)
        s *= np.exp(-3.9*t) * envelope(t, .006, .15)
    elif name == "air":
        slow = np.sin(1.17*t)
        s = fm(a+vib,.5,.70+slow*.24) + .49*fm(1.006*a+slow,2,.52)
        s *= np.sin(np.linspace(0,np.pi,samples))**1.25
    elif name == "cello":
        s = sum(np.sin(n*a+np.sin(t*27)*.10) / (n**1.24) for n in range(1,8))
        s += .5*np.sin(a*1.008) + .42*np.sin(a*.994)
        s *= envelope(t,.095,.2)
    elif name == "lead":
        u = a*(1-.043*np.exp(-33*t))+vib
        s = fm(u,2,1.43*np.exp(-6*t)+.54)+.54*fm(u*1.006,1,.76)
        s *= envelope(t,.012,.088)*np.exp(-.33*t)
    elif name == "bass":
        s = fm(a,2,2.58*np.exp(-22*t)+.47)+.39*fm(a*.5,3,.55)
        s = np.tanh(s*1.37)
        s *= np.exp(-2*t)*envelope(t,.009,.056)
    elif name == "brass":
        u = a + .15*np.sin(t*28)
        s = fm(u,1.0,1.9*np.exp(-4*t)+.68)+.42*fm(a*1.006,.5,.75)
        s *= np.exp(-1.8*t)*envelope(t,.055,.09)
    elif name == "pluck":
        s = fm(a,3,2.01*np.exp(-12*t))+.39*fm(a*1.994,2,.48)
        s *= np.exp(-8*t)*envelope(t,.003,.083)
    return s.astype("float32")

class Score:
    def __init__(self, bars, bpm, seed):
        self.bpm = bpm
        self.unit = 60/bpm
        self.frames = round(bars*4*self.unit*RATE)
        self.mix = np.zeros((self.frames,2),np.float32)
        self.verb = np.zeros_like(self.mix)
        self.rng = np.random.default_rng(seed)

    def add(self, beat, samples, level, pan=0, send=0):
        j = round(beat*self.unit*RATE) % self.frames
        n = len(samples)
        mono = samples * level
        stereo = mono[:,None] * np.sqrt([1-pan,1+pan])
        stop = min(n,self.frames-j)
        self.mix[j:j+stop] += stereo[:stop]
        if send:
            self.verb[j:j+stop] += stereo[:stop]*send
        if stop<n:
            self.mix[:n-stop] += stereo[stop:]
            self.verb[:n-stop] += stereo[stop:]*send

    def note(self, beat, key, length, level, voice, pan=0, send=.28):
        s = render(voice,key,int(self.unit*RATE*length))
        self.add(beat,s,level,pan,send)

    def drum(self, beat, voice, vol=1):
        length = {"kick":.52,"snare":.36,"hat":.17,"splash":1.6,"tom":.65,"rise":2.0}[voice]
        t = np.arange(int(length*RATE))/RATE
        noise = self.rng.standard_normal(len(t))
        if voice=="kick":
            s = np.sin(TAU*(t*48-3.6*np.exp(-t*52))) * np.exp(-t*10)
            self.add(beat,s,.50*vol)
        elif voice=="snare":
            s = .64*filter_audio(noise,6000)+.5*np.sin(1140*t)
            self.add(beat,s*np.exp(-17*t),.27*vol,-.10,.52)
        elif voice=="tom":
            s = np.sin(TAU*(t*91-2*np.exp(-t*25))) * np.exp(-8*t)
            self.add(beat,s,.32*vol,.34,.44)
        else:
            s = filter_audio(noise,6500,"highpass")
            if voice=="rise":
                self.add(beat-length/self.unit,s*(t/length)**3,.063*vol,-.3,.6)
            else:
                self.add(beat,s*np.exp(-(4 if voice=="splash" else 47)*t),.079*vol,.3,.33)

    def export(self, name):
        # Circular taps keep the end of each phrase ringing across the loop point.
        wet = filter_audio(self.verb.T,4900).T.astype(np.float32)
        for i,seconds in enumerate([.043,.071,.118,.179,.268,.341,.471,.613,.823,.988,1.301,1.671,2.102]):
            self.mix += np.roll(wet[:,::-1] if i%2 else wet,round(RATE*seconds),axis=0)*(.26*.87**i)
        x = self.mix.astype(float)
        x -= x.mean(axis=0)
        x = .96*np.tanh(x*(.207/np.sqrt(np.mean(x*x))))
        # Taper both edges for 3 ms before Vorbis encoding so a sharp first
        # transient cannot turn into a click on wrap or transport restart.
        ramp = (.5-.5*np.cos(np.linspace(0,np.pi,round(RATE*.003))))[:,None]
        x[:len(ramp)] *= ramp
        x[-len(ramp):] *= ramp[::-1]
        print(name, "RMS",round(np.sqrt(np.mean(x*x)),3),"peak",round(abs(x).max(),3), flush=True)
        run(["ffmpeg","-loglevel","error","-f","f32le","-ar",str(RATE),"-ac","2","-i","-","-c:a","libvorbis","-q:a","4","-y",str(ROOT/(name+".ogg"))],input=x.astype("<f4").tobytes(),check=True)
        render.cache_clear()

def opening():
    s = Score(24,84,184)
    progression = [(38,3),(34,4),(41,4),(36,4),(38,3),(34,4),(31,3),(33,4)]
    theme = [(0,69,1.7),(1.75,76,.55),(2.5,77,2.25),(5,74,1.2),(6.5,72,1.2),
             (8,69,1.48),(9.5,65,1.5),(11,67,1.2),(12.25,64,1.1),(14,60,1.48)]
    for i in range(24):
        root,third = progression[i%8]
        p = i*4
        harmony = [root+12,root+12+third,root+19,root+24]
        s.note(p-.6,root,5.4,.075,"air",-.15,.5)
        for j,key in enumerate(harmony):
            s.note(p-.75,key,5.65,.065,"air",(-1)**j*.51,.73)
        for j,k in enumerate([0,2,3,1,2,1]):
            s.note(p+[0,.75,1.5,2,2.75,3.5][j],harmony[k]+12,2.35,.070,"glass",.40*(-1)**j,.9)
        if 4<=i<20:
            s.note(p,root,3.95,.058,"cello",.2,.55)
            s.drum(p,"kick",.39)
            s.drum(p+2.75,"tom",.25)
        if i in [4,8,12,16]:
            for pos,key,length in theme:
                s.note(p+pos,key,length,.066,"lead",0,.89)
                s.note(p+pos+.75,key,length,.015,"lead",.65,.51)
        if i%8==7:
            s.drum(p+4,"rise",.63)
    s.export("daybreak")


def action(index):
    name, bpm = [("crucible",116),("nightfall",134),("siege",152)][index]
    s = Score(32,bpm,701+index)
    roots = [
        [(35,3),(35,3),(31,4),(33,4),(35,3),(38,4),(31,4),(30,4)],
        [(37,3),(33,4),(40,4),(35,4),(37,3),(35,4),(33,4),(35,4)],
        [(38,3),(34,4),(31,3),(33,4),(38,3),(36,4),(34,4),(33,4)]
    ][index]
    themes = [
        [71,66,64,62,66,62,59,62,67,69,67,62,64,61,64,66],
        [80,76,73,80,81,76,73,69,71,73,76,80,78,75,71,75],
        [74,69,77,76,74,70,65,69,67,70,74,79,81,76,73,69]
    ][index]
    for bar in range(32):
        p = bar*4
        root, third = roots[bar%8]
        chord = [root+12,root+12+third,root+19,root+24]
        quiet = 16<=bar<20
        full = 4<=bar<16 or bar>=20
        for i,key in enumerate(chord):
            s.note(p-.52,key,5.5,.043,"air",.6*(-1)**i,.44)
        if bar%8 == 0:
            s.drum(p,"splash",.85)
            s.drum(p,"rise",.87)
        if quiet:
            s.note(p,root,4.3,.14,"cello",-.18,.59)
        else:
            for step in [[0,3,6,8,11,13],[0,4,8,12],[0,6,8,10,14]][index]:
                s.drum(p+step*.25,"kick",.97 if step%4==0 else .69)
            for step in ([8] if index==0 else [4,12]):
                s.drum(p+step*.25,"snare",.81)
            for step in range(16):
                if step%2 or (step>11 and bar%4==3):
                    s.drum(p+step*.25,"hat",.82 if step%4==3 else .42)
            if bar%4==3:
                for step in [10,13,15]:
                    s.drum(p+step*.25,"tom",.71)
            for step in [[0,3,6,8,11,14],[2,6,7,10,14],[0,2,4,6,8,10,12,14]][index]:
                s.note(p+step*.25,root+(12 if step in [6,14] else 0),.49,.21,"bass",0,.04)
        if index==0:
            for step in [0,6,11]:
                for key in [root+12,root+19]:
                    s.note(p+step*.25,key,.86,.079,"brass",-.18,.37)
        elif index==1:
            for step in [2,6,10,14]:
                for key in chord:
                    s.note(p+step*.25,key+12,.43,.047,"pluck",.16,.35)
        else:
            for step in [0,3,6,10,12]:
                s.note(p+step*.25,chord[[0,2,0,1][step%4]],.68,.089,"brass",-.28,.38)
        if full:
            for i,at in enumerate([[0,1.5,2.5,3],[0,.75,1.5,3],[0,1,1.75,2.5]][index]):
                key = themes[bar%4*4+i]
                if bar>=24 and i==3:
                    key = chord[bar%3]+24
                duration = [.95,.85,.68,1.06][i]
                s.note(p+at,key,duration,.081 if index==1 else .069,"lead",.10,.44)
                s.note(p+at+.75,key,duration,.023,"lead",-.48,.37)
        if quiet or full or index==1:
            for j,i in enumerate([0,2,1,3,1,2,3,2]):
                key = chord[i]+(24 if j%4==2 else 12)
                s.note(p+j*.5,key,1.02,.064 if quiet else .043,"glass" if index==1 else "pluck",.39*(-1)**j,.61)
    s.export(name)


def updraft():
    """Two calls and a longer answer, with a second melody on the return."""
    s = Score(48,126,151)
    roots = [(40,3),(36,4),(43,4),(38,4),(40,3),(36,4),(33,3),(35,4)]
    phrases = [
        [(0,71,.64),(.75,76,1.1),(2.0,79,.52),(2.75,78,.52),(3.5,76,1.4),(5,72,.68),(6,71,.5),(6.75,67,1.25)],
        [(0,67,.49),(.5,71,.50),(1,74,1.42),(2.75,76,.48),(3.5,78,1.5),(5,74,.93),(6,69,1.18)],
        [(0,71,.65),(.75,76,.97),(2,79,.64),(2.75,83,.58),(3.5,84,1.17),(5,83,.51),(5.75,79,1.01),(7,76,.86)],
        [(0,76,.46),(.5,72,.52),(1,69,1.23),(2.5,71,.62),(3.5,75,1.8),(5.5,71,.88),(7,75,.55)]
    ]
    for bar in range(48):
        p = bar*4
        root,third = roots[bar%8]
        chord = [root+12,root+12+third,root+19,root+24]
        quiet = 24<=bar<28 or bar>=44
        for j,key in enumerate(chord):
            s.note(p-.56,key,5.4,.037,"air",.47*(-1)**j,.57)
        if bar%8==0:
            s.drum(p,"splash",.7)
            s.drum(p,"rise",.65)
        for j in [0,3,4,6,8,11,12,14]:
            s.note(p+.25*j,root-12+(12 if j in [3,11,14] else 0),.43,.198 if not quiet else .113,"bass",0,.09)
        if not quiet:
            for j in [0,6,8,11] if bar%2==0 else [0,3,8,10]:
                s.drum(p+.25*j,"kick",.86)
            for j in [4,12]:
                s.drum(p+.25*j,"snare",.89)
            if bar%4==3:
                for j in [10,13,14,15]:
                    s.drum(p+.25*j,"tom",.57)
            for j in range(0,16,2):
                s.drum(p+j*.25,"hat",.86 if j%4 else .48)
        for j,k in enumerate([0,2,3,1,2,1,3,2]):
            key = chord[k]+(12 if bar<24 else 0)
            s.note(p+.5*j+.25,key,.70,.074,"pluck",.47*(-1)**j,.46)
        if bar%2==0 and 4<=bar<44 and not quiet:
            for pos,key,length in phrases[(bar//2)%4]:
                s.note(p+pos,key,length,.132,"lead",0,.35)
                s.note(p+pos+.75,key,length,.032,"lead",.43,.45)
        if 16<=bar<32 or bar>=40:
            for j,k in enumerate([0,2,1,3]):
                s.note(p+j+.25,chord[k],.9,.092,"brass",-.28,.38)
        if quiet:
            for j,k in enumerate([1,2,3,0]):
                s.note(p+j,chord[k]+12,1.85,.091,"glass",-.19,.8)
    s.export("updraft")



def convoy(escort):
    """A lifeboat call in 3+3+2 or a motoric minefield ostinato."""
    s = Score(24, 144 if escort else 128, 909 if escort else 434)
    chords = ([(40,3),(36,4),(41,4),(35,4),(40,3),(43,4),(38,4),(35,4)] if escort else
              [(38,3),(34,4),(41,4),(36,4),(43,3),(38,3),(34,4),(33,4)])
    response = ([71,72,71,67,66,63,59,66,67,71,74,78,76,75,71,75] if escort else
                [69,74,81,77,74,72,69,67,70,74,77,79,81,76,73,69])
    for bar in range(24):
        r, third = chords[bar%8]
        p = bar*4
        if bar%8==0:
            s.drum(p,"splash",.79)
            s.drum(p,"rise",.58)
        chord = [r+12,r+12+third,r+19,r+24]
        s.note(p,r if escort else r+12,4.1,.086,"cello",-.15,.37)
        for j,k in enumerate(chord):
            s.note(p-.57,k+12,5.5,.034,"air",.55*(-1)**j,.51)
        for j in ([0,3,7,10,13] if escort else [0,6,12]):
            s.drum(p+j*.25,"kick",.89)
            s.note(p+j*.25,r,.8,.186,"bass",0,.06)
        for j in ([4,12] if escort else [8]):
            s.drum(p+j*.25,"snare",.81)
        for i in range(8):
            s.drum(p+i*.5+.25,"hat",.75 if i%2 else .4)
            key = chord[[0,1,2,3,0,2,1,2][i]]
            s.note(p+i*.5,key+(12 if not escort else 0),.75,.061,
                   "pluck" if escort else "glass",.46*(-1)**i,.48)
        if bar%4==3:
            for i in [9,10,13,15]:
                s.drum(p+i*.25,"tom",.66)
        if bar>=4 and not 12<=bar<=13:
            for i in [0,1]:
                key = response[bar%8*2+i]
                beat = p+(1.5 if i else 0.0)
                s.note(beat,key,1.45 if not i else 2.4,.096,"lead",.06,.53)
                s.note(beat+.75,key-12,1.4,.062,"brass",-.37,.42)
        if bar>=12:
            for j in [0,6,12]:
                for key in [r+19,r+24]:
                    s.note(p+j*.25,key,.73,.047,"brass",.35,.23)
    s.export("pursuit" if escort else "shelter")


if __name__ == "__main__":
    opening()
    updraft()
    for theme in range(3):
        action(theme)
    convoy(False)
    convoy(True)
