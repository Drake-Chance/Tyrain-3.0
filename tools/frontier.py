"""The Frontier scores. Render the same performances to audio and to MIDI."""

from flight_band import Band, backbeat, cadence, piece


@piece("redshift")
def redshift(band_type=Band):
    # The Boneyard. A four-note ascent mirrors the sounds of the shelter.
    # The lead climbs into an octave exchange, then the engines cut out.
    b = band_type(48, 156)
    harmony = [
        (29, [53, 60, 68, 72]), (29, [55, 60, 68, 72]),
        (25, [53, 56, 63, 68]), (27, [55, 58, 63, 67]),
        (34, [53, 58, 61, 68]), (32, [51, 60, 63, 68]),
        (25, [53, 56, 63, 68]), (36, [52, 58, 60, 67]),
    ]
    hook = [
        [(0,65,.42),(.5,67,.4),(1,70,.47),(1.5,72,1.21,-2),(3,68,.8),
         (4,67,.33),(4.5,68,.34),(5,65,1.74),(7,60,.72)],
        [(0,65,.43),(.5,67,.4),(1,70,.47),(1.5,72,.78),(2.5,73,.43),(3,72,.72),
         (4,70,1.4,-1),(5.5,67,.44),(6,63,.79),(7.25,65,.59)],
        [(0,70,.35),(.5,72,.43),(1,73,1.23),(2.5,72,.46),(3.0,70,.87),
         (4,68,.86),(5,72,.42),(5.5,75,1.68,-2)],
        [(0,77,1.86,-3),(2,75,.38),(2.5,73,.45),(3,72,.46),(3.5,70,.41),
         (4,67,.62),(4.75,64,.37),(5.5,60,1.17),(7,64,.69)],
    ]
    free = [
        [(0,77,2.61,-4),(3,72,.6),(4,80,.72),(5,79,.42),(5.5,77,2.0)],
        [(0,73,1.31),(1.5,68,.67),(2.5,72,1.34),(4,70,.66),(5,75,2.35,-2)],
        [(0,73,.54),(.75,70,.4),(1.5,65,1.81),(4,68,.42),(4.5,72,.48),
         (5,75,.45),(5.5,80,1.78,-2)],
        [(0,80,.65),(.74,77,.59),(1.5,75,.45),(2,73,1.56),
         (4,72,.88),(5,76,.46),(5.5,79,.72),(6.5,76,1.32)],
    ]
    for bar in range(48):
        t = bar*4
        root, chord = harmony[bar % 8]
        air = 24 <= bar < 32
        chase = 16 <= bar < 24 or 32 <= bar < 40
        if bar % 8 == 0:
            b.drum("wash",t,.63 if air else .97)
            b.drum("up",t,.74)
        b.pad(t,chord,.055 if air else .035)
        if air:
            b.drum("kick",t,.85)
            b.drum("rim",t+2,.8)
            for j in range(8):
                b.play("bell",t+j*.5,chord[[0,1,3,2,3,1,2,1][j]]+12,.89,
                       .093 if j%2==0 else .062,(-1)**j*.54,room=.54,echo=.42)
                if bar >= 28:
                    b.drum("hat",t+j*.5,.51+j*.055)
            for j in [0,2.72]:
                b.play("bass",t+j,root,1.12,.24,room=.01)
        else:
            backbeat(b,t,bar,[0,3,6,8,10,14] if chase else [0,6,9,14],1.03)
            for j in [0,2,3,6,8,10,11,14]:
                strong = j in (0,6,8,14)
                key = root + (12 if j in (2,10) else 7 if j==11 else 0)
                b.play("bass",t+j*.25,key,.38 if j in [2,10] else .49,.23 if strong else .16,room=.02)
                if chase or strong:
                    b.guitar(t+j*.25,root+12 if root<28 else root,.7 if strong else .23,.093,not strong)
            if not chase:
                for j in [1,4,7,9,12,15]:
                    b.play("keys",t+.25*j,chord[(j+bar)%4]+12,.54,.082,(-1)**j*.57,echo=.39)
        if bar%8==7:
            cadence(b,t,.95)
        if bar % 2 == 0:
            n = bar//2%4
            phrase = free[n] if chase or air else hook[n]
            if air:
                b.phrase(t,phrase,"reed",.194,-12,.11,.63)
            elif chase or bar>=40:
                b.phrase(t,phrase,"solo",.24,12 if bar>=40 else 0)
                b.phrase(t+.029,phrase,"horn",.102,0 if bar>=40 else -12,.32,.18)
            else:
                b.phrase(t,phrase,"ribbon",.195,0,-.18)
                b.phrase(t+.015,phrase,"solo",.143,-12,.17,.25)
    return b.export("redshift")


