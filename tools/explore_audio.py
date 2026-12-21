"""Render the eight locations and their short, original Explore sounds.

Run with Python, NumPy and an ffmpeg build with libvorbis. All synthesis
happens here. The game only decodes short Vorbis clips. No input samples.
"""
from pathlib import Path
from subprocess import check_output, run

import numpy as np

ROOT = Path(__file__).resolve().parents[1] / 'assets' / 'effects' / 'explore'
RATE = 16000
TAU = np.pi * 2
rng = np.random.default_rng(3070)


def clock(seconds):
    return np.arange(round(seconds * RATE)) / RATE


def phase(t, hz):
    """Integrate a pitch curve, including warped clock rates."""
    if np.isscalar(hz):
        return TAU * hz * t
    return TAU / RATE * np.cumsum(hz)


def hz(note):
    return 440 * 2 ** ((note - 69) / 12)


def tone(t, freq, index=0, ratio=2):
    a = phase(t, freq)
    return np.sin(a + index * np.sin(a * ratio))


def drone(t, note, cycles=1, depth=.18):
    # Snap the carrier, its FM operator and the slow shimmer to whole
    # cycles. A repeating steady state needs no fade across the splice.
    fundamental = round(hz(note) * len(t) / RATE) * RATE / len(t)
    mod = TAU * cycles * t * RATE / len(t)
    return tone(t, fundamental, depth * (1 + .67 * np.sin(mod)), 2)


def air(t, center, width):
    # A shaped, periodic noise field. No click at a wrap, no DC or subsonics.
    bins = np.fft.rfftfreq(len(t), 1 / RATE)
    curve = np.exp(-.5 * ((bins - center) / width) ** 2)
    curve[bins < 42] = 0
    data = np.fft.irfft(np.fft.rfft(rng.normal(size=len(t))) * curve, n=len(t))
    return data / np.std(data)


def taper(t, attack=.006, release=.07):
    return np.sin(np.pi * .5 * np.minimum(t / attack, 1)) ** 2 * \
        np.sin(np.pi * .5 * np.minimum((t[-1] - t) / release, 1)) ** 2


def add(dst, when, data, level=1):
    pos = round(when * RATE)
    n = min(len(dst) - pos, len(data))
    if n > 0:
        dst[pos:pos+n] += data[:n] * level


def strike(pitch, decay, hardness):
    """A plate with a short exciter and inharmonic resonant modes."""
    t = clock(decay)
    out = .54 * hardness * air(t, 1020, 760) * np.exp(-t * 55)
    for i, ratio in enumerate([1, 1.511, 2.09, 3.72, 5.44, 7.13]):
        amount = hardness ** (i / 3) / (i + 1)
        out += amount * tone(t, pitch * ratio) * np.exp(-(4 + i) * t / decay)
    return out * taper(t, .002, .12)


def bell(note, length, bite=.9, bend=0):
    t = clock(length)
    freq = hz(note) * 2 ** (bend * np.exp(-t * 48) / 12)
    ring = tone(t, freq, .12 + bite * np.exp(-t * 21), 2.005)
    return ring * taper(t, .004, .09) * np.exp(-4.5 * t / length)


def send(signal, width=.22):
    """Unequal early reflections, kept quiet for summed-mono listeners."""
    stereo = np.stack((signal, signal), axis=1)
    for side, taps in enumerate(((.033, .162, .227, .361), (.049, .141, .244, .399))):
        for n, tap in enumerate(taps):
            add(stereo[:, side], tap, signal, width * (.65 ** n))
    return stereo


def room(name, bed, detail, position):
    # Anchor the locomotive and carrier notes in the middle. Only the
    # secondary sound moves, so the beds still translate to a mono speaker.
    left = bed + detail * np.sqrt(1 - position)
    right = bed + detail * np.sqrt(1 + position)
    render(name, np.column_stack((left, right)), True)


def render(name, signal, loop=False, rms=.15):
    if signal.ndim == 1:
        signal = signal[:, None]
    signal -= signal.mean(axis=0)
    signal *= rms / np.sqrt(np.mean(signal ** 2))
    signal = .80 * np.tanh(signal / .8)
    # Give the Vorbis codec a short quiet boundary at the splice.
    attack, release = (.011, .011) if loop else (.003, .052)
    signal *= taper(clock(len(signal) / RATE), attack, release)[:, None]
    channels = str(signal.shape[1])
    path = ROOT / (name + '.ogg')
    run(['ffmpeg', '-loglevel', 'error', '-f', 'f32le', '-ar', str(RATE), '-ac', channels,
         '-i', '-', '-c:a', 'libvorbis', '-q:a', '2', '-fflags', '+bitexact', '-flags:a',
         '+bitexact', '-y', str(path)], check=True, input=signal.astype('<f4').tobytes())
    data = check_output(['ffmpeg', '-loglevel', 'error', '-i', str(path), '-f', 'f32le', '-'])
    pcm = np.frombuffer(data, '<f4').reshape(-1, signal.shape[1])
    if not (np.max(np.abs(pcm)) < .98 and .10 < np.sqrt(np.mean(pcm**2)) < .20):
        raise ValueError(f'Unexpected level in {path}')
    if loop and np.max(np.abs(pcm[-1] - pcm[0])) > .02:
        raise ValueError(f'Discontinuity at loop boundary in {path}')
    print(f'{name:12} {len(signal)/RATE:6.2f}s  {path.stat().st_size/1024:6.1f} KiB')


def locations():
    # The six local pieces start on D, F, A, D, E and F#. Long notes
    # are roots or open fifths, leaving the harmony to the score.
    t = clock(16 * 60 / 128)
    cycle = TAU * t / (16 * 60 / 128)
    port = .67 * drone(t, 38, 3) + .32 * drone(t, 45, 2)
    port += .37 * air(t, 175, 78) * (1 + .5 * np.sin(cycle))
    # A tug throttles down, then disappears behind the station.
    u = clock(4.4)
    tug = tone(u, 199 - 48 * np.tanh(u - 1.8), .54, 2.05) + .7 * air(u, 550, 160)
    passing = np.zeros_like(t)
    add(passing, 1.3, tug * taper(u, 1.55, 2.25), .26)
    # Short welding flashes across the dock from the passing vehicle.
    u = clock(.28)
    for start in [.73, .84, 5.97, 6.29, 6.73]:
        add(passing, start, air(u, 1810, 630) * taper(u, .014, .23), .18)
    room('breakwater', port, passing, .76 * np.sin(cycle - .23))

    span = 32 * 60 / 156
    t = clock(span)
    cycle = TAU * t / span
    drift = drone(t, 29, 2) * (.44 + .14 * np.sin(cycle))
    drift += .51 * air(t, 132, 65) + .17 * air(t, 393, 48) * (1 + np.cos(cycle))
    drift += .24 * drone(t, 60, 5, .38) * np.sin(cycle)
    debris = .21 * drone(t, 65, 2, .51) * np.sin(cycle + .34)
    debris += .087 * air(t, 1244, 109) * (1 + np.sin(3 * cycle))
    room('drift', drift, debris, .78 * np.sin(cycle))

    # An ore press, a connecting rod and the valve on the return stroke.
    t = clock(16 * 60 / 150)
    ore = drone(t, 33, 7, .42) * .42 + air(t, 156, 104) * .46
    valve = np.zeros_like(t)
    u = clock(.63)
    for i in range(4):
        start = .15 + 1.60 * i
        add(ore, start, strike(65, .92, .45), 1.48 if i == 0 else .94)
        add(valve, start + .31, strike(172, .64, .76), .78)
        add(valve, start + .54, air(u, 745, 345) * taper(u, .08, .52), .46)
        if i == 2:
            add(ore, start + .92, strike(171, .44, 1), .74)
    room('cinder', ore, valve, -.66)

    # A breathing apparatus running on emergency power.
    t = clock(16 * 60 / 132)
    ventilator = .38 * drone(t, 38, 2) + .36 * drone(t, 45, 5, .14)
    ventilator += .24 * air(t, 235, 160)
    oxygen = np.zeros_like(t)
    for start in [.12, 3.76]:
        u = clock(2.85)
        inhale = air(u, 695, 285) * taper(u, 1.20, 1.35)
        valve = tone(u, 153 + 28 * np.sin(1.64 * u)) * taper(u, .91, 1.84)
        add(ventilator, start, .45 * valve)
        add(oxygen, start, .39 * inhale)
        add(ventilator, start + 1.75, strike(98, .53, .75), .7)
    room('mercy', ventilator, oxygen, .55)

    t = clock(16 * 60 / 144)
    reach = .69 * drone(t, 40, 4, .55) + .23 * drone(t, 47, 3)
    reach += air(t, 102, 70) * .34
    # The shadow of a carrier passes from one side of the fleet to the other.
    u = clock(4.8)
    sweep = (tone(u, 297 - 48 * np.tanh(u - 2), .82, 1.51) + air(u, 378, 132))
    shadow = np.zeros_like(t)
    add(shadow, .96, sweep * taper(u, 2.4, 2.4), .46)
    room('reach', reach, shadow, .86 * np.tanh(1.32 * (t - 3.3)))

    t = clock(16 * 60 / 140)
    cycle = TAU * t / (16 * 60 / 140)
    court = drone(t, 30, 9, .52) * .42 + drone(t, 37, 4, .34) * .37
    court += .38 * drone(t, 54, 8) * np.cos(cycle) + .25 * air(t, 200, 94)
    scramble = .11 * air(t, 732, 183) * (1 + np.cos(cycle * 3))
    # A broken carrier signal is still broadcasting in the transmitter room.
    for tick in [.8, 1.06, 2.38, 3.1, 4.86, 5.13, 5.39]:
        add(scramble, tick, bell(61, .78, 1.51, 1), .47)
    room('court', court, scramble, .7 * np.cos(cycle))


