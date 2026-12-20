"""Perform the hangar, main routes and boss cues with an original FM band.

Pitches are MIDI note numbers. One bar is four quarter notes. All the delay
lines, mixer automation and instrumental tails wrap at the last bar.
"""
from functools import lru_cache
from pathlib import Path
import re
from subprocess import PIPE, run

import numpy as np
from scipy.signal import butter, sosfilt

DEST = Path(__file__).resolve().parents[1] / "assets" / "score"
RATE = 32000
TAU = 2*np.pi
SONGS = {}


def piece(name):
    def register(play):
        SONGS[name] = play
        return play
    return register


def filt(x, cutoff, kind="lowpass", order=2):
    return sosfilt(butter(order, cutoff, btype=kind, fs=RATE, output="sos"), x, axis=0)


def shaped(t, attack, release):
    a = np.minimum(1, t/attack)
    b = np.minimum(1, (t[-1]-t)/release)
    return a*b*b*(3-2*b)


@lru_cache(maxsize=1024)
def voice(name, pitch, length, bend, cents):
    t = np.arange(length)/RATE
    # Small, quantized pitch movements give the lead a definite attack,
    # a held note and a delayed vibrato without detuning the whole chord.
    tick = np.floor(t*85)/85
    step = bend*np.exp(-tick*29)+cents*.01
    if name in ("solo", "reed", "ribbon", "horn"):
        wave = .185 if name=="solo" else .106
        step += wave*np.sin(5.46*TAU*tick)*np.clip((tick-.17)*4.2,0,1)
    f = 440*2**((pitch-69+step)/12)
    p = np.cumsum(f)*(TAU/RATE)
    if name=="solo":
        # A bright double operator with a slower octave voice underneath it.
        index = .73+1.85*np.exp(-t*12)
        op = np.sin(2*p+.41*np.sin(3*p))
        a = np.sin(p+index*op)
        b = np.sin(.501*p+.86*np.sin(p*1.002))
        s = np.tanh(1.6*a+.46*b+.22*np.sin(p*1.995))
        s *= shaped(t,.006,.058)*(.83+.17*np.exp(-5*t))
    elif name=="reed":
        s = np.sin(p+.7*np.sin(2*p)+.15*np.sin(3*p))
        s += .42*np.sin(p*2.004+.6*np.sin(p))
        s *= shaped(t,.024,.085)*(.6+.4*np.exp(-6*t))
    elif name=="ribbon":
        op = np.sin(p+.26*np.sin(2*p))*(.81+.64*np.exp(-10*t))
        s = np.sin(p+op)+.38*np.sin(2.004*p-.24*op)+.19*np.sin(3.992*p)
        s *= shaped(t,.013,.12)*np.exp(-.4*t)
    elif name=="horn":
        z = 1.27*np.sin(p*.996+np.sin(t*8)*.12)
        s = np.sin(p+z)+.58*np.sin(p*2.006+z*.35)+.2*np.sin(3*p)
        s *= shaped(t,.041,.083)*(.73+.27*np.exp(-6*t))
    elif name=="bass":
        op = (3.04*np.exp(-26*t)+.65)*np.sin(2*p)
        s = .66*np.sin(p+.48*op)+.50*np.sin(2*p+op)+.21*np.sin(3*p+.44*op)
        s = np.tanh(1.65*s)*np.exp(-1.79*t)*shaped(t,.003,.046)
    elif name in ("chug","drive"):
        # Slightly detuned power chords. The envelope on the modulator
        # releases faster for palm muted strokes.
        cut = name=="chug"
        index = (1.93 if cut else 2.62)+2.7*np.exp(-11*t)
        op = index*np.sin(p+.37*np.sin(p*2.0))
        a = np.sin(p+op)+.61*np.sin(1.5*p+op*.83)+.38*np.sin(2.01*p+op*.9)
        s = np.tanh(2.4*a)*np.exp((-6 if cut else -.84)*t)*shaped(t,.003,.045)
        s = filt(s, [92, 5500 if cut else 6740], "bandpass")
    elif name=="keys":
        z = np.sin(p*2.006)*(.29+3.42*np.exp(-17*t))
        s = np.sin(p+z)+.31*np.sin(2.002*p+.71*z)+.16*np.sin(4.013*p)
        s *= shaped(t,.003,.11)*np.exp(-2.91*t)
    elif name=="bell":
        z = np.sin(p*3.001)*(2.2*np.exp(-12*t))
        s = np.sin(p+z)+.47*np.sin(2.007*p)+.18*np.sin(p*5.006)
        s *= shaped(t,.006,.16)*np.exp(-3.1*t)
    elif name=="pad":
        a = p+.21*np.sin(t*9)
        s = np.sin(a+.53*np.sin(2*a))+.56*np.sin(1.003*p+.82*np.sin(p))+.31*np.sin(p*2.004)
        s *= shaped(t,.26,.42)*(.78+.22*np.cos(3.1*t))
    else:
        raise ValueError(name)
    return s.astype(np.float32)


