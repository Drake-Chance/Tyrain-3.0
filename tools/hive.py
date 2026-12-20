"""Two linked FM instrumentals for the descent and the Empress."""
from raids import PATCH, RATE, Score, voice

# The same minor second ties the harp figure in the caves to the brass
# statement over the boss. Each event follows the sixteen-row tracker grid.
PROGRESSION = [(40, 3), (41, 4), (40, 3), (38, 3), (36, 4), (33, 3), (41, 4), (35, 4)]
CALL = [
    (76, 77, 76, 71), (72, 69, 65, 69), (71, 67, 64, 67), (69, 74, 72, 69),
    (67, 72, 76, 79), (81, 76, 72, 69), (65, 69, 72, 77), (75, 71, 66, 63)
]
REPLY = [
    (64, 71, 76), (77, 72, 69), (64, 67, 76), (74, 69, 65),
    (64, 67, 72), (72, 76, 81), (81, 77, 72), (75, 78, 83)
]


def render(queen):
    bars, bpm, name = (48, 162, "coronation") if queen else (64, 136, "chitin")
    song = Score(bars, bpm, 2130 + queen)

    def note(when, key, length, level, patch, bend=0, echo=.21):
        frames = round(length * song.unit * RATE / 4)
        song.add(when/4, voice(key, patch, frames, bend), level, PATCH[patch][-1], echo)

    for bar in range(bars):
        i = bar % 8
        root, third = PROGRESSION[i]
        row = bar * 16
        bridge = 24 <= bar < 32
        chorus = 8 <= bar < 24 or 40 <= bar < bars - 4
        if i == 0:
            song.drum(row/4, "splash", .68)
        kicks = [0, 3, 6, 8, 10, 14] if queen else [0, 3, 8, 11]
        for r in [0, 10] if bridge else kicks:
            song.drum((row+r)/4, "kick", .87)
        for r in [8] if bridge else [4, 12]:
            song.drum((row+r)/4, "snare", .74)
        for r in range(0, 16, 4 if bridge else 2):
            song.drum((row+r)/4, "hat", .45 if r%4 == 0 else .64)
        if i in [3, 7]:
            for r in ([10, 11, 13, 14, 15] if i == 7 else [11, 14]):
                song.drum((row+r)/4, "tom", .51)
        # The bass and the little chiming melody exchange places on the bridge.
        for r in ([0, 6, 10] if bridge else [0, 2, 3, 6, 8, 10, 11, 14]):
            key = root + (7 if r in [2, 10] else 12 if r in [3, 11] else 0)
            note(row+r, key, 3 if bridge else 1.44, .224, "pick", echo=.04)
        if queen:
            for r in ([0, 8] if bridge else [0, 3, 6, 8, 11, 14]):
                note(row+r, root+12, 2, .104, "growl", -2)
        else:
            note(row, root+19, 15.92, .088, "pipe", 0, .47)
        arpeggio = [0, 7, 12, third, 7, 12+third, 12, 7]
        spacing = 1 if queen and not bridge else 2
        for r in range(0, 16, spacing):
            key = root + 24 + arpeggio[(r//spacing + 2*(bar%2))%8]
            note(row+r, key, spacing+.24, .076, "tack" if queen else "bells", echo=.42)
        if chorus or bar < 4 or bridge:
            for j, (r, length) in enumerate([(0, 3), (3, 2), (6, 5), (12, 4)]):
                key = CALL[i][j] + (-12 if bridge else 0)
                note(row+r, key, length, .148, "steel" if queen else "reed", -2 if not j else 0, .39)
                if chorus and bar >= 16:
                    note(row+r+2, key-12, length, .066, "flute", echo=.49)
        else:
            for j, (r, length) in enumerate([(0, 6), (7, 3), (11, 5)]):
                note(row+r, REPLY[i][j], length, .147, "reed" if queen else "flute", 2 if j == 1 else 0, .36)
        if i == 7:
            for j in range(4):
                note(row+12+j, [59, 63, 66, 71][j], 1.1, .10, "steel")
    song.export(name)
    voice.cache_clear()


if __name__ == "__main__":
    render(False)
    render(True)