def details():
    # Gantry brakes, first impact, return, vent.
    t = clock(2.6)
    u = clock(.82)
    crane = np.zeros_like(t)
    add(crane, .015, tone(u, 212 - 66 * u, 1.3, 2.4) * taper(u, .52, .12), .22)
    add(crane, .65, strike(131, 1.32, .9), 1.14)
    add(crane, .91, strike(84, 1.55, .64), .76)
    add(crane, 1.08, air(u, 1350, 485) * taper(u, .05, .74), .21)
    render('gantry', crane)

    # A five-note burst that answers itself through a degraded channel.
    t = clock(2.74)
    beacon = np.zeros_like(t)
    for at, note, length in [(.04, 72, .21), (.31, 72, .19), (.62, 77, .68),
                            (1.54, 72, .21), (1.82, 65, .58)]:
        u = clock(length)
        dropout = 1 - .29 * np.sin(TAU * 13.4 * u) ** 10
        freq = hz(note) * (1 - .012 * u + .0018 * np.sin(TAU * 4 * u))
        call = (tone(u, freq, .32, 2.02) + .17 * air(u, 885, 350)) * dropout
        add(beacon, at, call * taper(u, .025, length * .55), .51 if at > 1.5 else 1.0)
    add(beacon, .146, beacon.copy(), .19)
    render('beacon', beacon)

    pulse = np.zeros_like(clock(1.4))
    for at, note in [(.03, 69), (.36, 62)]:
        add(pulse, at, bell(note, .84, .46))
        add(pulse, at + .065, strike(92, .42, .36), .38)
    render('monitor', pulse)

    t = clock(1.7)
    sweep = tone(t, 181 + 702 * (t / 1.7) ** 2, .74, 2.5) * taper(t, .97, .61)
    add(sweep, 1.17, air(clock(.48), 1045, 265) * taper(clock(.48), .074, .38), .47)
    render('radar', sweep)


def combat():
    # Two bars of unpitched percussion. The mixer changes the playback
    # rate to follow the score and opens this layer as patrols engage.
    beat = 60 / 144
    t = clock(beat * 8)
    chase = air(t, 205, 94) * (.03 + .019 * np.sin(TAU * t / beat))
    for i in [0, 3, 7, 10, 12, 16, 19, 22, 25, 27]:
        u = clock(.32)
        note = 64 if i % 16 == 0 else 92 if i % 2 else 73
        thump = tone(u, note + 127 * np.exp(-u * 28), .57 * np.exp(-u * 19), 1.6)
        thump += .24 * air(u, 476, 235) * np.exp(-u * 39)
        add(chase, beat * i / 4, thump * taper(u, .005, .14) * np.exp(-u * 12),
            1 if i % 16 == 0 else .56)
    for i in [2, 6, 14, 20, 26, 28]:
        add(chase, beat * i / 4, strike(177, .31, .87), .29)
    render('pursuit', chase, True)

    t = clock(2.02)
    rise = air(t, 240, 137) + tone(t, 72 + 31 * t, 1.23, 2.5)
    result = .40 * rise * taper(t, .81, 1.21)
    add(result, .64, strike(55, 1.36, .53), 1.6)
    add(result, .78, strike(83, 1.13, .78), .92)
    render('bridge', send(result, .32))


def radio_and_items():
    for crew in [False, True]:
        t = clock(.74)
        hiss = air(t, 1490, 711)
        msg = hiss * (.031 + .42 * np.exp(-t * 48)) * taper(t, .002, .24)
        for i, note in enumerate([62, 69, 74] if crew else [72, 67]):
            u = clock(.13)
            clocked = np.floor(u * 65) / 65
            syllable = tone(u, hz(note) * (1 - .22 * clocked), .62, 2.09)
            add(msg, .052 + i * .128, syllable * taper(u, .008, .054), .7)
        add(msg, .5, strike(246, .15, .71), .29)
        render('crew' if crew else 'radio', msg)

    # The wingmate's opening pair, interrupted before the answer.
    t = clock(1.58)
    lost = np.zeros_like(t)
    for at, note in [(.012, 62), (.175, 69), (.334, 65)]:
        add(lost, at, bell(note, .42, .82))
    u = clock(.93)
    carrier = tone(u, 279 * np.exp(-1.64 * u), .63, 2.109)
    crackle = air(u, 985, 524) * (.36 + .29 * np.cos(TAU * 11.8 * u))
    drop = np.clip(1 - 2 * u, 0, 1) * carrier + crackle
    add(lost, .38, drop * taper(u, .17, .58))
    render('lost', send(lost, .16))

    for level in [False, True]:
        out = np.zeros_like(clock(.98 if level else .44))
        for i, note in enumerate([62, 69, 74, 81] if level else [79, 74]):
            add(out, .012 + i * (.098 if level else .068),
                bell(note, .56 if level else .3, .98, -1.3), 1 - i * .065)
        render('level' if level else 'pickup', send(out))


def transit():
    # Stretch a train of impulses toward the instant the image clears.
    # The FM harmonics converge to a fifth on arrival. The reverse flight
    # has a lower, falling contour and a much softer release.
    for back in (False, True):
        t = clock(1.12)
        x = np.minimum(t / .45, 1)
        warp = 1 - (1 - x) ** 3
        sweep = (2.55 - 1.55 * warp) if back else (.37 + .63 * warp)
        glow = tone(t, 146.83 * sweep, .32 + .88 * (1 - warp), 1.99)
        glow += .6 * tone(t, 220 * sweep, .55, 2.002)
        echo = np.exp(-t * 1.38)
        wind = air(t, 784, 504)
        grains = np.maximum(0, np.sin(TAU * (13 * warp + t))) ** 3
        tail = .73 * glow + wind * (.13 + .65 * grains) + .5 * tone(t, 73.4 * sweep)
        tail *= echo * taper(t, .082, .65)
        add(tail, .396, strike(72 if back else 95, .69, .77))
        add(tail, .422, bell(69 if back else 74, .54, .63), .77)
        render('return' if back else 'cross', send(tail, .25), rms=.18)