@lru_cache(maxsize=56)
def kit(name, variation):
    rng = np.random.default_rng(317+variation)
    seconds = {"kick":.41,"snare":.48,"rim":.16,"hat":.12,"open":.51,
               "wash":1.85,"up":1.5,"tom":.54,"low":.69,"clank":.36}[name]
    t = np.arange(round(seconds*RATE))/RATE
    white = rng.normal(size=len(t))
    def noise(lo, hi):
        x = filt(white, [lo,hi], "bandpass")
        return x/np.std(x)
    def drop(hz, start, speed):
        return np.sin(TAU*(hz*t+(start-hz)*(1-np.exp(-speed*t))/speed))
    if name=="kick":
        wave = drop(58,324,41)
        s = np.tanh(1.65*wave)*np.exp(-10.9*t)
        s += .16*noise(1860, 8320)*np.exp(-118*t)
    elif name in ["snare","rim"]:
        s = drop(194,341,52)*np.exp(-23*t)+.49*drop(327,579,75)*np.exp(-34*t)
        s += .74*noise(860,9500)*np.exp(-16*t)
        s += .21*noise(4600,12000)*np.exp(-7*t)
        if name=="rim":
            s = .89*np.sin(1730*t+np.sin(4120*t)*2.31)*np.exp(-54*t)+s*.27
        s = np.tanh(1.32*s)
    elif name in ("tom","low"):
        root = 112 if name=="low" else 172
        s = drop(root,root*1.97,29)*np.exp(-8.14*t)
        s += noise(1400,5800)*.25*np.exp(-57*t)+drop(2*root,root*3,41)*.4*np.exp(-12*t)
    elif name=="clank":
        s = np.sin(1887*t+np.sin(3311*t)*4.72)*np.exp(-14*t)
        s += .35*noise(2500,12500)*np.exp(-21*t)
    else:
        s = noise(5540,12830)
        s += .34*sum(np.sin(t*TAU*f+2.06*np.sin(3627*t)) for f in (4168,7201,9737))
        if name=="up":
            s *= (t/seconds)**2.86
        else:
            s *= np.exp(-{"hat":53,"open":13.6,"wash":3.19}[name]*t)
    return (s*shaped(t,.0009,.031)).astype(np.float32)