@piece("whitewater")
def whitewater(band_type=Band):
    # Iona. A bell figure in the upper register comes back as a bass
    # ostinato. The opening leaves room for a different answer each time.
    b = band_type(40, 128)
    chords = [
        (31,[55,62,66,69]), (38,[54,57,62,69]),
        (40,[55,59,62,66]), (36,[52,55,59,62]),
        (33,[52,55,60,64]), (35,[55,59,62,67]),
        (36,[55,60,64,67]), (38,[54,57,62,64]),
    ]
    verses = [
        [(0,74,.46),(.5,79,.48),(1,81,.24),(1.34,83,1.36,-2),(3,81,.19),
         (3.32,79,.41),(4,78,1.79),(6,74,.28),(6.5,76,.45),(7,78,.55)],
        [(0,79,1.41,-2),(1.5,78,.32),(2,76,.48),(2.5,74,1.19),
         (4,72,.93),(5.04,71,.38),(5.5,67,.72),(6.5,64,.91)],
        [(.49,69,.39),(1,72,.27),(1.33,76,.52),(2,79,.76),(3,76,.38),(3.5,74,.94),
         (4.75,71,.22),(5,74,.86),(6,79,1.73,-4)],
        [(0,76,1.29),(1.5,74,.42),(2,72,.26),(2.34,71,.27),(2.67,69,1),
         (4,69,.54),(4.66,74,.28),(5,81,1.49,-2),(6.66,78,1.07)],
    ]
    chorus = [
        [(0,83,2.38,-3),(2.5,81,.45),(3,79,.54),(4,78,.48),
         (4.5,74,.63),(5.5,69,.35),(6,74,1.51,-2)],
        [(0,76,.43),(.5,79,.46),(1,83,1.21),(2.5,86,1.33,-2),
         (4,84,.88),(5,83,.47),(5.5,79,1.92)],
        [(0,81,1.23,-2),(1.5,84,.83),(2.5,88,1.2,-4),
         (4,86,1.72),(6,83,.56),(6.75,79,.9)],
        [(0,84,1.21),(1.5,83,.33),(2,81,.76),(3,79,.43),
         (3.5,78,1.46),(5.08,76,.45),(5.7,74,1.84,-3)],
    ]
    for bar in range(40):
        t = bar*4
        root, chord = chords[bar%8]
        bridge = 16 <= bar < 24
        high = bar//8 in [1,4]
        if bar%8==0:
            b.drum("wash",t,.79)
            b.drum("up",t,.62)
        b.pad(t,chord,.046 if bridge else .034)
        if bridge:
            for z in (0,1.75,2.5):
                b.drum("kick",t+z,.8)
            b.drum("rim",t+1,.91)
            b.drum("snare",t+3,.67)
            for z in (0,.75,1.25,2.5,3.25,3.75):
                b.drum("hat",t+z,.74)
        else:
            backbeat(b,t,bar,[0,4,8,12,14] if high else [0,3,7,8,10],.96,.82)
            if bar%4==1:
                b.drum("snare",t+3.78,.42)
        if bar%8==7:
            cadence(b,t,.75)
        for i in range(8):
            k = [0,2,1,3,2,0,1,2][i]
            key = chord[k]
            side = .55 if i%4<2 else -.55
            b.play("bell" if bridge or bar<8 else "keys",t+i*.5,
                   key+(12 if i!=0 and bridge else 0),.88,.125 if bridge else .074,side,room=.32,echo=.42)
            n = key-24 if bridge else root+(12 if i in (3,6) else 7 if i==5 else 0)
            b.play("bass",t+i*.5,n,.48 if high else .42,.224 if i%2==0 else .159,room=.04)
        if high:
            for beat in [0,1.5,2.5]:
                b.guitar(t+beat,root,.83,.073)
            for beat in [1,3]:
                b.guitar(t+beat,root,.4,.068,True)
        else:
            for j,k in enumerate(chord[:3]):
                for beat in [1.53,3.05]:
                    b.play("keys",t+beat+.019*j,k,.83,.085,.46*(-1)**j,room=.52)
        if bar%2==0:
            n = bar//2%4
            if bridge:
                b.phrase(t,chorus[n],"horn",.13,-24,.23,.47)
            elif high:
                b.phrase(t,chorus[n],"solo",.188,-12)
                b.phrase(t+.021,chorus[n],"ribbon",.094,0,.35,.43)
            else:
                b.phrase(t,verses[n],"reed",.187,0 if bar<8 else -12,-.17,.49)
                if bar>=24:
                    b.phrase(t+.038,verses[n],"horn",.119,-24,.31,.31)
        if bar%2 and not high:
            # Two-beat answers from the far side of the field.
            for z,i in enumerate((3,2,1,2,0)):
                b.play("ribbon",t+2+z/3,chord[i]+(0 if bridge else 12),.37,.089,.48,echo=.39)
    return b.export("whitewater")