def ministry():
    # One brass player, two articulations. The game places individual
    # notes on the score's sixteenths and retunes them to the current bar.
    for held in [False, True]:
        t = clock(.86 if held else .29)
        tick = np.floor(t * 96) / 96
        scoop = -1.35 * np.exp(-tick * 53)
        vibrato = .11 * np.sin(TAU * 5.2 * tick) * np.clip(4 * tick - .65, 0, 1)
        freq = hz(55 if held else 50) * 2 ** ((scoop + vibrato) / 12)
        lip = .58 + 1.52 * np.exp(-t * 16) + .15 * np.sin(TAU * 3 * tick)
        brass = tone(t, freq, lip, 1) + .31 * tone(t, 2.007 * freq, lip * .39)
        brass += .29 * tone(t, .996 * freq, .63, 2) + .13 * air(t, 894, 405) * np.exp(-t * 31)
        brass *= taper(t, .014, .55 if held else .15) * np.exp(-t * (1.2 if held else 4))
        render('horn_hold' if held else 'horn_hit', send(brass, .18), rms=.14)

    # The first sound describes the attack, the last part counts down.
    # Each signal ends early to leave space for the actual shot.
    t = clock(.37)
    x = t / t[-1]
    rush = tone(t, 188 + 601 * x ** 2, .36 + .91 * x, 1.49)
    rush += .51 * air(t, 700, 305) * (1 - x) + .37 * tone(t, 378 - 214 * x)
    render('rush', rush * taper(t, .022, .096))

    mines = np.zeros_like(clock(.78))
    for at, note in [(0, 73), (.31, 69), (.54, 61)]:
        add(mines, at, strike(hz(note) * .5, .29, .63), .66)
        add(mines, at + .027, bell(note, .25, .71, -1.8))
    render('mines', mines)

    fan = np.zeros_like(clock(.32))
    for i in range(4):
        u = clock(.118)
        tooth = tone(u, (255 + 97 * i) * (1 + 3.6 * u), 1.27, 2.16)
        tooth += .26 * air(u, 1350, 410) * np.exp(-u * 43)
        add(fan, .064 * i, tooth * taper(u, .004, .068))
    render('volley', fan)

    t = clock(.58)
    ring = tone(t, 420 + 120 * np.cos(TAU * t / .58), .87, 1.5)
    ring += .4 * tone(t, 725 - 613 * t, .61, 2.002)
    ring *= .7 - .25 * np.cos(TAU * t / .29)
    render('shockwave', ring * taper(t, .03, .14))

    # Two tuning forks draw together and the beat frequency disappears.
    t = clock(.86)
    spread = 71 * (1 - t / t[-1]) ** 3
    target = tone(t, 625 - spread, .62) + tone(t, 625 + spread, .4)
    target *= (.28 + .11 * np.sin(TAU * t / .23)) * taper(t, .035, .16)
    for at in [.0, .34, .56, .71]:
        add(target, at, bell(78, .105, .71, .15), .64)
    render('sights', target)


def prizes():
    # Epic and legendary items share a rising pair. The latter opens
    # into a wider second answer above the ordinary pickup register.
    for legendary in [False, True]:
        out = np.zeros_like(clock(1.36 if legendary else .85))
        for at, note in [(0, 69), (.095, 76), (.246, 83)]:
            add(out, at, bell(note, .56, .61, -1.6))
            add(out, at + .024, bell(note - 12, .45, .57), .46)
        if legendary:
            for at, note in [(.375, 81), (.51, 88)]:
                add(out, at, bell(note, .82, .58), .69)
                add(out, at, bell(note - 12, .77, .78), .74)
            add(out, .27, strike(222, .75, .35), .58)
        render('legendary' if legendary else 'epic', send(out, .31))

    # A living graft takes a breath, then sings the same interval.
    t = clock(1.05)
    airways = .11 * air(t, 995, 325) * np.sin(TAU * 2.24 * t) ** 2
    for at, note, bend in [(0, 57, -4.4), (.112, 64, 2.3), (.31, 71, -3.1)]:
        u = clock(.68)
        freq = hz(note) * 2 ** ((bend * np.exp(-u * 15) + .33 * np.sin(TAU * 7.4 * u)) / 12)
        purr = tone(u, freq, .24 + .92 * np.exp(-u * 8), 1.51)
        purr += .51 * tone(u, 2.003 * freq, .42)
        add(airways, at, purr * taper(u, .033, .43) * np.exp(-u * 4.3))
    render('living', send(airways, .23))

    # A confiscated Ministry part snaps into the bay. Its high, delayed
    # double chime clears the downbeat of the victory horn.
    latch = np.zeros_like(clock(1.08))
    add(latch, .006, strike(302, .19, .91))
    add(latch, .092, strike(164, .31, .78), .78)
    for at, note in [(.216, 76), (.361, 83)]:
        add(latch, at, bell(note, .65, .49, -.85), .89)
        add(latch, at + .028, bell(note + .087, .56, .34), .54)
    render('bounty', send(latch, .21), rms=.14)


def commanders():
    # Three short instruments tuned to the live chord by the mixer.
    # Each leaves a very different tail between the attacks of Siege.
    t = clock(.43)
    anvil = strike(hz(50), .43, .69)
    anvil += .43 * tone(t, hz(50) * (1 + .5 * np.exp(-t * 68)), 1.32, 2.03) * np.exp(-t * 9)
    render('anvil', send(anvil, .13), rms=.14)
    t = clock(.56)
    glass = tone(t, hz(62) * (1 + .005 * np.cos(TAU * 7 * t)), .54, 2.001)
    glass += .34 * tone(t, hz(74) - .94, .26) + .10 * air(t, 815, 155)
    glass *= taper(t, .035, .32) * np.exp(-t * 4)
    render('glass', send(glass, .27), rms=.14)
    t = clock(.61)
    organ = sum(g * tone(t, hz(55) * n, .24, 2)
                for n, g in [(1, 1), (2.003, .53), (3.0, .37), (3.993, .14)])
    organ *= taper(t, .019, .38) * (.71 + .29 * np.cos(TAU * 3.85 * t))
    render('edict', send(organ, .17), rms=.14)

    # Krail. Two piston latches and a pressure valve winding up.
    t = clock(.83)
    stamp = .28 * air(t, 818, 390) * taper(t, .53, .17)
    stamp += .51 * tone(t, 133 + 287 * t ** 2, 1.51, 2.44) * taper(t, .4, .12)
    for at, key in [(.005, 137), (.31, 206), (.57, 274)]:
        add(stamp, at, strike(key, .27, .78))
    render('press', stamp)
    t = clock(.43)
    ram = strike(89, .43, .66) + .61 * air(t, 590, 310) * np.exp(-t * 14)
    ram += .74 * tone(t, 62 + 104 * np.exp(-t * 32), .72) * np.exp(-t * 9)
    render('slam', ram)

    # Ives. The courier pulses like a heart monitor. Its two intervals
    # recur stretched apart on the blade and folded over on quarantine.
    serum = np.zeros_like(clock(1.27))
    for i, at in enumerate([.002, .49, .86]):
        for delay, key in [(0, 74), (.108, 69)]:
            add(serum, at + delay, bell(key, .305, .43, 2), .74 + .10 * i)
        add(serum, at, strike(123, .28, .36), .64)
    render('serum', serum)
    t = clock(.75)
    slip = np.sin(np.pi * np.minimum(t / .62, 1) * .5) ** 2
    blade = tone(t, hz(69 + 5 * slip), .43, 2.002)
    blade += .64 * tone(t, hz(81 - 7 * slip), .24, 2.03)
    blade += .20 * air(t, 1613, 429)
    blade *= taper(t, .09, .16) * (.73 + .27 * np.sin(TAU * 8.5 * t))
    render('scalpel', blade)
    t = clock(.92)
    field = .23 * air(t, 415, 160)
    for at, key in [(.01, 69), (.22, 74), (.45, 69), (.63, 74)]:
        u = clock(.24)
        cell = tone(u, hz(key) * (1 + .21 * u), .55, 1.52) * taper(u, .022, .18)
        add(field, at, cell)
    render('quarantine', field)

    # Voss. A dispatch answers itself at the same interval as the
    # forthcoming explosions. The sweep winds a rotor in the other register.
    echo = np.zeros_like(clock(.9))
    for at, gain in [(0, 1), (.45, .79)]:
        for offset, key in [(0, 62), (.087, 69), (.158, 74)]:
            add(echo, at + offset, bell(key, .24, .96, -1.16), gain)
    render('decree', echo)
    t = clock(.99)
    shutter = .32 + .68 * np.cos(np.pi * (3.9 * t + 8.8 * t ** 2)) ** 2
    rotor = tone(t, 269 + 201 * t, .89, 1.5) + .58 * tone(t, 531 + 408 * t)
    rotor += .25 * air(t, 531, 340)
    render('sweep', rotor * shutter * taper(t, .03, .145))

    # A single two-note falling release marks the attacker's exposed
    # armor. The sustained part is deliberately left to the player's guns.
    t = clock(.52)
    opened = .23 * air(t, 970, 292) * np.exp(-t * 15)
    for at, key in [(.01, 77), (.112, 69)]:
        add(opened, at, bell(key, .38, .56, 1.4))
    render('breach', send(opened, .14))