class Band:
    def __init__(self, bars, tempo):
        self.beat = RATE*60/tempo
        self.n = round(bars*4*self.beat)
        self.tape = {k: np.zeros((self.n,2),np.float32) for k in ("back","front","bass","drums","room","delay")}
        self.duck = np.ones(self.n, np.float32)
        self.drum_index = 0

    def place(self, track, start, signal, vol, pan, room=0, echo=0):
        x = round(start*self.beat)%self.n
        z = signal[:,None]*np.array([vol*np.sqrt(1-pan),vol*np.sqrt(1+pan)],dtype=np.float32)
        n = min(len(z),self.n-x)
        for bus, amount in ((track,1.),("room",room),("delay",echo)):
            if not amount:
                continue
            dst = self.tape[bus]
            dst[x:x+n] += z[:n]*amount
            if n<len(z):
                dst[:len(z)-n] += z[n:]*amount

    def play(self, name, start, pitch, duration, vol, pan=0., bend=0., cents=0, room=.2, echo=0):
        track = "bass" if name=="bass" else "front" if name in ["solo","ribbon","reed","horn"] else "back"
        self.place(track,start,voice(name,pitch,round(duration*self.beat),bend,cents),vol,pan,room,echo)

    def drum(self, name, start, force=1.0, pan=None):
        vol, position, room = {
            "kick":(.5,0,0), "snare":(.35,.04,.33), "rim":(.27,.19,.22),
            "hat":(.065,-.34,.12), "open":(.072,-.39,.28), "wash":(.102,.52,.45),
            "up":(.088,-.65,.76), "tom":(.29,-.41,.38), "low":(.32,.44,.37),
            "clank":(.12,.54,.24)
        }[name]
        if name=="kick":
            start_frame = round(start*self.beat)%self.n
            size = min(self.n-start_frame,round(RATE*.18))
            env = 1-.34*np.exp(-np.arange(size)/(RATE*.047))
            self.duck[start_frame:start_frame+size] = env
        if name=="up":
            start -= RATE*1.5/self.beat
        self.drum_index += 1
        self.place("drums",start,kit(name,self.drum_index%4),vol*force,position if pan is None else pan,room)

    def phrase(self, start, melody, timbre, volume, offset=0, pan=-.06, echo=.44):
        for i, item in enumerate(melody):
            position, note, duration, *slide = item
            bend = slide[0] if slide else 0
            velocity = volume*(1 if position%1==0 else .88)
            self.play(timbre,start+position,note+offset,duration,velocity,pan,bend,room=.34,echo=echo)

    def pad(self, start, notes, vol, length=4.74):
        for i, k in enumerate(notes):
            sign = (-1)**i
            self.play("pad",start-.23+i*.017,k,length,vol,sign*(.71-.11*(i%2)),cents=sign*4,room=.64)

    def guitar(self, start, note, length, vol, muted=False):
        for side in [-1,1]:
            self.play("chug" if muted else "drive",start+side*.015,note,length,vol,
                      side*.79,-.18,side*6,.1)

    def export(self, name):
        # Use beat-synchronous stereo replies and a shorter, darker room
        # for drums. The bass and kick stay dry and centered.
        wet = self.tape["delay"]
        room = self.tape["room"]
        back = self.tape["back"]
        for i, fraction in enumerate([.75,1.5,2.25,3.0]):
            x = np.roll(wet,round(self.beat*fraction),axis=0)
            pan = (.84,.29) if i%2==0 else (.29,.84)
            x *= np.array(pan, np.float32)*(.72*.56**i)
            back += x
            room += x*.5
        damp = filt(room,[207,5390],"bandpass").astype(np.float32)
        for i, tap in enumerate([.022,.039,.057,.077,.103,.168,.227,.272,.34,.386,.49,.58,.69,.815,1.04,1.27,1.5,1.71]):
            spread = -1 if i%3 else 1
            x = np.roll(damp[:,::spread],round(tap*RATE),axis=0)
            x[:,i%2] *= .38
            back += (.235*.875**i)*x
        # A short duck on the downbeat keeps the drum attack distinct.
        mix = self.tape["bass"]*self.duck[:,None]+back*(.55+.45*self.duck[:,None])
        mix += self.tape["front"]+self.tape["drums"]
        # Apply the high-pass with a preroll so the loop shares filter history.
        filtered = filt(np.vstack((mix[-RATE:],mix)),34,"highpass")[RATE:].astype(np.float32)
        filtered += .13*filt(filtered,1400,"highpass")
        normalized = filtered*(.21/np.sqrt(np.mean(filtered**2)))
        out = .96*np.tanh(normalized)
        N = round(RATE*.003)
        fade = (.5-.5*np.cos(np.linspace(0,np.pi,N)))[:,None]
        out[:N] *= fade
        out[-N:] *= fade[::-1]
        # Match perceived level across sparse title passages and busy battles.
        # Measure once and adjust the entire performance by a constant gain.
        args = ["ffmpeg","-nostats","-f","f32le","-ar",str(RATE),"-ac","2","-i","-"]
        meter = run(args+["-af","ebur128=framelog=verbose","-f","null","-"],
                    input=out.astype("<f4").tobytes(),stderr=PIPE,check=True)
        level = float(re.findall(r"I:\s+(-?[\d.]+) LUFS",meter.stderr.decode())[-1])
        out *= min(.8/np.max(np.abs(out)),10**((-13.5-level)/20))
        print(name, "duration", round(len(out)/RATE,2), "peak",round(np.max(np.abs(out)),3),flush=True)
        DEST.mkdir(exist_ok=True,parents=True)
        run(["ffmpeg","-loglevel","error","-f","f32le","-ar",str(RATE),"-ac","2","-i","-",
             "-c:a","libvorbis","-q:a","4","-y",str(DEST/(name+".ogg"))],input=out.astype("<f4").tobytes(),check=True)
        voice.cache_clear()


def cadence(band, p, strength=1):
    for i, drum in enumerate(("snare","snare","tom","tom","low","low")):
        band.drum(drum,p+[2,2.5,2.75,3,3.5,3.75][i],strength*[.97,.43,.76,.89,1,.67][i])


def backbeat(band, p, bar, kicks, power=1., hats=1.):
    for tick in kicks:
        band.drum("kick",p+tick*.25,power*(.88 if tick%4 else 1))
    for pos in [1,3]:
        band.drum("snare",p+pos,power)
    for j in range(8):
        bright = j==7 and bar%2==1 or j==3 and bar%4==0
        band.drum("open" if bright else "hat",p+j*.5+.014*(j%2),hats*(.93 if j%2 else .56))
    if bar%4==2:
        band.drum("rim",p+2.72,power*.4)
    if bar%4==3:
        band.drum("hat",p+3.77,hats*.42,.3)


