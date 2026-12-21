"""Render the seven locations and their short, original Explore sounds.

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
    print(sum(path.stat().st_size for path in ROOT.glob('*.ogg')), 'bytes')
