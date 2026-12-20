"""Four new FM arrangements for the frontier routes. Render after tools/score.py."""
from score import Score, RATE, TAU, envelope
import numpy as np

# A bell patch for the two moons. The echo is one tracker step late on
# alternate notes. A short, muted detuned fifth doubles the rail ostinato.
def bell(s, beat, key, length, level, pan):
    t = np.arange(int(RATE*s.unit*length)) / RATE
    phase = 440*2**((key-69)/12)*TAU*t
    index = 3.6*np.exp(-10*t)+.25*np.exp(-1.5*t)
    samples = np.sin(phase+index*np.sin(phase*2.99))
    samples += .38*np.sin(phase*1.004+np.sin(phase*4.002)*index*.5)
    samples *= np.exp(-1.9*t)*envelope(t,.004,.23)
    s.add(beat,samples,level,pan,.58)
    s.add(beat+.75,samples,level*.26,-pan,.20)

def drive(s, beat, key, length, level, pan):
    t = np.arange(int(RATE*s.unit*length)) / RATE
    phase = 440*2**((key-69)/12)*TAU*t
    bend = .15*np.sin(t*31.3)
    sound = np.sin(phase+bend+np.sin(phase*2)*(.82+1.15*np.exp(-16*t)))
    sound += .6*np.sin(phase*1.501-bend+1.12*np.sin(phase*1.501))
    sound += .29*np.sin(phase*.997+.66*np.sin(phase*2.49))
    sound = np.tanh(sound*2.3)*envelope(t,.004,.051)*np.exp(-.92*t)
    s.add(beat,sound,level,pan,.13)