@piece("updraft")
def updraft(band_type=Band):
    # The Rift. A six-note call launches the flight. The second half
    # answers it with an ascending countermelody and a half-time bridge.
    s = band_type(56,138)
    em = (40,[52,59,67,74])
    c = (36,[52,55,60,71])
    g = (43,[50,55,59,69])
    d = (38,[50,57,66,69])
    am = (33,[52,57,60,67])
    b = (35,[51,57,59,66])
    verse = [em,c,g,d,em,c,am,b]
    chorus = [c,d,em,g,c,am,b,b]
    calls = [
        [(0,71,.43),(.53,76,.76,-2),(1.49,79,.44),(2,78,.36),(2.48,76,1.18),
         (3.8,74,.37),(4.24,72,1.28),(5.72,71,.49),(6.5,67,1.18)],
        [(0,67,.46),(.5,71,.38),(1,74,1.22),(2.52,76,.6),(3.24,74,.7),
         (4,69,.87,-2),(5,66,.82),(6,64,.43),(6.5,66,.46),(7,69,.86)],
        [(0,71,.44),(.5,76,.9,-2),(1.5,79,.37),(2,83,.97),(3,81,.43),(3.5,79,1.39),
         (5.25,76,.81),(6.25,72,.77),(7.25,71,.4)],
        [(0,72,.61),(.75,76,.61),(1.5,81,1.36,-3),(3,79,.4),(3.5,78,1.47),
         (5.25,75,.83),(6.5,71,.46),(7,75,.77,-2)]
    ]
    refrain = [
        [(0,79,1.57,-2),(1.77,76,.45),(2.5,79,.51),(3.25,83,.62),(4,81,1.74),
         (6,78,.68),(6.75,74,.59),(7.51,76,.38)],
        [(0,83,1.25,-4),(1.5,81,.4),(2,79,1.1),(3.25,76,.78),(4.25,74,1.5),
         (6,71,.44),(6.51,74,.45),(7,79,.62)],
        [(0,84,1.63,-2),(2,83,.33),(2.51,79,1.24),(4,76,1.6),(5.75,72,.69),
         (6.52,76,.41),(7,81,.75,-2)],
        [(0,78,1.94),(2,75,.47),(2.75,71,1.02),(4,75,1.41,-2),(5.75,78,.73),
         (6.5,81,.38),(7,75,.73)]
    ]
    for bar in range(56):
        p = bar*4
        opening = bar<4
        climb = 20<=bar<24
        lift = 24<=bar<32 or bar>=48
        quiet = 32<=bar<40
        chords = [em,c,am,b] if opening or climb else chorus if lift else verse
        j = bar%len(chords) if lift or bar>=32 else (bar-4)%len(chords)
        root, chord = chords[j]
        s.pad(p,chord,.046 if quiet else .034)
        if bar in [0,4,12,24,32,40,48]:
            s.drum("wash",p,.86)
        if bar in [4,24,40,48]:
            s.drum("up",p,.68)
        if quiet:
            s.drum("kick",p,.84)
            s.drum("rim",p+2,.81)
            s.drum("open",p+1.5,.69)
            for pos in [.75,2.75,3.5]:
                s.drum("hat",p+pos,.64)
        else:
            kicks = [0,3,6,8,11,14] if lift else ([0,6,8,11] if bar%2==0 else [0,3,8,10,14])
            backbeat(s,p,bar,kicks,1.0 if lift else .9,.93)
        if bar in [3,11,19,23,31,39,47,55]:
            cadence(s,p,.88)
        # Keep the ordinary bass line above the deep kick. Shorter notes
        # leave room for the rhythm guitar to answer between bass accents.
        for k in ([0,6,10] if quiet else [0,3,5,6,8,10,11,14]):
            step = 12 if k in (3,11) else 7 if k in (5,14) else 0
            s.play("bass",p+.25*k,root+step,.68 if k in [0,8] else .25,.19 if k in (0,6,8) else .14,room=.018)
        if opening or lift or 12<=bar<20:
            s.guitar(p,root,1.35,.089)
            s.guitar(p+1.51,root,.36,.087,True)
            s.guitar(p+2,root,1.27,.068)
            s.guitar(p+3.51,root,.46,.077,True)
        if not lift and not opening:
            for k,i in enumerate([0,2,3,2,1,2,3,1]):
                s.play("bell" if quiet else "keys",p+.25+.5*k,chord[i]+(12 if i!=3 else 0),
                       1.11 if quiet else .47,.083 if quiet else .068,.68*(-1)**k,room=.44,echo=.28)
        if bar%2==0 and not climb:
            melody = refrain[j//2] if lift else calls[j//2]
            if quiet:
                s.phrase(p,melody,"reed",.134,-12,.14,.74)
            elif opening or lift or 12<=bar<20:
                s.phrase(p,melody,"solo",.186)
                if lift:
                    s.phrase(p+.023,melody,"ribbon",.072,-12,.36,.24)
            else:
                s.phrase(p,melody,"ribbon",.189,0,.06,.58)
        if lift:
            for pos, i in [(0,0),(1.52,2),(3,1)]:
                s.play("horn",p+pos,chord[i],.81,.078,-.41,room=.46)
        if climb:
            for k,i in enumerate([0,1,2,3,2,1,0,2,1,2,3,2,1,0,1,2]):
                s.play("keys",p+k*.25,chord[i]+12,.38,.086,.4*(-1)**i,echo=.31)
            s.play("horn",p,[64,67,69,75][j],3.78,.16,bend=-1.7,room=.33)
    return s.export("updraft")


@piece("daybreak")
def daybreak(band_type=Band):
    # Hangar. A high bell sounds over the same D pedal for the first four
    # bars. After the drum entrance the tune moves from reed to synth brass.
    s = band_type(32,102)
    changes = [
        (38,[50,57,65,76]),(34,[50,57,62,65]),(41,[53,60,67,69]),(36,[52,55,62,67]),
        (38,[50,57,64,65]),(34,[50,57,62,65]),(31,[50,58,62,69]),(33,[49,55,61,64])
    ]
    theme = [
        [(0,69,.61),(.75,76,1.14,-1),(2,77,1.4),(3.5,74,2.12),(5.9,72,.56),(6.75,69,.86)],
        [(0,67,.42),(.5,69,.88),(1.5,72,1.65,-2),(3.5,67,1.99),(5.75,64,.87),(7,67,.59)],
        [(0,69,.41),(.5,74,1.44,-2),(2,77,.56),(2.75,81,1.16),(4,79,1.38),(5.5,77,.64),(6.4,74,1.31)],
        [(0,70,.43),(.5,69,.74),(1.5,67,1.75),(3.5,64,1.65),(5.5,61,.75),(6.52,64,.57),(7.25,69,.52)]
    ]
    middle = [
        [(0,74,1.52),(1.75,76,.46),(2.5,77,.81),(3.53,81,1.79,-3),(5.5,77,.63),(6.5,74,1.5)],
        [(0,72,1.41),(1.5,69,.88),(2.75,67,1.21),(4,64,1.64),(5.75,67,.69),(6.5,72,.79)],
        [(0,77,1.57,-1),(1.75,76,.54),(2.5,74,1.11),(4,70,1.77),(6,69,.48),(6.75,65,1.18)],
        [(0,62,.94),(1,67,.65),(1.75,70,1.85),(4,69,2.41,-2),(6.75,64,.84)]
    ]
    for bar in range(32):
        p = bar*4
        root,chord = changes[bar%8]
        lift = 16<=bar<24
        groove = 4<=bar<28
        s.pad(p,chord,.059 if not lift else .047,5.18)
        if bar<4:
            s.play("pad",p,38,5.22,.137,room=.37)
        for k, idx in enumerate([1,3,2,1,0,2]):
            t = [0,.74,1.52,2,2.76,3.48][k]
            pitch = chord[idx]+(12 if idx!=3 else 0)
            s.play("bell" if not lift else "keys",p+t,pitch,1.44,.093 if k in (0,3) else .067,
                   .6*(-1)**k,room=.63,echo=.32)
        if bar%2==0:
            pair = (bar%8)//2
            if bar<8 or bar>=24:
                s.phrase(p,theme[pair],"reed",.157,0,.08,.57)
            elif bar<16:
                s.phrase(p,middle[pair],"ribbon",.156,0,-.12,.65)
            else:
                s.phrase(p,theme[pair],"solo",.167,0,-.06,.48)
                s.phrase(p+.018,theme[pair],"horn",.082,-12,.37,.15)
        if groove:
            strong = 8<=bar<24
            for pos in [0,1.49,2.49,3.51]:
                s.play("bass",p+pos,root+(12 if pos==3.51 else 0),1.16 if pos==0 else .54,.16 if strong else .118,room=.052)
            if strong:
                backbeat(s,p,bar,[0,6,10,14] if bar%2 else [0,6,8],.74,.7)
            else:
                s.drum("kick",p,.56)
                s.drum("tom",p+2.77,.45,-.38)
                s.drum("low",p+3.49,.45,.32)
                s.drum("rim",p+2,.58)
            if lift:
                for k in (0,1.48,2.99):
                    s.guitar(p+k,root,.84,.061)
        if bar in [4,8,16,24]:
            s.drum("wash",p,.69)
            s.drum("up",p,.49)
        if bar in (7,15,23):
            cadence(s,p,.57)
    return s.export("daybreak")


@piece("crucible")
def crucible(band_type=Band):
    # Ember Fault. A hammer answers a short low guitar on a 3+3+2 cycle.
    # The hammer stops entirely when the second melody takes the foreground.
    s = band_type(40,118)
    fs = (42,[54,61,69])
    g = (43,[55,62,71])
    d = (38,[54,57,62])
    e = (40,[52,59,67])
    bm = (35,[54,59,62])
    cs = (37,[53,56,61])
    main = [fs,fs,g,fs,d,bm,g,cs]
    bridge = [d,e,fs,fs,d,bm,g,cs]
    foundry = [
        [(0,66,.53,-4),(.77,66,.57),(1.5,73,.43),(2.53,72,.37),(3,73,1.26),
         (4.75,69,.57),(5.5,67,.59),(6.25,66,1.2)],
        [(0,67,.71),(.75,71,.67),(1.51,74,1.31,-2),(3.18,73,.44),
         (4,69,.58),(4.75,66,.58),(5.5,61,.75),(6.5,66,.97,-5)],
        [(0,69,1.22),(1.5,74,.61),(2.5,76,.49),(3,78,1.57,-2),
         (5,74,.55),(5.75,71,.53),(6.5,69,.92)],
        [(0,67,.63),(.74,71,.67),(1.5,74,1.05),(2.75,79,.49),(3.52,77,1.51,-1),
         (5.5,73,.87),(6.5,68,.51),(7.25,65,.41)]
    ]
    rising = [
        [(0,74,2.21,-2),(2.5,73,.63),(3.5,71,1.91),(5.75,67,.73),(6.75,71,.82)],
        [(0,69,1.44),(1.5,73,.65),(2.48,78,1.74,-4),(4.5,76,.52),(5.25,73,1.7)],
        [(0,74,1.45),(1.5,78,.68),(2.25,81,1.19),(3.75,83,1.66,-3),(5.56,78,.71),(6.5,74,1.18)],
        [(0,79,1.44,-3),(1.75,78,.62),(2.51,74,1.17),(4,73,1.45),(5.51,68,.74),(6.25,65,1.56)]
    ]
    for bar in range(40):
        p = bar*4
        chorus = 8<=bar<16 or 24<=bar<32
        sparse = 16<=bar<20 or bar>=36
        root, chord = (bridge if chorus else main)[bar%8]
        s.pad(p,chord,.044 if sparse else .035)
        if not sparse:
            for k in [0,3,6,8,11,14]:
                hit = k in (0,8)
                s.drum("kick" if hit or k in [6,14] else "tom",p+k*.25,.91 if hit else .58)
                if not chorus:
                    s.guitar(p+k*.25,root,.62 if hit else .43,.107 if hit else .085,not hit)
            for k in ([4,12] if chorus else [8]):
                s.drum("snare",p+.25*k,1.12)
            for k in [2,5,8,10,13,15]:
                s.drum("hat",p+.25*k,.78 if k%2==0 else .49)
            if not chorus:
                s.drum("clank",p+1.5,.84)
                s.drum("clank",p+3.52,.46,-.62)
            else:
                s.guitar(p,root,1.94,.098)
                s.guitar(p+2,root,1.68,.102)
                s.drum("open",p+3.5)
        else:
            s.drum("kick",p,.72)
            s.drum("low",p+1.53,.84)
            s.drum("rim",p+2,.8)
            if bar%2:
                s.drum("tom",p+3.53,.68)
            for i in range(8):
                s.play("bell",p+i*.5,chord[i%3],1.25,.071,.63*(-1)**i,room=.58,echo=.45)
        if bar in [0,8,20,24,32]:
            s.drum("wash",p,.84,-.46)
            s.drum("up",p,.7)
        if bar in [7,15,19,23,31,35]:
            cadence(s,p,.96)
        for k in [0,3,6,8,11,14]:
            high = k in [3,11]
            s.play("bass",p+.25*k,root+(12 if high else 0),.42 if high else .69,.139 if high else .202,room=.055)
        if bar%2==0:
            cell = (bar//2)%4
            if sparse:
                s.phrase(p,foundry[cell],"ribbon",.124,0,.23,.72)
            elif chorus:
                s.phrase(p,rising[cell],"solo",.18)
                s.phrase(p+.026,rising[cell],"horn",.107,-12,.34,.27)
            else:
                s.phrase(p,foundry[cell],"horn",.202,-12 if bar<4 else 0,-.17,.32)
                if bar>=4:
                    s.phrase(p+.04,foundry[cell],"solo",.114,0,.14,.43)
        if 20<=bar<24 or bar>=32:
            for k in [0,1,3,5,6,7]:
                s.play("keys",p+.25+k*.5,chord[k%3]+12,.52,.057,.64*(-1)**k,echo=.42)
    return s.export("crucible")


@piece("nightfall")
def nightfall(band_type=Band):
    # Neon Reach. Sixteenth-note chord gates on alternating sides of the
    # screen. The middle section drops the kick for a floating city flyover.
    s = band_type(48,146)
    changes = [
        (33,[52,55,60,71]),(41,[52,57,60,67]),(36,[52,55,62,67]),(43,[50,55,59,69]),
        (33,[52,57,60,67]),(38,[50,57,60,65]),(41,[53,57,64,67]),(40,[52,56,62,71])
    ]
    calls = [
        [(0,76,.45),(.52,79,.4),(1,81,.74,-2),(2,76,.28),(2.5,72,.9),(3.53,69,.45),
         (4.23,72,.84),(5.25,76,.48),(6,79,1.55,-2)],
        [(0,79,.34),(.5,76,.48),(1,74,.46),(1.52,72,1.23),(3,67,.45),(3.72,71,1.77,-2),
         (5.76,69,.47),(6.5,67,.4),(7,74,.76)],
        [(0,76,.43),(.5,79,.4),(1,81,1.14,-3),(2.52,84,.44),(3.26,83,.35),
         (3.73,81,.92),(5,77,.73),(6,74,1.55)],
        [(0,72,.4),(.5,76,.4),(1,77,.79),(2,81,1.31,-2),(3.53,79,.43),
         (4.25,80,.81),(5.4,76,.69),(6.53,71,.6),(7.26,68,.42)]
    ]
    nights = [
        [(0,81,1.5,-3),(1.75,79,.35),(2.25,76,1.18),(3.75,72,2.23),(6.25,69,1.36)],
        [(0,67,1.1),(1.25,72,1.23,-2),(2.76,76,1.16),(4,74,2.73,-1)],
        [(0,72,1.26),(1.51,76,.73),(2.5,79,.99),(3.79,77,1.93),(6,74,1.74)],
        [(0,69,1.45,-1),(1.74,72,1.52),(3.5,76,2.47),(6.25,80,1.42)]
    ]
    for bar in range(48):
        p = bar*4
        root,chord = changes[bar%8]
        quiet = 24<=bar<32
        peak = 8<=bar<16 or 32<=bar<40
        sign = (-1)**bar
        s.pad(p,chord,.038 if not quiet else .053)
        if bar in (0,8,16,24,32,40):
            s.drum("wash",p,.87,.69*sign)
            if bar!=24:
                s.drum("up",p,.81)
        if quiet:
            for j, pos in enumerate((0,1,1.75,2.25,3.5)):
                s.drum("rim" if j==2 else "hat",p+pos,.64,.55*(-1)**j)
            s.drum("tom",p+2,.41)
        else:
            backbeat(s,p,bar,[0,4,8,12] if peak else [0,3,7,10] if bar%2 else [0,6,10,13],.9,.7)
            for j in range(4):
                s.drum("open",p+j+.5,.54 if j%2 else .32,.51)
            if bar%4==1:
                s.drum("rim",p+2.26,.62,-.49)
        if bar in (7,15,23,31,39,47):
            cadence(s,p,.76)
        for j in ([0,6,10] if quiet else [0,2,5,6,9,10,12,14]):
            step = 12 if j in (5,9,12) else 7 if j in (2,14) else 0
            s.play("bass",p+j*.25,root+step,1.17 if quiet else .49,.15 if step else .186,room=.06)
        if not quiet:
            for pos in [.5,1.74,2.52,3.52]:
                for idx,k in enumerate(chord[:3]):
                    s.play("keys",p+pos,k,.36,.067,-.55*(-1)**idx,room=.41)
        for i in range(8 if quiet else 16):
            idx = [0,2,3,1,2,1,3,2][i%8]
            pitch = chord[idx]+(0 if idx==3 else 12)
            pan = .7*(-1)**(i//2)
            s.play("bell" if quiet else "keys",p+(.5 if quiet else .25)*i,pitch,
                   1.62 if quiet else .285,.059 if i%2 or quiet else .042,pan,room=.42,echo=.23)
        if bar%2==0:
            cell = (bar//2)%4
            notes = nights[cell] if quiet or 16<=bar<24 else calls[cell]
            s.phrase(p,notes,"reed" if quiet else "ribbon",.163 if quiet else .193,0,-.08,.52)
            if peak:
                s.phrase(p+.028,notes,"solo",.098,-12,.37,.23)
            if 16<=bar<24 or bar>=40:
                s.phrase(p+.05,notes,"horn",.128,-12,-.26,.24)
    return s.export("nightfall")


@piece("siege")
def siege(band_type=Band):
    # Flagships. Short 7/8 + 9/8 pairs against the regular bass drum.
    # A temporary change in the bass makes the middle section feel slower.
    s = band_type(48,162)
    changes = [
        (38,[50,57,65]),(38,[50,57,65]),(39,[51,58,67]),(38,[50,57,65]),
        (34,[53,58,65]),(36,[52,55,60]),(31,[50,58,62]),(33,[49,55,64])
    ]
    alarm = [
        [(0,74,.64,-2),(.75,69,.25),(1,74,.37),(1.52,77,.93),(2.75,76,.49),
         (3.5,74,1.11,-3),(5,69,.56),(5.75,65,.37),(6.25,64,.27),(6.74,62,1.14)],
        [(0,75,.47),(.5,70,.47),(1,75,.28),(1.52,79,1.23),(2.91,82,.34),
         (3.53,81,.58,-2),(4.27,77,.67),(5,74,1.12),(6.55,69,.38),(7,74,.72)],
        [(0,77,1.32),(1.5,74,.42),(2,70,.73),(2.98,74,.32),
         (3.5,76,.76),(4.5,79,1.07,-2),(6,76,.59),(6.75,72,1.12)],
        [(0,74,1.05),(1.51,79,.83),(2.5,82,.45),(3,86,.44),(3.52,85,1.26,-2),
         (5,81,.51),(5.74,76,.48),(6.25,73,.62),(7,69,.51)]
    ]
    strain = [
        [(0,81,1.82,-3),(2,79,.36),(2.5,77,.36),(3,76,1.25),(4.5,74,2.88,-2)],
        [(0,75,1.76),(2,79,.48),(2.79,82,.56),(3.47,81,2.54),(6.25,77,1.25)],
        [(0,70,1.2),(1.51,74,.41),(2,77,1.37),(4,79,1.63,-3),(6,76,1.27)],
        [(0,74,2.53,-2),(3,70,.45),(3.5,69,2.47),(6,73,1.83)]
    ]
    for bar in range(48):
        p = bar*4
        root, chord = changes[bar%8]
        slow = 16<=bar<24 or bar>=44
        solo = 8<=bar<16 or 32<=bar<40
        if bar%8==0:
            s.drum("up",p,.71)
            s.drum("wash",p,.97)
        s.pad(p,chord,.045)
        if slow:
            s.drum("kick",p)
            s.drum("kick",p+1.48,.75)
            s.drum("snare",p+2,.93)
            s.drum("tom",p+3,.69)
            for j in range(4):
                s.drum("open",p+j+.51,.65)
                s.play("bell",p+j+.26,chord[(j+bar)%3]+12,.91,.09,-.32,echo=.61)
        else:
            backbeat(s,p,bar,[0,2,6,8,11,14] if bar%2 else [0,3,6,8,10,14],1.01)
            if bar%4==3:
                cadence(s,p,.92)
        if bar in (23,39,47):
            cadence(s,p,.94)
        pattern = [0,3,6,8,11,14] if bar%2==0 else [1,4,6,8,10,13,15]
        for j in pattern:
            strong = j in [0,6,8,14]
            key = root+(12 if j in [4,11,15] else 0)
            s.play("bass",p+j*.25,key,.46,.2 if strong else .148,room=.02)
            if slow or solo:
                continue
            s.guitar(p+j*.25,root,.55 if strong else .28,.112 if strong else .086,not strong)
        if solo:
            for t in (0,1.53,2.49):
                s.guitar(p+t,root,1.04,.083)
            for i in range(8):
                s.play("keys",p+i*.5,chord[i%3]+12,.4,.065,.59*(-1)**i,echo=.23)
        if bar%2==0:
            cell = (bar//2)%4
            if slow:
                s.phrase(p,strain[cell],"reed",.158,0,.08,.52)
                s.phrase(p+.014,strain[cell],"horn",.145,-12,-.32,.25)
            elif solo or bar>=40:
                s.phrase(p,alarm[cell],"solo",.206)
                s.phrase(p+.025,alarm[cell],"ribbon",.115,-12,.29,.31)
            else:
                s.phrase(p,alarm[cell],"horn",.194,0,-.25,.38)
                s.phrase(p+.037,alarm[cell],"solo",.135,-12,.24,.31)
    return s.export("siege")


if __name__=="__main__":
    for performance in SONGS.values():
        performance()
