"""Three original tracker pieces for the low-altitude sorties.

Nine parts with a row clock, two oscillators per pitched voice, and an
independent envelope on the modulator. A row is a sixteenth note.
"""
from functools import lru_cache
import numpy as np
from score import RATE, TAU, Score, envelope

# modulator ratio, peak and sustained modulation, falloff, amplitude decay,
# attack, vibrato depth, pan. The modulator can ring between carrier octaves.
PATCH = {
    "flute": (2, 1.08, .26, 12, .35, .025, .19, -.08),
    "tack": (4, 2.3, .25, 14, 5, .003, .01, .47),
    "reed": (1, 2.05, 1.13, 10, .53, .014, .22, .10),
    "steel": (3, 2.36, .92, 11, 1.45, .006, .13, -.11),
    "bells": (3.5, 1.6, .12, 8, 3.1, .004, .04, -.44),
    "pick": (2, 4.62, .58, 22, 3.6, .003, .02, 0),
    "growl": (1, 3.53, .75, 7, 1.7, .005, 0, -.27),
    "pipe": (.5, 2.55, .61, 7, .45, .047, .15, .26),
}

@lru_cache(maxsize=1024)
def voice(key, name, n, slide):
    ratio, bite, hold, k, decay, onset, depth, _ = PATCH[name]
    t = np.arange(n) / RATE
    tick = np.floor(t * 69.5) / 69.5
    freq = 440 * 2**((key-69)/12)
    gliss = slide * np.maximum(1-tick*10, 0)**2
    trill = depth * np.clip((tick-.07)*6, 0, 1) * np.sin(TAU*5.55*tick)
    # Integrate the stepped pitch to avoid phase resets at control ticks.
    phase = TAU*freq/RATE*np.cumsum(2**((trill+gliss)/12))
    color = hold + bite*np.exp(-k*t)
    tone = np.sin(phase + color*np.sin(phase*ratio))
    return (tone * np.exp(-decay*t) * envelope(t, onset, .045)).astype(np.float32)

def arrange(index):
    name, bars, bpm, solo = [
        ("undertow", 48, 132, "flute"),
        ("magnetite", 52, 150, "steel"),
        ("lightsout", 48, 140, "reed")
    ][index]
    song = Score(bars, bpm, 2003+index)
    def play(row,key,rows,level,instrument,bend=0,echo=0.2):
        sample = voice(key, instrument, round(rows*0.25*song.unit*RATE), bend)
        song.add(row*.25, sample, level, PATCH[instrument][-1], echo)

    # (root, third), original eight-bar progressions.
    sequence = [
        [(38,3),(41,4),(36,4),(31,3),(34,4),(36,4),(33,4),(33,4)],
        [(33,3),(33,3),(34,4),(31,3),(33,3),(36,4),(38,3),(40,4)],
        [(42,3),(38,4),(33,4),(40,4),(35,3),(38,4),(42,3),(37,4)]
    ][index]
    hooks = [
        [(69,72,74,76),(77,76,72,69),(67,72,76,74),(70,69,67,62),
         (65,69,70,74),(76,74,72,67),(64,69,73,76),(81,79,76,73)],
        [(69,76,72,69),(67,69,72,76),(77,74,70,69),(67,62,65,70),
         (69,72,76,79),(79,76,72,67),(69,74,77,81),(80,76,71,68)],
        [(78,73,69,73),(74,78,81,78),(76,73,69,71),(68,71,76,80),
         (78,74,71,66),(69,74,78,76),(73,78,81,78),(77,80,73,68)]
    ][index]
    rhythm = [[(0,5),(6,2),(9,2),(12,4)],[(0,2),(3,3),(7,4),(12,3)],
              [(0,3),(4,2),(7,5),(14,2)]][index]
    for bar in range(bars):
        root, third = sequence[bar%8]
        p = 16*bar
        motif = hooks[bar%8]
        chord = [root,root+third,root+7,root+12]
        intro = bar<4
        stop = (24<=bar<28 or bar>=bars-4)
        full = 8<=bar<24 or 32<=bar<bars-4
        if bar%8==0:
            song.drum(p/4,"splash",.73)
        for row in [[0,6,10],[0,3,6,8,11,14],[0,4,8,12]][index] if not stop else [0]:
            song.drum((p+row)/4,"kick",.88)
        for row in ([8] if stop else [4,12]):
            song.drum((p+row)/4,"snare",.76)
        for row in range(2 if stop else 0,16,4 if stop else 2):
            song.drum((p+row)/4,"hat",.42 if row%4==0 else .76)
        if bar%4==3:
            for row in [10,13,14,15]:
                song.drum((p+row)/4,"tom",.62)
        for row in [[0,3,6,8,10,14],[0,2,4,6,8,10,12,14],[0,3,5,7,10,12,14]][index]:
            play(p+row,root+(12 if row in [3,10] else 0),1.87,.213,"pick",echo=.05)
        # One rapidly stepped chord voice. A slower answering line joins on the return.
        for i in range(16 if full and index==2 else 8):
            offset = [0,2,1,2,3,2,1,2][i%8]
            play(p+i*(1 if full and index==2 else 2),chord[offset]+24,1 if full and index==2 else 2,
                 .065 if full else .094, "bells" if index==0 else "tack",echo=.47)
        if index==1 and not stop:
            for r in [0,3,6,10,12]:
                play(p+r,root+12,2,.131,"growl", -1 if r==0 else 0)
        else:
            play(p,root+19,15.95,.072,"pipe",echo=.51)
        if full or intro or stop:
            for i,(r,length) in enumerate(rhythm):
                key = motif[i]
                if bar>=32 and i==2:
                    key += 12
                play(p+r,key,length,.142 if full else .121,solo, -3 if i==0 else 0,echo=.48)
                if bar>=16:
                    play(p+r+3,key-12,length,.07,"pipe",echo=.4)
        else:
            for i in [0,1,2]:
                play(p+[0,6,12][i],motif[[2,0,1][i]]-12,[5,5,4][i],.127,"reed",2)
    song.export(name)
    voice.cache_clear()

if __name__ == "__main__":
    for zone in range(3):
        arrange(zone)