def winter():
    s = Score(40,127,1588)
    harmony = [(40,3),(36,4),(43,4),(38,4),(40,3),(36,4),(33,3),(35,4)]
    call = [(0,71,1.4),(1.5,76,1.8),(3.5,74,.5),(4,71,1.2),(5.25,67,.68),(6,69,.46),(6.5,71,1.3)]
    answer = [(0,74,1.45),(1.5,79,1.45),(3,78,.83),(4,74,.88),(5,69,.74),(5.75,66,1.12),(7,69,.84)]
    reply = [(0,67,.71),(.75,71,.73),(1.5,76,.91),(2.5,79,.92),(3.5,78,.5),(4,76,1.75),(6,72,.96),(7,71,.99)]
    close = [(0,69,.94),(1,72,.43),(1.5,76,2.1),(4,75,1.45),(5.5,71,.61),(6.25,66,.7),(7,63,.88)]
    for b in range(40):
        p = b*4
        root, third = harmony[b%8]
        chord = [root+12,root+12+third,root+19,root+24]
        for j,k in enumerate(chord):
            s.note(p-.75,k,5.8,.036,'air',.59*(-1)**j,.60)
        for j,n in enumerate([0,2,1,3,2,1,0,2]):
            s.note(p+.5*j,chord[n]+12,.9,.049,'glass',.51*(-1)**j,.36)
        if b%8==0:
            s.drum(p,"rise",.77)
            s.drum(p,"splash",.81)
        if 16<=b<24:
            s.note(p,root+12,3.7,.086,'cello',-.18)
            for j in (0,6,11):
                s.drum(p+.25*j,'tom',.66)
            for j in (0,1.5,2.75):
                bell(s,p+j,chord[int(j)]+24,2,.074,.45-j*.31)
        else:
            for j in [0,3,7,10,12,15]:
                s.note(p+.25*j,root+(12 if j==10 else 0),.64,.19,'bass',0,.06)
            for i in [0,7,10]:
                s.drum(p+i*.25,'kick',.93)
            for i in [1,3]:
                s.drum(p+i,'snare',.8)
            for j in range(8):
                s.drum(p+j*.5+.25,'hat',.74 if j%2 else .4)
        if b%2==0 and not 16<=b<24:
            for j,(at,n,d) in enumerate([call,answer,reply,close][b%8//2]):
                if b<8:
                    bell(s,p+at,n,d+.76,.114,.31*(-1)**j)
                else:
                    s.note(p+at,n,d,.127,'lead',.04,.42)
                    if b>=32 or j%3==0:
                        s.note(p+at,n-12,d,.084,'brass',-.25,.4)
    s.export("whitewater")

def rail():
    s = Score(40,148,1602)
    harmony = [38,38,34,36,38,41,31,33]
    theme = [[74,69,72,74,77,76],[77,74,72,69,67,65],[65,70,74,77,81,79],[79,76,72,67,64,70],
             [69,74,77,81,84,81],[81,79,77,76,74,72],[70,74,72,70,69,67],[69,73,76,79,76,73]]
    for b in range(40):
        root = harmony[b%8]
        p = b*4
        refrain = 8<=b<16 or b>=28
        if b%8==0:
            s.drum(p,"splash",.83)
        for tick in range(16):
            at = p+.25*tick
            s.drum(at,"hat",.34 if tick%2==0 else .61)
            if tick in [0,3,6,10,14]:
                s.drum(at,"kick",.89 if tick%2==0 else .68)
            if tick in [4,12] or b%4==3 and tick in [13,15]:
                s.drum(at,"snare",.95 if tick%2==0 else .41)
            if tick in [0,2,3,6,8,10,14]:
                s.note(at,root+(7 if tick==10 else 0),.49,.181,"bass",0,.044)
            if tick in [0,3,6,9,10,14]:
                drive(s,at,root+(12 if tick in [6,9] else 0),.45 if tick else .61,.112,.41*(-1)**(tick//2))
        if refrain:
            for j,start in enumerate([0,.75,1.5,2,2.75,3.25]):
                n = theme[b%8][j]
                s.note(p+start,n,.5 if j in [2,4] else .75,.139,'lead',-.09,.36)
                if j in [0,3]:
                    s.note(p+start,n-12,1.38,.085,'brass',.27,.36)
        else:
            for tick in [0,6,10]:
                n = root+12+(12 if tick==6 else 0)
                s.note(p+tick*.25,n,1.18,.123,"brass",-.37,.31)
                s.note(p+tick*.25,n+7,1.11,.085,"brass",.38,.28)
            if b>=16:
                for j,n in enumerate(theme[b%8]):
                    s.note(p+.5*j+.5,n,.51,.09,"pluck",.49*(-1)**j,.32)
        if b%4==3:
            for k in range(4):
                s.drum(p+3+k*.25,"tom",.77-k*.062)
    s.export("switchyard")

def garden():
    s = Score(36,111,1809)
    # Compound pulse with an answering phrase two eighth notes late.
    progression = [(33,3),(38,4),(35,3),(40,3),(33,3),(31,4),(38,4),(35,4)]
    motifs = [(69,72,76,79),(78,76,74,69),(71,74,78,81),(79,78,76,71),
              (72,76,79,83),(81,79,74,71),(69,74,76,78),(78,75,71,66)]
    for b in range(36):
        p = b*4
        r,third = progression[b%8]
        chord = [r+12,r+12+third,r+19,r+24]
        for i,n in enumerate(chord):
            s.note(p-.7,n+12,5.7,.029,'air',.55*(-1)**i,.7)
        for j in range(6):
            k = chord[(b+j)%4]
            s.note(p+j*2/3,k+12,.8,.082,"pluck",.63*(-1)**j,.44)
            s.drum(p+(2*j+1)/3,'hat',.72 if j%2 else .37)
        for tick in [0,5,6,10]:
            s.note(p+tick/3,r+int(tick==5)*7,.85,.183,'bass',0,.08)
        for tick in ([0,6] if b<4 or 16<=b<20 else [0,5,6,9,11]):
            s.drum(p+tick/3,"kick" if tick!=9 else "tom",.83)
        if b%4==0:
            s.drum(p,"splash",.55)
        if not 16<=b<20:
            s.drum(p+4/3,"snare",.68)
            s.drum(p+10/3,"snare",.47)
        for i,n in enumerate(motifs[b%8]):
            beat = p+[0,1,5/3,8/3][i]
            if b<8 or 16<=b<20:
                bell(s,beat,n,1.19,.105,.12)
            else:
                s.note(beat,n,[1.1,.71,.98,1.4][i],.107,'lead',.04,.53)
                if b>=24:
                    bell(s,beat+2/3,n-12,1.12,.076,-.44)
        if b%8==7:
            s.drum(p+4,"rise",.9)
    s.export("pollination")

def breaker():
    s = Score(44,158,2012)
    roots = [36,32,29,31,36,34,32,31]
    pattern = [(0,72,.7),(.75,67,.67),(1.5,75,.91),(2.5,74,.54),(3,72,.98),
               (4,68,1.04),(5,75,.46),(5.5,79,1.26),(7,77,.88),
               (8,77,1.28),(9.5,72,.67),(10.25,68,.61),(11,65,.88),
               (12,67,.74),(12.75,71,.89),(13.75,74,1.05),(15,67,.85)]
    second = [(0,79,1.45),(1.5,75,1.37),(3,72,1.0),(4,77,1.47),(5.5,74,.5),
              (6,70,1.25),(7.5,65,.5),(8,68,2.33),(10.5,72,.65),(11.25,75,.44),
              (12,74,1.72),(14,71,1.75)]
    for b in range(44):
        p = b*4
        r = roots[b%8]
        sparse = 16<=b<22
        if b%8==0 or b==22:
            s.drum(p,"rise",.84)
            s.drum(p,"splash",.92)
        for k in [r+12,r+19,r+24]:
            s.note(p,k,3.96,.055,"cello",.55 if k==r+19 else -.5,.31)
        for i in range(8):
            at = p+i*.5
            s.drum(at+.25,"hat",.66 if i%2 else .49)
            if not sparse:
                s.drum(at,"kick" if i not in [2,6] else "snare",.77 if i%2 else .96)
            else:
                s.drum(at,"tom",.55 if i%2 else .78)
            s.note(at,r+[0,0,7,0,12,7,0,7][i],.53,.125 if sparse else .175,"bass",0,.1)
        for i in [0,3,6,8,11,14]:
            n = r+12+(7 if i==11 else 0)
            if sparse:
                bell(s,p+i*.25,n+12,.84,.093,.5*(-1)**i)
            else:
                drive(s,p+i*.25,n,.66,.077,-.42)
                drive(s,p+i*.25+.025,n-12,.67,.087,.41)
        if not sparse and b%4==0:
            for at,n,d in (pattern if b%8==0 else second):
                s.note(p+at,n,d,.135,"lead",-.12,.23)
                s.note(p+at+.03,n-12,d,.096,"brass",.34,.27)
                if b>=32:
                    s.note(p+at+.25,n+7,d*.61,.057,"pluck",-.61,.33)
        if b%4==3:
            for i in [0,1,2,4,6,7]:
                s.drum(p+2+i*.25,"snare" if i in [1,4] else "tom",.73)
    s.export("redshift")

if __name__ == "__main__":
    winter()
    rail()
    garden()
    breaker()
