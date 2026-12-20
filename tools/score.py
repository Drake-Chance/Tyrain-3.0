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
    from flight_band import SONGS
    for play in SONGS.values():
        play()
    convoy(False)
    convoy(True)