def shipping():
    # Retain the six notes of the gate discovery in effects.py. Soften the
    # opening pair to leave the radio room, then let the top notes answer.
    finding = np.zeros_like(clock(.96))
    for i, key in enumerate([69, 74, 76, 81, 78, 86]):
        add(finding, .061 + .098 * i, bell(key, .40, .47, -.52), [.48, .53, .61, .87, .77, .92][i])
    render('discovery', finding, rms=.14)

    # A pair of propulsors with slightly different bearing speeds. The
    # carrier and blade counts complete whole cycles inside the loop.
    t = clock(4)
    angle = TAU * t / 4
    blades = np.cos(33 * angle + .43 * np.sin(angle))
    other = np.cos(35 * angle + .38 * np.sin(2 * angle))
    engine = .54 * np.sin(423 * angle + .34 * blades)
    engine += .37 * np.sin(429 * angle + .26 * other)
    engine += .41 * np.sin(1363 * angle + 1.13 * blades) * (.77 + .23 * other)
    engine += .24 * air(t, 323, 104) * (1 + .5 * blades)
    engine += .13 * air(t, 986, 149) * (.62 + .34 * np.sin(3 * angle))
    render('hauler', engine, True, rms=.135)

    # Drive collapse has the same overtone as the running engine, falling
    # through the pitch of a steel latch before escaping through a valve.
    t = clock(.64)
    brake = tone(t, 334 * np.exp(-2.28 * t), .88, 1.57) * taper(t, .013, .34)
    brake += air(t, 1380, 538) * taper(t, .055, .52) * .35
    add(brake, .305, strike(135, .28, .79), .68)
    render('brake', brake)

    # A pulsing low pair followed by a rising whine marks the live wake.
    t = clock(.79)
    gate = .65 - .33 * np.cos(TAU * t * (3 + t * 4.7))
    plume = tone(t, 287 + 675 * t ** 2, .76, 1.5) + .25 * air(t, 910, 270)
    plume *= gate * taper(t, .042, .12)
    for at in [0, .17]:
        add(plume, at, strike(169, .22, .68), .89)
    render('wake', plume)

    # Individual magnetic contacts. Their pitch follows actual progress,
    # so backing away never leaves a countdown running in empty space.
    pin = np.zeros_like(clock(.36))
    add(pin, .002, strike(262, .17, .59), .75)
    add(pin, .058, bell(74, .29, .48, -1.5), .68)
    render('contact', pin)

    # A heavy coupling closes first. The confirmation comes in below
    # the much brighter blueprints and rare item chimes.
    lock = np.zeros_like(clock(1.04))
    for at, key in [(.0, 143), (.106, 86)]:
        add(lock, at, strike(key, .32, .84))
    for at, key in [(.21, 50), (.335, 57), (.52, 62)]:
        add(lock, at, bell(key, .51, .82, .63))
        add(lock, at + .012, bell(key + 12, .34, .43), .26)
    render('secured', send(lock, .18))


