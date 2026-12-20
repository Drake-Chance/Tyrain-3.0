"""Write editable arrangements of the original sector and Frontier scores.

Requires mido 1.3, NumPy and SciPy. The instrument calls shared with the audio
renderer provide the score, dynamics and timing. No audio transcription.
"""
from io import BytesIO
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo
import wave

import mido
import numpy as np
import flight_band as sound
import frontier

ROOT = Path(__file__).resolve().parents[1]
PACK = ROOT / "docs/gallery/Tyrain-Music-Kit.zip"
TPQ = 960
PROGRAM = {"solo": 81, "ribbon": 80, "reed": 71, "horn": 60, "pad": 89,
           "bass": 38, "keys": 4, "bell": 10, "chug": 28, "drive": 30}
DRUM = {"kick": 36, "snare": 38, "rim": 37, "hat": 42, "open": 46,
        "wash": 49, "tom": 47, "low": 41, "clank": 56, "up": 55}
PLACES = {"daybreak": "Hangar", "updraft": "The Rift", "crucible": "Ember Fault",
          "nightfall": "Neon Reach", "siege": "Flagships", "whitewater": "Iona",
          "switchyard": "Red Mesa", "pollination": "Nacre", "redshift": "The Boneyard"}


class MidiBand(sound.Band):
    def __init__(self, bars, tempo):
        self.tempo = tempo
        self.bars = bars
        self.length = TPQ * bars * 4
        self.notes = {}

    def play(self, name, start, pitch, duration, vol, pan=0, bend=0, cents=0, room=0, echo=0):
        if name in ("chug", "drive"):
            name += " L" if pan < 0 else " R"
        # Keep the first downbeat intact even for a pad that anticipates it.
        tick = max(0, round(start * TPQ))
        end = min(self.length, round((start + duration) * TPQ))
        if end > tick:
            self.notes.setdefault(name, []).append((tick, end, int(pitch), vol))

    def drum(self, name, start, force=1, pan=None):
        if name == "up":
            start = (start - 1.5*self.tempo/60) % (self.bars*4)
        self.play("Drums", start, DRUM[name], .12, force)

    def export(self, name):
        song = mido.MidiFile(type=1, ticks_per_beat=TPQ)
        timing = song.add_track(name.capitalize())
        timing.append(mido.MetaMessage("set_tempo", tempo=mido.bpm2tempo(self.tempo)))
        timing.append(mido.MetaMessage("time_signature", numerator=4, denominator=4))
        timing.append(mido.MetaMessage("marker", text="Loop start"))
        timing.append(mido.MetaMessage("marker", text="Loop end", time=self.length))
        channels = iter(i for i in range(16) if i != 9)
        for label, notes in sorted(self.notes.items()):
            channel = 9 if label == "Drums" else next(channels)
            part = song.add_track(label)
            if channel != 9:
                part.append(mido.Message("program_change", channel=channel, program=PROGRAM[label.split()[0]]))
            if label.endswith((" R", " L")):
                pan = 106 if label.endswith(" R") else 21
                part.append(mido.Message("control_change", channel=channel, control=10, value=pan))
            # MIDI cannot represent two overlapping voices on the same key
            # within a single part. Release the old note before rearticulation.
            peak = max(note[3] for note in notes)
            events = []
            following = {}
            for start, end, key, volume in sorted(notes, reverse=True):
                end = min(end, following.get(key, end))
                if end <= start:
                    continue
                following[key] = start
                events.append((start, 1, key, max(1, round(112*(volume/peak)**.65))))
                events.append((end, 0, key, 0))
            previous = 0
            for tick, on, key, velocity in sorted(events):
                part.append(mido.Message("note_on" if on else "note_off", note=key,
                                         channel=channel, velocity=velocity, time=tick-previous))
                previous = tick
            part.append(mido.MetaMessage("end_of_track", time=self.length-previous))
        stream = BytesIO()
        song.save(file=stream)
        data = stream.getvalue()
        parsed = mido.MidiFile(file=BytesIO(data))
        assert abs(parsed.length - self.bars*240/self.tempo) < .002
        total = 0
        for track in parsed.tracks:
            active = set()
            assert sum(m.time for m in track) == self.length
            for message in track:
                if message.type == "note_on":
                    assert message.note not in active
                    active.add(message.note)
                    total += 1
                elif message.type == "note_off":
                    active.remove(message.note)
            assert not active
        print(f"{name}: {len(parsed.tracks)-1} parts, {total} notes, {parsed.length:.2f}s")
        return data, self.tempo, self.bars


def wav(samples):
    out = BytesIO()
    with wave.open(out, "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(sound.RATE)
        audio = np.rint(samples * (29000 / np.max(np.abs(samples)))).astype("<i2")
        f.writeframes(audio.tobytes())
    return out.getvalue()


def add(z, name, data):
    info = ZipInfo(name)
    info.external_attr = 0o100644 << 16
    z.writestr(info, data, compress_type=ZIP_DEFLATED)


def make():
    with ZipFile(PACK, "w") as z:
        rows = ["destination,file,bpm,bars,beats_per_bar,seconds"]
        for name, place in PLACES.items():
            midi, tempo, bars = sound.SONGS[name](MidiBand)
            add(z, "Scores/"+name+".mid", midi)
            rows.append(f"{place},{name},{tempo},{bars},4,{bars*240/tempo:.6f}")
        add(z, "Cue sheet.csv", "\r\n".join(rows)+"\r\n")
        for label, key in DRUM.items():
            add(z, f"Drums/{key}-{label}.wav", wav(sound.kit(label, 1)))
        for label in PROGRAM:
            pitch = 36 if label in ("bass", "chug", "drive") else 60
            add(z, f"Instruments/{label}-root-{pitch}.wav",
                wav(sound.voice(label, pitch, 2*sound.RATE, 0, 0)))
        add(z, "Start here.txt", (ROOT/"docs/music-kit.txt").read_text().replace("\n", "\r\n"))
    with ZipFile(PACK) as z:
        assert z.testzip() is None
        assert len(z.namelist()) == len(PLACES) + len(DRUM) + len(PROGRAM) + 2
    print(PACK, PACK.stat().st_size)


if __name__ == "__main__":
    make()