@piece("switchyard")
def switchyard(band_type=Band):
    # Red Mesa. A pair of alternating wheel noises mark the track joints.
    # Three, three, two on the low strings against the straight snare.
    b = band_type(48, 152)
    route = [(35, [54,59,62]),(35, [54,59,62]),(36, [52,55,60]),(35, [54,59,62]),
             (31, [55,59,62]),(33, [52,57,61]),(40, [55,59,64]),(30, [54,58,61])]
    riff = [
        [(.01,59,.28),(.74,66,.66),(1.5,71,.29),(2,74,.47),(2.5,73,.44),
         (3,71,.61),(4,66,.35),(4.72,62,.4),(5.49,59,1.12),(7,62,.43)],
        [(0,60,.26),(.75,67,.52),(1.5,72,.49),(2,76,1.4,-3),
         (4,74,.78),(5,73,.44),(5.5,71,.55),(6.22,66,.28),(7,62,.72)],
        [(0,67,1.28,-1),(1.5,62,.46),(2,59,.65),(3,55,.46),(3.5,57,1.14),
         (5,61,.44),(5.5,64,.31),(6,69,1.18,-2)],
        [(0,71,.77),(1,67,.45),(1.5,64,.31),(2,67,.5),(3,71,.41),
         (3.5,70,.74),(4.5,66,.47),(5,61,.41),(5.5,58,.62),(6.5,61,.42),(7,66,.82)],
    ]
    bridge = [
        [(0,78,1.54,-2),(2,76,.44),(2.5,74,1.28),(4,73,.67),(5,74,.63),(6,71,1.43)],
        [(0,72,1.22),(1.5,76,.33),(2,79,1.8,-3),(4,78,2.48),(7,74,.83)],
        [(0,79,.71),(1,78,.38),(1.5,74,.52),(2.5,71,.65),(3.5,73,1.2,-2),
         (5,76,.68),(6,81,1.64)],
        [(0,83,1.14,-3),(1.5,79,.39),(2,76,1.74),(4,78,.73),(5,73,.47),(5.5,70,.78),(7,66,.75)],
    ]
    for bar in range(48):
        t = bar*4
        root, chord = route[bar%8]
        tunnel = 16<=bar<24
        solo = 8<=bar<16 or 32<=bar<40
        if bar%8==0:
            b.drum("wash",t,.91)
        if bar in [8,24,32,40]:
            b.drum("up",t,.76)
        if tunnel:
            b.drum("snare",t+2,.93)
            b.drum("kick",t)
            b.drum("kick",t+2.75,.81)
        else:
            backbeat(b,t,bar,[0,3,6,8,11,14,15] if bar%2 else [0,3,6,8,11,14],.91,.78)
        b.pad(t,chord,.039)
        for n in (0,2):
            pan = (.65 if n==0 else -.65)*(-1)**bar
            b.drum("clank",t+n+.53,.73 if tunnel else .58,pan)
            b.drum("rim",t+n+.79,.66,-pan*.4)
            if tunnel:
                b.drum("low",t+n+.04,.72)
                b.drum("tom",t+n+1.5,.59)
                for j, k in enumerate(chord):
                    b.play("keys",t+n+1+.025*j,k,.85,.12,pan,echo=.37)
        for j in (0,2,3,5,6,8,10,11,13,14):
            strong = j in (0,3,6,8,11,14)
            if not strong and tunnel:
                continue
            step = root+(12 if j==11 else 7 if j==14 else 0)
            b.play("bass",t+.25*j,step,.43 if strong else .21,.223 if strong else .146,room=.01)
            if not tunnel:
                b.guitar(t+.25*j,root,.54 if strong else .21,.096 if strong else .078,
                         not strong or (bar%4<2 and j not in (0,6,11)))
        if bar%4==3:
            if bar%8==7:
                cadence(b,t,.9)
            else:
                b.drum("snare",t+2.5,.59)
                b.drum("low",t+3.52,.86)
        if bar%2==0:
            i = bar//2%4
            if tunnel:
                b.phrase(t,bridge[i],"reed",.173,-12,.1,.51)
                b.phrase(t+.06,bridge[i],"ribbon",.102,-24,-.37,.22)
            elif solo:
                b.phrase(t,bridge[i],"solo",.234,0,-.11,.38)
                b.phrase(t+.023,bridge[i],"horn",.09,-12,.35,.28)
            else:
                b.phrase(t,riff[i],"horn",.181,0,-.24,.36)
                b.phrase(t+.02,riff[i],"solo",.147,12,.23,.27)
        if bar>=40:
            for j in range(8):
                b.play("keys",t+j*.5+.04,chord[j%3]+12,.43,.108,(-1)**j*.62,echo=.32)
    return b.export("switchyard")