def coast():
    # Two wave trains swell and recede at different speeds. Scatter the
    # upper part of the wash across the speakers, keep the swell centered.
    t = clock(12.5)
    angle = TAU * t / t[-1]
    swell = (.57 + .36 * np.sin(3 * angle) + .07 * np.sin(7 * angle + .1)) ** 2
    foam = (.57 + .32 * np.sin(3 * angle - .49) + .11 * np.cos(5 * angle)) ** 2
    deep = .47 * air(t, 139, 95) * (.73 + .27 * swell)
    deep += .36 * air(t, 321, 163) * (.44 + .56 * swell)
    deep += .32 * drone(t, 31, 3) * (.53 + .47 * np.cos(angle))
    shore = air(t, 770, 360) * foam * .49
    shore += air(t, 1860, 850) * np.roll(foam, RATE // 3) * .19
    # A few tiny bubbles climb the stereo image on the receding tide.
    for at in [.93, 1.19, 1.27, 5.53, 5.76, 9.2]:
        u = clock(.14)
        bubble = tone(u, rng.uniform(480, 890) * (1 - .57 * np.exp(-u * 36)))
        add(shore, at, bubble * taper(u, .005, .09) * np.exp(-u * 27), .38)
    room('saltglass', deep, shore, .81 * np.sin(2 * angle + .7))

    # Descent starts in rarefied air, passes through cloud, then opens
    # into a wide stereo wash. The first half-second leaves room for comms.
    t = clock(1.88)
    whistle = tone(t, 161 + 476 * np.exp(-1.72 * t), .45, 1.98)
    spray = .44 * air(t, 231, 111) + .21 * air(t, 1480, 520)
    dive = (.41 * whistle + spray) * taper(t, .62, 1.24)
    add(dive, .73, strike(98, 1.04, .31), .75)
    render('descent', send(dive, .34))

    # Pilot wake. A repeating wash under the keel with three short
    # splashes breaking up the steady white noise at cruising speed.
    t = clock(3.73)
    angle = TAU * t / 3.73
    wake = air(t, 470, 238) * (.58 + .19 * np.sin(4 * angle))
    wake += air(t, 1214, 538) * (.24 + .14 * np.sin(3 * angle + .5))
    for at in [.26, .93, 2.61]:
        u = clock(.63)
        add(wake, at, air(u, 2490, 892) * taper(u, .096, .48), .43)
    render('spray', wake, True, .13)

    # A sonar call and its distant reflection. The little organisms
    # answer the same note up two octaves, a rising G major triad.
    t = clock(1.64)
    buoy = np.zeros_like(t)
    for at, key, gain in [(0, 43, 1), (.32, 50, .82), (.97, 50, .42)]:
        u = clock(.67)
        whistle = tone(u, hz(key) * (1 + .12 * np.exp(-u * 19)), .55, 2.04)
        add(buoy, at, whistle * taper(u, .11, .39), gain)
    render('buoy', buoy)
    t = clock(.73)
    light = tone(t, hz(67) * (1 - .36 * np.exp(-t * 53)), .57, 2.01)
    light *= taper(t, .023, .31) * np.exp(-3.5 * t)
    add(light, .086, bell(79, .47, .63, 1.38), .52)
    add(light, .248, bell(86, .46, .46), .27)
    render('biolight', send(light, .28))


def salt_score():
    """Three independent eight-bar parts for Whitewater, tools/frontier.py.

    Each returns to the start of the harmony five times per 75-second
    song. All three can enter anywhere, including in the middle of a bar.
    """
    beat = 60 / 128
    water = np.zeros_like(clock(32 * beat))
    iron = np.zeros_like(water)
    brass = np.zeros_like(water)
    roots = [43, 50, 52, 48, 45, 47, 48, 50]
    # A descending three-note call, G D B, gradually answers the opening
    # phrase higher up. The upbeats leave the lead's downbeats alone.
    calls = [
        [(1.5, 67, .52), (2.25, 62, .42), (2.93, 59, .94)],
        [(.44, 57, 1.63)],
        [(.55, 59, .65), (1.52, 62, .51), (2.25, 64, 1.59)],
        [(1.44, 67, 1.91)],
        [(.52, 69, .72), (1.51, 64, .67), (2.31, 60, 1.44)],
        [(.45, 59, 1.75), (2.47, 62, 1.17)],
        [(1.49, 64, .55), (2.26, 67, .52), (2.94, 72, .83)],
        [(.47, 69, 1.32), (2.55, 62, 1.17)]
    ]
    for bar, root in enumerate(roots):
        start = 4 * bar * beat
        for position, key, length in calls[bar]:
            u = clock(length * beat)
            glide = .043 * np.exp(-u * 31)
            trill = .0052 * np.sin(TAU * 4.85 * u) * np.minimum(1, 3.1 * u)
            pitch = hz(key) * (1 - glide + trill)
            reed = tone(u, pitch, .52 + .44 * np.exp(-7 * u), 2.01)
            reed += .36 * tone(u, pitch * 1.004, .41, 1.0)
            reed *= taper(u, .061, min(.25, u[-1] * .54))
            add(water, start + beat * position, reed)
        # Mechanical strokes behind the beat leave the snare clear.
        for j, row in enumerate([0, 3, 7, 10] if bar % 2 == 0 else [0, 6, 11]):
            u = clock(.39)
            stamp = tone(u, hz(root) + 139 * np.exp(-u * 41),
                         .47 + 1.41 * np.exp(-u * 19), 1.49)
            stamp *= np.exp(-u * 7) * taper(u, .006, .19)
            at = start + .019 + beat * row / 4
            add(iron, at, stamp, 1 if j == 0 else .56)
            add(iron, at + .042, strike(144, .26, .82), .33)
        add(iron, start + beat * 3.3, strike(hz(root + 12), .31, .79), .53)
        # Dredge Nine answers in pairs. Accent the pickup a fifth above
        # the main note, then open the valve on the next downbeat.
        for j, (row, interval) in enumerate([(0, 0), (6, 7), (8, 0), (13, 7)]):
            if j == 3 and bar in [2, 5]:
                continue
            u = clock((.41 if j % 2 else 1.13) * beat)
            pitch = hz(root + interval) * (1 - .17 * np.exp(-u * 34))
            valve = tone(u, pitch, .73 + 1.56 * np.exp(-u * 6), 1.0)
            valve += .45 * tone(u, pitch * 2.011, .77, .5)
            valve *= taper(u, .04, .11) * np.exp(-1.74 * u)
            add(brass, start + row * beat / 4, valve, .53 if j % 2 else 1)
    render('sluice', iron, True)
    render('shoal', send(water, .31), True)
    render('dredge', send(brass, .14), True)


def tide_signals():
    # Geyser sends three pulses at the same spacing as the three locks.
    t = clock(.89)
    flow = air(t, 397, 170) * .21 * taper(t, .47, .31)
    for i in range(3):
        u = clock(.41)
        pressure = tone(u, hz(57 + 5 * i) * (1.17 - .67 * np.exp(-13 * u)), 1.32, 2.05)
        add(flow, .074 + .14 * i, pressure * taper(u, .017, .32))
    render('geyser', flow)
    # The beam cuts first in the center, then converges from both sides.
    t = clock(.97)
    first = np.zeros_like(t)
    add(first, .01, bell(84, .29, 1.03, -2.4))
    u = clock(.62)
    seam = tone(u, 388 + 423 * u, .65, 2.08) + tone(u, 946 - 526 * u, .46)
    add(first, .32, seam * taper(u, .043, .14), .54)
    render('shear', first)
    # Bloom. An inverted fifth curls away into a narrow band of air.
    t = clock(1.05)
    hiss = air(t, 1480, 413) * (1 - np.exp(-t * 2.7))
    pulse = .71 + .29 * np.cos(TAU * (2.6 * t + 2.8 * t ** 2))
    petals = tone(t, 348 - 105 * t, .84, 1.5) + .48 * tone(t, 522 + 13 * np.sin(TAU * t))
    render('bloom', (petals + .38 * hiss) * pulse * taper(t, .086, .19))
    # A double sonar marker for Breaker's opening. The crest that follows
    # carries the same pitch so the safe lane has a continuous bearing.
    sonar = np.zeros_like(clock(1.01))
    for at, key, size in [(0, 69, .45), (.35, 69, .33), (.63, 74, .37)]:
        u = clock(size)
        marker = tone(u, hz(key) * (1 + .19 * np.exp(-33 * u)), .49, 1.99)
        add(sonar, at, marker * taper(u, .022, .17))
    render('breaker', sonar)
    t = clock(1.8)
    wave = air(t, 296, 125) + .54 * air(t, 1090, 413)
    wave += .69 * tone(t, hz(74) + 5.4 * np.sin(TAU * 2.3 * t))
    render('crest', wave * taper(t, .18, .64), rms=.13)

    # Lower, short material for the actual impacts. The spout follows the
    # three staggered blasts, the split beam opens up after its first cut.
    spout = np.zeros_like(clock(.79))
    for i in range(3):
        u = clock(.5)
        spray = air(u, 423 + 154 * i, 290) + .28 * air(u, 2100, 540)
        spray += tone(u, 148 - 121 * u, .92)
        add(spout, .14 * i, spray * taper(u, .018, .44))
    render('spout', spout)
    cut = np.zeros_like(clock(.81))
    for at, rate in [(0, 855), (.37, 429)]:
        u = clock(.43)
        ray = tone(u, rate * np.exp(-3.8 * u), 1.27, 1.51)
        add(cut, at, (ray + .26 * air(u, 1112, 656)) * taper(u, .007, .36))
    render('cut', cut)

    # A steam horn with a short opening blast and a final pair below
    # half hull. Both settle before Dredge gives its next attack order.
    for name, attacks in [('foghorn', [(0, 43)]), ('overdrive', [(0, 50), (.21, 55)])]:
        call = np.zeros_like(clock(.58 + attacks[-1][0]))
        for at, key in attacks:
            u = clock(.58)
            hz1 = hz(key) * (.82 + .18 * (1 - np.exp(-52 * u)))
            pipe = tone(u, hz1, 1.32, 2.02) + .62 * tone(u, hz1 * 1.505, .64)
            pipe += air(u, 635, 230) * .36 * np.exp(-22 * u)
            add(call, at, pipe * taper(u, .036, .39))
        render(name, send(call, .16))


# Three signatures shared by the crew radio, weapons and the answering
# part in Shelter. Rook climbs an octave, Kit resolves down by a step
# into a fifth and Nox repeats a low note then drops a fourth.
PILOTS = ('rook', 'kit', 'nox')
CALLS = ((62, 69, 74), (77, 76, 69), (62, 62, 57))


def pilot_note(i, key, span):
    t = clock(span)
    pitch = hz(key)
    if i == 0:
        rate = pitch * (1 - .094 * np.exp(-t * 83))
        note = tone(t, rate, .51 + .88 * np.exp(-t * 26), 1.01)
        note += .33 * tone(t, rate * 2.008, .39)
        attack = .009
    elif i == 1:
        rate = pitch * (1 + .043 * np.exp(-t * 23) + .004 * np.sin(TAU * t * 5.7))
        note = tone(t, rate, .33, 2.02) + .56 * tone(t, rate * .499, .28, 1.99)
        attack = .024
    else:
        rate = pitch * (1 + .24 * np.exp(-t * 62))
        note = tone(t, rate * .5, .83 + 1.45 * np.exp(-t * 16), 2.013)
        note += .77 * tone(t, rate, .47 + .66 * np.exp(-t * 13), 1.01)
        attack = .006
    return note * taper(t, attack, span * .57) * np.exp(-1.46 * t / span)


def crew_signals():
    for i, pilot in enumerate(PILOTS):
        notes = CALLS[i]
        # Pick up the end of the radio handshake. Avoid another loud
        # squelch when a contract or a standby order is acknowledged.
        reply = np.zeros_like(clock(.88))
        for n, key in enumerate(notes):
            add(reply, .19 + .125 * n, pilot_note(i, key, .36 if n == 2 else .18))
        render(pilot, send(reply, .15))

        # The distress call repeats the first pair. In the farewell
        # their last note drifts flat behind the existing carrier noise.
        help_call = np.zeros_like(clock(.95))
        for n in range(4):
            at = (.014, .144, .394, .524)[n]
            add(help_call, at, pilot_note(i, notes[n % 2], .23))
            add(help_call, at, bell(76, .12, 1.2, 1), .39)
        render(pilot + '_cover', help_call)
        end = np.zeros_like(clock(1.63))
        for n, key in enumerate(notes):
            note = pilot_note(i, key, .46 if n < 2 else .76)
            if n == 2:
                pos = np.arange(len(note))
                note = np.interp(pos * (1 - .145 * pos / len(note)), pos, note)
            add(end, .31 + n * .23, note, 1 if n < 2 else .54)
        render(pilot + '_last', send(end, .31))

        honor = np.zeros_like(clock(1.38))
        for n, key in enumerate(notes):
            add(honor, .045 + .15 * n, pilot_note(i, key, .43))
        for key, at in [(50, .36), (57, .49), (62, .62), (69, .69)]:
            add(honor, at, pilot_note(i, key, .61), .64)
            add(honor, at + .047, bell(key + 12, .56, .72), .36)
        render(pilot + '_rank', send(honor, .25))


def crew_weapons():
    # Match every salvo, including the fourth run earned on promotion.
    for count in (3, 4):
        t = clock(.89)
        wind = tone(t, 325 - 181 * t, .87, 1.51) + air(t, 470, 250)
        fire = .21 * wind * taper(t, .17, .59)
        for i in range(count):
            u = clock(.19)
            bolt = tone(u, 217 + 818 * np.exp(-u * 29), .96, 1.93)
            bolt += .38 * air(u, 1260, 710) * np.exp(-u * 16)
            bolt *= taper(u, .005, .14)
            add(fire, .15 * i, bolt)
            add(fire, .15 * i + .034, bolt, .48)
            add(fire, .15 * i, pilot_note(0, (62, 69, 74, 81)[i], .29), .84)
        render('crossfire' if count == 3 else 'strafe', fire)

    # The seal closes under pressure. A low oscillation steadies as
    # Kit restores the pilot's hull.
    t = clock(.87)
    pressure = tone(t, 146.83 * (1 - .37 * np.exp(-11 * t)), .57)
    patch = (.52 * pressure + .31 * air(t, 580, 277)) * taper(t, .063, .54)
    for i, key in enumerate(CALLS[1]):
        add(patch, .03 + .12 * i, pilot_note(1, key, .46))
    add(patch, .47, strike(244, .38, .54), .57)
    render('patch', patch)

    # A hard edge over a falling sub-octave, followed by a short
    # electrical arc. The initial shot needs space for the dash sound.
    t = clock(.86)
    snap = tone(t, 87 + 861 * np.exp(-t * 32), 1.36, 2.14)
    snap += .53 * air(t, 950, 477)
    beam = snap * np.exp(-t * 12) * taper(t)
    arc = tone(t, 517 + 365 * np.exp(-t * 3.4), .83 + np.sin(62 * t), 1.54)
    beam += arc * .44 * taper(t, .07, .64)
    for i, key in enumerate(CALLS[2]):
        add(beam, [.01, .111, .197][i], pilot_note(2, key, .52 if i == 2 else .26), .81)
    render('railburst', beam)


def harbor():
    # A low, restrained engine loop. The moving vessel's actual bearing
    # and the speed of its approach control position, pitch and level.
    t = clock(3.86)
    wobble = np.sin(23 * TAU * t / 3.86)
    hull = .53 * drone(t, 38, 2) + .37 * drone(t, 45, 3)
    hull += (.41 + .069 * wobble) * air(t, 182, 82)
    hull += .18 * air(t, 712, 324) + .09 * drone(t, 62, 4)
    render('ferry', hull, True)
    t = clock(.79)
    berth = .37 * air(t, 542, 312) * taper(t, .11, .59)
    add(berth, .026, strike(119, .49, .72))
    add(berth, .18, strike(188, .55, .61), .84)
    add(berth, .241, bell(69, .32, .39), .39)
    render('mooring', send(berth, .22))

    # Shelter in tools/score.py has three eight-bar phrases. Chord tones
    # guide each pilot's answer without duplicating the melody or snare.
    beat = 60 / 128
    chords = ((38, 3), (34, 4), (41, 4), (36, 4), (43, 3), (38, 3), (34, 4), (33, 4))
    tracks = [np.zeros_like(clock(32 * beat)) for i in range(5)]
    for bar, (root, third) in enumerate(chords):
        at = bar * 4 * beat
        # A held note on either side of the call lets Rook's high
        # answer, Kit's sigh and Nox's brass breathe between phrases.
        if bar in (0, 2, 4, 7):
            motifs = ((12, 19, 24), (24 + third, 26, 19), (12, 12, 7))
            for i, pattern in enumerate(motifs):
                for n, interval in enumerate(pattern):
                    when = at + beat * (1.73 + (.25 if i != 1 else .41) * n)
                    sustain = .68 if n == 2 else .28
                    add(tracks[i], when, pilot_note(i, root + interval + 12, sustain))
        else:
            for i in range(3):
                add(tracks[i], at + .44 * beat, pilot_note(i, root + 19, .89), .56)

        # Freed witnesses and rescued life bring an airier response.
        # A missing pilot leaves a single low bell across the downbeats.
        for j in (0, 1):
            u = clock(.95)
            pitch = hz(root + (19 if j else 24))
            breath = tone(u, pitch * (1 + .003 * np.sin(34 * u)), .45, 2.008)
            breath += .48 * tone(u, pitch * 1.006, .18, 2)
            add(tracks[3], at + beat * (.23 + 1.48 * j), breath * taper(u, .25, .53))
        if bar % 2 == 0:
            add(tracks[4], at + .24, bell(root + 12, 2.27, .83))
            add(tracks[4], at + .45, bell(root + 19, 2.65, .51), .64)
    names = [name + '_port' for name in PILOTS] + ['haven', 'memorial']
    for name, track in zip(names, tracks):
        render(name, send(track, .29), True)


def bellwire():
    # A clean, descending fifth for the captured weapon. The winding
    # snaps shut across three contacts in the .37 s of visible arc.
    t = clock(.46)
    arc = .28 * air(t, 1210, 630) * taper(t, .009, .29)
    for i, key in enumerate([76, 69, 64]):
        u = clock(.26)
        wire = tone(u, hz(key) * (1 + .56 * np.exp(-56*u)), .42 + 1.4*np.exp(-27*u), 1.512)
        wire *= np.exp(-11*u) * taper(u, .003, .09)
        add(arc, .012 + .086*i, wire)
    render('bellwire', arc)


def mill():
    """The Black Foundry. Chains travel above a bath of molten ore."""
    t = clock(10.4)
    phase = TAU * t / 10.4
    load = .5 + .44*np.sin(phase * 3 - .44) + .04*np.sin(phase * 23)
    bath = .5*drone(t, 33, 5, .42) + .28*drone(t, 40, 8)
    bath += air(t, 227, 131)*(.25 + .18*load) + .13*air(t, 1115, 730)
    chain = air(t, 515, 138) * (.1 + .11*load)
    for i in range(34):
        at = .16 + .282*i + .19*np.sin(i*.45)
        for gap, key in ((0, 177), (.042, 256)):
            add(chain, at+gap, strike(key, .38, .82), .29 + .22*np.sin(i*.32))
    room('foundry', bath, chain, .64*np.sin(phase + .75))

    # A ratcheting lift. The brake engages with the last frame of the
    # transition, followed by the reflection from the opposite shaft wall.
    for name, sign in (('lower', -1), ('hoist', 1)):
        t = clock(1.41)
        u = clock(.72)
        motor = tone(u, 216*2**(sign*(u-.38)*1.86), .69, 2.01)
        motor += .71*tone(u, 119*2**(sign*(u-.38)*.89), .47, 1.49)
        lift = np.zeros_like(t)
        add(lift, 0, (motor + .6*air(u, 583, 401))*taper(u, .071, .17), .48)
        for i, at in enumerate([.015, .16, .31, .411, .489, .554]):
            add(lift, at, strike(199 + 8*sign*i, .24, .9), .67)
        add(lift, .665, strike(92, .68, 1.1), 1.94)
        add(lift, .694, strike(277, .37, .86), 1.17)
        add(lift, .802, bell(57 + 7*sign, .55, .49), .57)
        render(name, send(lift, .21))

    # Off-screen foundry hammers make two different calls. Recovering
    # the evidence replaces them with a single quiet capstan.
    t = clock(1.67)
    impact = .19*air(t, 535, 195) * taper(t, .26, 1.11)
    for n, when in enumerate([.056, .297, .72]):
        add(impact, when, strike([117, 235, 174][n], .89, .7), 1.34)
    render('dropforge', impact)


def forge_score():
    """Counterweights. Four parts share Magnetite's A-minor progression.

    The low voice attacks between the score's even rows. The same motif
    opens out into a slow answer away from the heat. Hammer and Anvil trade
    phrases across the stereo image when both machines are in the room.
    """
    beat = 60 / 150
    chords = [(33,3), (33,3), (34,4), (31,3), (33,3), (36,4), (38,3), (40,4)]
    capstan, gallery, crucible, twins = [np.zeros_like(clock(32*beat)) for _ in range(4)]
    upper = np.zeros_like(twins)
    # The long descending answer leads by step into each next chord.
    # Entries are sixteenth, MIDI key, length in sixteenths.
    response = [
        [(1, 64, 7), (8, 60, 6), (14, 59, 2)],
        [(0, 57, 8), (9, 60, 3), (12, 64, 4)],
        [(0, 65, 6), (6, 62, 8), (14, 60, 2)],
        [(0, 58, 10), (10, 55, 5)],
        [(1, 64, 6), (7, 60, 5), (12, 64, 4)],
        [(0, 67, 9), (9, 64, 3), (12, 60, 4)],
        [(0, 62, 9), (9, 65, 4), (13, 69, 3)],
        [(0, 68, 7), (7, 64, 2), (9, 59, 6)]
    ]
    for bar, (root, third) in enumerate(chords):
        at = bar*4*beat
        # Off-beat double-stops answer the main steel voice.
        for j, row in enumerate([1, 5, 9, 11, 15] if bar%2==0 else [1, 3, 7, 10, 13]):
            u = clock(.25)
            key = root+[12, 19, 12+third, 19, 12][j]
            freq = hz(key)*(1 - .12*np.exp(-41*u))
            mute = tone(u, freq, .63 + 1.61*np.exp(-17*u), 1.0)
            mute += .36*tone(u, freq*2.011, .91, 1.51)
            mute *= taper(u, .005, .12)*np.exp(-7*u)
            start = at+row*beat/4
            add(capstan, start, mute, .64 if j%2 else 1)
            add(capstan, start+.031, strike(176, .23, .62), .46)
        # A second set of piston strokes closes in as the pilot presses
        # through the center. End each two-bar phrase on a different fill.
        fill = [[14], [11, 13, 15], [13], [10, 12, 15]][bar%4]
        for n, row in enumerate([0, 3, 6, 9]+fill):
            u = clock(.339)
            pitch = hz(root + (19 if n%3 else 12))
            tom = tone(u, pitch + 145*np.exp(-31*u), .8*np.exp(-18*u), 2.61)
            tom += .66*tone(u, pitch*.501 + 67*np.exp(-19*u), 1.09, 1.43)
            tom += .29*air(u, 2190, 700)*np.exp(-22*u)
            tom *= taper(u, .003, .121) * np.exp(-8*u)
            add(crucible, at+row*beat/4, tom, .63 if n%3 else .97)
        for row, key, steps in response[bar]:
            u = clock(steps*beat/4+.14)
            freq = hz(key)*(1 + .0032*np.sin(TAU*4.8*u) - .019*np.exp(-32*u))
            string = tone(u, freq, .48, 1)
            string += .63*tone(u, freq*.996, .42, 2)
            string += .46*tone(u, freq*1.997, .62*np.exp(-6*u), .5)
            string *= taper(u, .115, .176)
            add(gallery, at+row*beat/4, string)
        # Hammer opens on the low octave. Anvil answers a fifth above
        # and takes the downbeat in the second half of the phrase.
        for i, track in enumerate([twins, upper]):
            heavy = (bar+i)%2==0
            notes = [(0, 0, 5), (6, 7, 2), (9, third, 4)] if heavy else [(3, 7, 3), (11, 0, 2), (13, 7, 3)]
            for row, interval, span in notes:
                u = clock(.1*span+.023)
                key = root+12+interval+12*i
                freq = hz(key)*(1 - (.127 if heavy else .057)*np.exp(-34*u))
                aircol = tone(u, freq, .64 + 1.13*np.exp(-9*u), 1+i)
                aircol += .58*tone(u, freq*1.007, .63, 1.5+i)
                aircol *= taper(u, .027, .114)*np.exp(-1.45*u)
                add(track, at+row*beat/4, aircol, .75 if i else 1)
    render('capstan', capstan, True)
    render('gallery', send(gallery, .27), True)
    render('pistons', crucible, True)
    render('twins', np.column_stack((twins+.49*upper, upper+.49*twins)), True)


def forge_signals():
    """Pneumatic plumes, the shortable conductor and the twin presses."""
    # The whistle opens in two stages. Release the hiss before the fire
    # launches. Actual length and playback head follow the simulated jet.
    t = clock(.94)
    alarm = .43*air(t, 1720, 393)*taper(t, .46, .13)
    for n, pitch in enumerate([341, 512]):
        u = clock(.42)
        burst = tone(u, pitch*(1 - .48*np.exp(-16*u)), .57, 1.99)
        burst += .4*tone(u, pitch*1.016, .41)
        add(alarm, n*.423+.023, burst*taper(u, .061, .14))
    render('valve', alarm)
    t = clock(1.55)
    velocity = .56 + .38*np.exp(-t*6) + .12*np.sin(32*t) + .086*np.sin(77*t)
    blast = air(t, 208, 94) + .42*air(t, 1440, 852) + .27*air(t, 3158, 718)
    blast *= velocity*taper(t, .022, .23)
    add(blast, 0, strike(135, .44, .93), 1.22)
    render('plume', blast)

    # A pair of converging sweeps announce the wire. Keep its sustained
    # note lower than the weapon cues and pulse at the visible beat.
    t = clock(1.05)
    charge = tone(t, 198 + 398*t, .86, 1.51) + tone(t, 954 - 321*t, .46, 1.997)
    charge *= (.8+.2*np.cos(TAU*(4*t + 2.8*t*t))) * taper(t, .15, .088)
    add(charge, .006, bell(69, .32, 1.34), .83)
    render('converge', charge)
    t = clock(2.52)
    tension = .64 + .30*np.sin(TAU*11*t/2.52)
    cable = drone(t, 45, 3, .92) + .39*drone(t, 52, 8, .71)
    cable += .44*drone(t, 69, 11, .51) + .31*air(t, 2741, 917)
    render('hotwire', cable*tension, True)
    t = clock(.73)
    discharge = tone(t, 88+1240*np.exp(-21*t), 2.6*np.exp(-9*t), 1.68)
    discharge += air(t, 1964, 925)*np.exp(-12*t)
    discharge *= taper(t, .006, .49)
    for n, key in enumerate([76, 69, 64]):
        add(discharge, .081 + .105*n, bell(key, .4, 1, -2.38), 1.49)
    render('short', discharge)

    # Stamp winds a hydraulic ram. Its recoil has a hollow second blow.
    t = clock(.81)
    ram = tone(t, 126+114*t**2, 1.6*t+.25, 2.5)*taper(t, .32, .08)
    for at in [.014, .206, .369, .518, .63]:
        add(ram, at, strike(297, .31, .93), 1.62)
    render('stamp', ram)
    t = clock(.62)
    slam = tone(t, 81 + 381*np.exp(-26*t), 1.41, 2.04)*np.exp(-7*t)
    add(slam, .016, strike(212, .53, 1.08), 1.82)
    add(slam, .092, strike(137, .41, 1.3))
    render('recoil', slam)
    # Anvil cocks once for each bolt. In a Crosscut both banks
    # charge. Hammer's solo fan cracks outwards from center.
    for name, count in [('locking', 5), ('crosscut', 2), ('shatter', 3)]:
        t = clock({5:.67, 2:.79, 3:.65}[count])
        salvo = air(t, 781, 227)*.15*taper(t, .29, .14)
        for n in range(count):
            u = clock(.47 if count==2 else .285)
            key = {5:64+n, 2:71-7*n, 3:57+7*n}[count]
            pitch = hz(key)*(1 - .26*np.exp(-28*u))
            lever = tone(u, pitch, 2*np.exp(-14*u)+.43, 1.058 if count==3 else 2)
            lever *= np.exp(-6*u)*taper(u, .006, .078)
            start = .021+n*{5:.105, 2:.304, 3:.182}[count]
            add(salvo, start, lever)
            add(salvo, start+.034, strike(hz(key-12), .239, .66), .53)
        render(name, salvo)

    # Loss of the partner. A downward pitch bend and a final bright,
    # clipped signal from the surviving machine.
    t = clock(.93)
    engine = tone(t, 95+279*np.exp(-8*t), .91, 1.505)
    engine *= taper(t, .036, .42)
    add(engine, .36, bell(64, .29, 1.1, -3))
    add(engine, .51, bell(69, .38, .99, -4))
    render('unpaired', engine)


def witness():
    # A salvaged recording. A tiny motor flutter and two dark reflections
    # trail each struck tine. The phrase itself follows the local harmony.
    t = clock(.782)
    tape = np.zeros_like(t)
    u = clock(.538)
    rate = .0038*np.sin(28*u)+.0019*np.sin(56.4*u)
    tine = tone(u, hz(64)*(1+rate), .26+1.09*np.exp(-19*u), 2.01)
    tine += .33*tone(u, hz(64)*.503, .86, .5)
    tine *= np.exp(-4.3*u)*taper(u, .014, .16)
    for at, level in [(0, 1), (.116, .24), (.22, .11)]:
        add(tape, at, tine, level)
    render('recorder', send(tape, .19))

    # The surviving machine takes over its partner's rhythm, inverting
    # the two alternating lines from Counterweights into a single voice.
    line = np.zeros_like(clock(12.8))
    for i, (root, third) in enumerate([(33,3),(33,3),(34,4),(31,3),(33,3),(36,4),(38,3),(40,4)]):
        grid = [(0, 7, 3), (3, 0, 2), (6, 7, 3), (10, 12+third, 3), (13, 12, 3)]
        if i % 2:
            grid = [(1, 12, 5), (7, third, 3), (11, 0, 2), (13, 7, 2)]
        for row, interval, span in grid:
            u = clock(.1*span)
            pitch = hz(root+12+interval)*(1+.09*np.exp(-51*u))
            reed = tone(u, pitch, .85+1.62*np.exp(-17*u), 1)
            reed += .32*tone(u, pitch*1.994, .89, 2.008)
            reed *= np.exp(-2.4*u)*taper(u, .016, .08)
            add(line, i*1.6 + row*.1, reed)
    render('solo', send(line, .13), True)


def recuperator():
    # The damaged press winds a reel, then throws the cable around its
    # axle. Ratchet teeth get closer together until the throw.
    t = clock(1.016)
    whir = tone(t, 181+347*t**1.36, .54+1.23*t, 1.52)
    whir += .46*air(t, 1655, 610)
    whir *= taper(t, .43, .11)
    for i, at in enumerate([.003, .22, .417, .576, .695, .786, .859]):
        add(whir, at, strike(329+i*35, .21, .67), 1.61)
    render('reel', whir)

    t = clock(1.8)
    pitch = 121+145*np.sin(np.pi*t/1.8)
    axle = tone(t, pitch, 1.05, 1.51) + .66*tone(t, pitch*2.04, .9, 1)
    axle += .51*air(t, 1419, 731) + .32*air(t, 3594, 352)
    axle *= (.71 + .22*np.sin(TAU*(7*t + 2.4*t**2))) * taper(t, .013, .29)
    add(axle, .01, strike(109, .465, 1.11), 2.12)
    render('unwind', axle)

    # The severed shield lets go in two heavy pieces and a scattering of
    # bright, much lighter shards. Avoid the high hull-warning register.
    t = clock(.68)
    crack = .45*air(t, 602, 485)*np.exp(-7*t)
    add(crack, 0, strike(148, .52, 1.0), 1.66)
    add(crack, .056, strike(205, .47, .82), 1.2)
    for i in range(13):
        add(crack, .115 + i*.024, bell([76, 81, 73, 69][i%4], .23, .73, -1), .41)
    render('shedding', crack)


def chip_links():
    """The link always speaks at the target. Keep the six sources mono."""
    # Breach. A bolt catches, then tears open two layers of plate.
    t = clock(.353)
    split = tone(t, 83+241*np.exp(-34*t), 1.7*np.exp(-22*t), 1.46)
    split *= np.exp(-11*t)*taper(t, .002, .08)
    add(split, .008, strike(216, .32, 1.1), .99)
    add(split, .076, strike(127, .26, .75), 1.22)
    add(split, .107, strike(481, .19, .82), .83)
    render('link_breach', split)

    # Arc flash. Current crosses three small air gaps, faster on each jump.
    arc = np.zeros_like(clock(.293))
    u = clock(.13)
    for i, delay in enumerate([0, .092, .166]):
        pitch = 328+150*i+949*np.exp(-62*u)
        spark = tone(u, pitch, .71+1.16*np.exp(-33*u), 1.38)
        spark += .69*air(u, 1690, 749)*np.exp(-18*u)
        spark *= np.exp(-18*u)*taper(u, .002, .067)
        add(arc, delay, spark, 1-.15*i)
    render('link_arc', arc)

    # Flare. Ten sputtering splinters follow one wide pressure pulse.
    t = clock(.408)
    burst = .71*air(t, 340, 258)+.46*tone(t, 108+73*np.exp(-28*t), .86)
    burst *= np.exp(-6.8*t)*taper(t, .009, .16)
    for i in range(10):
        u = clock(.124)
        hiss = air(u, 1400+245*(i%4), 472)
        hiss += .71*tone(u, 349+(470+83*(i%3))*np.exp(-22*u))
        add(burst, .024+.03*i, hiss*taper(u, .002, .11)*np.exp(-20*u), .81-.042*i)
    render('link_flare', burst)

    # Induction. The two fields converge on the same shield overtone.
    t = clock(.421)
    lock = (1-np.minimum(t/.211, 1))**2
    coils = tone(t, hz(74)*(1-.53*lock), .56, 2)
    coils += .8*tone(t, hz(74)*(1+.67*lock), .39, 2.007)
    coils *= taper(t, .032, .244)
    add(coils, .187, bell(69, .21, .68), 1.39)
    render('link_induction', coils)

    # Stasis. A slowing clock on the falling edge of a pressure wave.
    t = clock(.536)
    sink = tone(t, 91+353*np.exp(-6*t), 1.17, 1.99)
    sink += .47*air(t, 452, 160)
    sink *= taper(t, .022, .264)
    for i, at in enumerate([.007, .052, .121, .229, .392]):
        add(sink, at, strike(591-i*89, .14, .96), 1.19-.11*i)
    render('link_stasis', sink)

    # Surge. The capacitor latches at half the full-charge interval.
    t = clock(.325)
    bank = tone(t, 118+1070*t**1.31, .28+3.98*t, 2.0)
    bank *= (.75+.25*np.cos(TAU*t*23))*taper(t, .018, .135)
    for i, key in enumerate([62, 69, 74]):
        add(bank, .007+.092*i, bell(key, .187, 1.37, -4), .94)
    add(bank, .224, strike(446, .096, .71), .67)
    render('link_surge', bank)


def chip_powers():
    """One shot per real release. Direct energy stays in the center."""
    # Firestorm. Five launch rails discharge a few milliseconds apart.
    # The sample ends before the next weapon volley, even when downpitched.
    t = clock(.467)
    flame = .85*tone(t, 97+206*np.exp(-20*t), .89, 1.56)
    flame += .54*air(t, 229, 119)
    jet = send(flame*taper(t, .007, .346), .16)
    for i, pan in enumerate([0, -.45, .45, -.64, .64]):
        u = clock(.31)
        ignition = tone(u, 210+882*u+37*i, .57, 2.02)
        ignition += air(u, 829+67*i, 393)+.33*air(u, 2302, 534)
        ignition *= np.exp(-6.4*u)*taper(u, .007, .123)
        add(ignition, 0, strike(172+27*i, .134, .73), 1.12)
        add(jet, .009+i*.034, ignition[:, None]*np.sqrt([1-pan, 1+pan]), .61)
    render('power_firestorm', jet)

    # Mirror. A widening glass edge blooms from the cockpit, with a
    # separate, much shorter glint for a real intercepted projectile.
    t = clock(.816)
    rim = tone(t, hz(62)*(1-.49*np.exp(-18*t)), .42, 2.01)
    rim += .37*tone(t, hz(69)*(1+.24*np.exp(-11*t)), .29, 2)
    rim *= taper(t, .05, .42)
    for n, pitch in enumerate([74, 81, 86]):
        add(rim, .031+n*.081, bell(pitch, .45, .44, -1), .72)
    render('power_mirror', send(rim, .26))

    t = clock(.164)
    deflect = tone(t, 515+644*np.exp(-51*t), .52, 2.004)
    deflect *= taper(t, .002, .141)
    add(deflect, .018, bell(81, .145, .63), .75)
    render('power_rebound', deflect)

    # Thunderhead. A short electrical leader gives way to the slower
    # pressure front, then two scattered reflections beyond the hull.
    t = clock(.559)
    cloud = .8*tone(t, 82+176*np.exp(-23*t), .71, 1.44)
    cloud += air(t, 157, 113)
    thunder = send(cloud*taper(t, .047, .397), .29)
    for i, pan in enumerate([0, .33, -.34, -.2, .28]):
        u = clock(.198)
        bolt = tone(u, 190+1088*np.exp(-41*u), 1.18, 1.51)
        bolt += air(u, 1064, 827)+.64*air(u, 2022, 377)*np.exp(-28*u)
        bolt *= taper(u, .002, .137)*np.exp(-12*u)
        add(thunder, [.003, .038, .101, .212, .331][i],
            bolt[:, None]*np.sqrt([1-pan, 1+pan]), 1.57-.243*i)
    render('power_thunder', thunder)

    # Recovery. Two heartbeats answer one another across the hull.
    t = clock(1.123)
    breath = .45*air(t, 720, 220)*taper(t, .38, .735)
    for i, note in enumerate([57, 62, 69, 74]):
        u = clock(.698)
        voice = tone(u, hz(note)*(1-.07*np.exp(-29*u)), .43, 1.994)
        add(breath, .029+i*.113, voice*taper(u, .142, .507), .89-.117*i)
    for i, at in enumerate([.004, .157, .541, .689]):
        u = clock(.247)
        beat = tone(u, 81+84*np.exp(-19*u), .67, 2)
        add(breath, at, beat*taper(u, .013, .19), 1.67 if i%2==0 else 1.14)
    render('power_recovery', send(breath, .23))

    # Ready. A quiet fifth, once on recharge. Never a loop.
    ready = np.zeros_like(clock(.308))
    add(ready, .002, bell(62, .2, .42, -1))
    add(ready, .097, bell(69, .21, .36), .82)
    render('power_ready', ready)


if __name__ == '__main__':
    ROOT.mkdir(exist_ok=True)
    locations()
    details()
    combat()
    radio_and_items()
    transit()
    ministry()
    prizes()
    commanders()
    shipping()
    coast()
    salt_score()
    tide_signals()
    crew_signals()
    crew_weapons()
    harbor()
    rng = np.random.default_rng(3076)
    bellwire()
    mill()
    forge_score()
    forge_signals()
    witness()
    recuperator()
    rng = np.random.default_rng(3078)
    chip_links()
    chip_powers()
    print(sum(path.stat().st_size for path in ROOT.glob('*.ogg')), 'bytes')
