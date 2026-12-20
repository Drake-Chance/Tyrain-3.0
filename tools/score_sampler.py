"""Make the public one-minute music sampler from the same tracks as the game."""
from pathlib import Path
from subprocess import check_output, run

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
SLOTS = [
    ("daybreak",102,8,4),
    ("updraft",138,24,8),
    ("crucible",118,4,8),
    ("nightfall",146,8,8),
    ("siege",162,0,8),
]
RATE = 32000
WING = round(.315*RATE)


def build():
    # End on bar lines. Only the short room tail bleeds into the next part.
    sampler = np.zeros((0,2),dtype=np.float32)
    at = 0
    for title,bpm,start,bars in SLOTS:
        raw = check_output(["ffmpeg","-v","error","-i",str(ROOT/"assets"/"score"/(title+".ogg")),
                            "-ar",str(RATE),"-ac","2","-f","f32le","-"])
        song = np.frombuffer(raw,dtype="<f4").reshape(-1,2)
        length = RATE*240/bpm
        left = round(start*length)
        excerpt = song[left:left+round(bars*length)+WING].copy()
        ramp = round(.003*RATE)
        excerpt[:ramp] *= np.linspace(0,1,ramp)[:,None]
        print(f"{at/RATE:.1f}s {title}")
        phase = np.linspace(0,np.pi/2,WING)[:,None]
        excerpt[-WING:] *= np.cos(phase)**2
        if at:
            excerpt[:WING] *= .65+.35*np.sin(phase)
        sampler = np.pad(sampler,((0,at+len(excerpt)-len(sampler)),(0,0)))
        sampler[at:] += excerpt
        at += len(excerpt)-WING
    sampler[-RATE:] *= np.linspace(1,0,RATE)[:,None]
    sampler *= min(1,.78/np.max(np.abs(sampler)))
    output = ROOT/"docs"/"gallery"/"flight-score.mp3"
    run(["ffmpeg","-v","error","-f","f32le","-ar",str(RATE),"-ac","2","-i","-",
         "-c:a","libmp3lame","-b:a","192k","-metadata","title=Tyrain 3.0 | Five flight themes",
         "-metadata","comment=Daybreak / Updraft / Crucible / Nightfall / Siege","-y",str(output)],
        input=sampler.astype("<f4").tobytes(),check=True)


if __name__=="__main__":
    build()