@piece("pollination")
def pollination(band_type=Band):
    # Nacre. Twelve pulses over each four-beat bar. The treble line
    # and the bass trade the same pickup at the end of each eight bars.
    b = band_type(40, 116)
    changes = [
        (33,[52,57,60,64]), (36,[55,59,62,67]), (38,[54,57,60,64]), (38,[50,57,62,66]),
        (29,[53,57,60,64]), (31,[55,59,62,69]), (40,[52,55,59,64]), (28,[52,56,59,62]),
    ]
    song = [
        [(0,69,1.18,-2),(4/3,72,.48),(2,76,.57),(8/3,79,.84),(11/3,76,.32),
         (4,74,1.66),(6,71,.27),(19/3,72,.53),(7,67,.83)],
        [(0,66,.57),(2/3,69,.47),(4/3,72,.42),(2,76,1.23),
         (4,74,1.61,-2),(17/3,69,.46),(19/3,66,.37),(7,64,.65)],
        [(.33,65,.57),(1,69,.55),(5/3,72,.28),(2,76,1.42,-2),
         (4,74,1.2),(16/3,71,.37),(6,67,.85),(7,69,.67)],
        [(0,71,.85),(1,76,1.55,-2),(8/3,74,.59),(10/3,71,.45),
         (4,68,1.36),(17/3,64,.39),(19/3,68,.36),(7,71,.25),(22/3,68,.48)],
    ]
    colors = [
        [(0,81,1.86,-3),(2,79,.55),(8/3,76,.6),(10/3,72,1.37),
         (5,76,.46),(17/3,79,1.89)],
        [(0,78,.53),(2/3,76,.59),(4/3,74,.44),(2,72,.46),(3,69,.63),
         (4,74,.54),(14/3,78,.42),(16/3,81,1.86,-2)],
        [(0,81,.52),(2/3,84,.45),(4/3,88,1.39,-2),(3,84,.72),
         (4,83,.57),(14/3,79,1.13),(6,74,1.39)],
        [(0,76,1.18),(4/3,79,.41),(2,83,1.55),(4,80,.55),(14/3,76,.47),
         (16/3,71,.38),(6,68,.73),(7,71,.58)],
    ]
    for bar in range(40):
        root, notes = changes[bar%8]
        t = 4*bar
        thick = 8<=bar<16 or bar>=32
        quiet = 20<=bar<24
        b.pad(t,notes,.047 if not thick else .033)
        if bar%8==0:
            b.drum("up",t,.69)
            b.drum("wash",t,.71)
        for j in range(12):
            q = t+j/3
            side = .46*(-1)**j
            key = notes[[0,1,3,2,0,1,2,3,1,0,2,1][j]]
            if not quiet:
                b.drum("open" if j==11 and bar%2 else "hat",q,.8 if j%3==0 else .46,side)
            if j%3!=1 or quiet:
                b.play("bell" if j%3==2 else "keys",q+.012,key+12 if j%3==2 else key,.69,
                       .07 if thick else .096,side,room=.33,echo=.35)
        for j in (0,5,6,10) if not quiet else (0,6):
            b.drum("kick",t+j/3,.98 if j%2==0 else .67)
        for j in (3,9):
            b.drum("snare" if thick else "rim",t+j/3+.008,.93)
            if thick:
                b.drum("rim",t+j/3+.054,.52)
        for j,step in zip([0,2,4,5,6,8,10],[0,0,7,12,0,7,12]):
            if quiet and j not in (0,5,8):
                continue
            n = root+step
            if bar%8==7 and j>=8:
                n = 35 if j==8 else 32
            b.play("bass",t+j/3,n,.58 if j!=4 else .29,.249 if j in (0,6) else .189,room=.02)
        if thick:
            for j in [0,2,5,6,8,11]:
                b.guitar(t+j/3,root,.53,.084 if j%3==0 else .065,j%3!=0)
        if bar%4==3:
            for j in [6,7,9,10,11]:
                b.drum("tom" if j%2 else "low",t+j/3,.69 if not quiet else .47)
        if bar%2==0:
            n = bar//2%4
            if thick:
                b.phrase(t,colors[n],"solo",.191,-12,-.09,.27)
                b.phrase(t+.044,colors[n],"reed",.092,0,.31,.44)
            elif quiet:
                b.phrase(t,song[n],"horn",.14,-12,.22,.65)
            elif bar<8:
                b.phrase(t,song[n],"ribbon",.204,0,-.15,.51)
            else:
                b.phrase(t,song[n],"reed",.202,0,.08,.37)
                b.phrase(t+.02,song[n],"ribbon",.094,-12,-.33,.29)
    return b.export("pollination")


if __name__ == "__main__":
    whitewater()
    switchyard()
    pollination()
    redshift()
