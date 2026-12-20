"""Render original enemy telegraphs. Each cue has its own transient and release."""
from pathlib import Path
import wave

import numpy as np
from scipy.signal import butter, sosfilt

RATE = 32000
BANK = Path(__file__).resolve().parents[1] / "assets" / "effects"
TAU = 2 * np.pi


class Cue:
    def __init__(self, seconds, seed):
        self.t = np.arange(round(seconds * RATE)) / RATE
        self.mix = np.zeros_like(self.t)
        self.rng = np.random.default_rng(seed)

    def band(self, low, high):
        white = self.rng.normal(size=len(self.t))
        signal = sosfilt(butter(2, [low, high], fs=RATE, btype="bandpass", output="sos"), white)
        return signal / signal.std()

    def add(self, start, signal, duration, attack, decay, gain):
        offset = round(start * RATE)
        count = min(round(duration * RATE), len(self.t) - offset)
        age = self.t[:count]
        envelope = np.minimum(age / attack, 1) * np.exp(-decay * age)
        envelope *= np.minimum((duration - age) / min(.036, duration / 4), 1)
        self.mix[offset:offset + count] += signal[:count] * envelope * gain

    def fm(self, hz, ratio, depth, sub=0):
        phase = np.cumsum(np.broadcast_to(hz, self.t.shape)) * TAU / RATE
        return np.sin(phase + depth * np.sin(phase * ratio)) + sub * np.sin(.5 * phase)

    def write(self, name, drive=1):
        out = sosfilt(butter(2, 38, fs=RATE, btype="highpass", output="sos"), self.mix)
        out = np.tanh(drive * out)
        out *= np.clip((self.t[-1] - self.t) / .026, 0, 1)
        out *= .79 / np.max(np.abs(out))
        with wave.open(str(BANK / (name + ".wav")), "wb") as f:
            f.setparams((1, 2, RATE, 0, "NONE", "uncompressed"))
            f.writeframes((out * 32767).astype("<i2").tobytes())


def cutters():
    # Hydraulic locks on the two arms, followed by the motor spinning up.
    c = Cue(.94, 7408)
    t = c.t
    for i, when in enumerate([0, .106]):
        c.add(when, c.band(650, 6200), .14, .002, 45, .24)
        c.add(when, c.fm((1320 + 73*i) * np.exp(-49*t) + 136, 1.52, 1.9), .23, .001, 17, .58)
    drive = 82 + 288 * (1 - np.exp(-3.9*t)) + 2.7*np.sin(31*t)
    c.add(.075, c.fm(drive, 1, .76 + np.sin(7*t)**2, .5), .79, .13, 2.25, .38)
    c.add(.12, c.fm(1.51*drive, 2, .26), .76, .22, 2.6, .2)
    c.add(0, c.band(250, 1170), .71, .07, 4.8, .12)
    c.write("clamp")

    # The interval contracts as the circuit closes, even over heavy gunfire.
    c = Cue(.47, 352)
    for when, note in zip([0, .184, .313], [587.33, 698.46, 880.0]):
        c.add(when, c.fm(note, 2, .6, .24), .148, .006, 15, .6)
        c.add(when, c.band(1530, 3880), .059, .002, 78, .15)
    c.write("ignition")

    # A short leading crack gives way to a rasping, lower pitched electrical arc.
    c = Cue(1.42, 501)
    t = c.t
    f = 107 + 705*np.exp(-24*t) + 7*np.sin(64*t) - 21*t
    c.add(0, c.band(1700, 11200), .196, .0015, 21, .35)
    c.add(0, c.fm(f, 2.01, 2.4 + 1.1*np.sin(29*t), .55), 1.2, .002, 2.8, .57)
    c.add(.05, c.fm(1.49*f, 1.5, .54), 1.36, .034, 2.6, .25)
    c.add(.021, c.band(72, 576), 1.21, .01, 3.4, .35)
    c.add(0, c.band(800, 4700) * (.4 + .6*np.sin(181*t)**2), .96, .036, 3, .23)
    c.write("cutter", 1.22)


if __name__ == "__main__":
    cutters()
