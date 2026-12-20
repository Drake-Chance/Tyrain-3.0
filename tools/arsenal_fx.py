"""Render the combat bank. The first transient identifies what just fired."""
import numpy as np
from signals import Cue, TAU


def drop(c, start, end, speed):
    return end+(start-end)*np.exp(-speed*c.t)


def breech(c, start, strength=1.):
    # A short mechanical click above a two-octave body resonance.
    c.add(start,c.band(1800,8900),.033,.0007,103,.26*strength)
    c.add(start,c.fm(drop(c,420,76,79),1.5,1.3,.3),.15,.0013,25,.66*strength)
    c.add(start+.009,c.band(102,520),.128,.004,27,.18*strength)


def primaries():
    # The starter is a clean short pulse. Leave the last part of its firing
    # window empty so the rhythm still reads when Overdrive doubles up.
    c = Cue(.168,19)
    breech(c,0,.78)
    c.add(.003,c.fm(drop(c,1050,178,29),2,.65*np.exp(-c.t*21)),.128,.002,23,.61)
    c.add(.012,c.fm(drop(c,1712,411,34),1,.37),.117,.004,32,.22)
    c.write("fire")

    c = Cue(.221,440)
    for when,key in [(0,718),(.032,960)]:
        breech(c,when,.64)
        c.add(when,c.fm(drop(c,key,key*.31,29),2,1.17,.49),.172,.004,18,.67)
        c.add(when+.013,c.band(958,5095),.085,.006,47,.083)
    c.write("twin")

    # An explosive shell, five staggered pellets and a delayed action.
    c = Cue(.398,741)
    breech(c,0,1.05)
    c.add(0,c.band(160,5700),.161,.001,19,.56)
    c.add(.004,c.fm(drop(c,226,63,40),.5,.89),.24,.005,13,.79)
    for i in range(5):
        c.add(.005+i*.009,c.fm(drop(c,1280+i*172,84+i*26,48),1.74,2.1),.122,.0015,23,.2)
    for when in [.157,.213]:
        c.add(when,c.band(760,8010),.069,.002,55,.163)
        c.add(when,c.fm(drop(c,570,173,34),1.41,2.14),.129,.001,33,.25)
    c.write("scatter",1.31)

    # The arc jumps between contacts instead of sounding like a long shot.
    c = Cue(.352,972)
    for i, when in enumerate([0,.039,.094,.147]):
        f = drop(c,1390-135*i,256+37*i,22)
        c.add(when,c.fm(f,1.52,2.5+np.sin(206*c.t)),.131,.002,24,.5-.067*i)
        c.add(when,c.band(1410,10900),.064,.001,42,.32-.035*i)
    c.add(.019,c.fm(133+17*np.sin(89*c.t),.5,1.62),.288,.024,8.9,.49)
    c.write("arc",1.21)

    # A brief capacitor whine, then the air cracks and the barrel rings.
    c = Cue(.59,974)
    c.add(0,c.fm(drop(c,264,1790,41),2,.4),.046,.014,17,.38)
    breech(c,.029,1.28)
    c.add(.031,c.band(850,11650),.125,.0008,28,.45)
    c.add(.029,c.fm(drop(c,2259,98,35),1.5,1.39,.52),.38,.001,12,.71)
    c.add(.033,c.fm(drop(c,172,57,24),2,.74),.41,.004,9,.59)
    for i, note in enumerate([1289,1531,1930]):
        c.add(.053,c.fm(note,1.44,.51),.47,.009,9+i,.113)
    c.add(.118,c.band(95,560),.434,.021,6.3,.21)
    c.write("rail",1.16)

    c = Cue(.291,489)
    breech(c,0,.84)
    for i, when in enumerate([0,.044,.089]):
        c.add(when,c.fm(drop(c,1090+i*208,371+i*39,57),2,.99,.24),.159,.004,17,.55-.08*i)
        c.add(when,c.band(1600,7550),.047,.003,63,.125)
    c.write("drone")


def secondaries():
    c = Cue(.65,11)
    breech(c,0,.91)
    c.add(.015,c.band(140,1500),.608,.05,6.21,.43)
    c.add(.006,c.band(1740,7430),.36,.006,13,.31)
    c.add(.051,c.fm(drop(c,151,627,5.86),2,.92,.35),.53,.058,6.7,.39)
    c.write("rocket")
    c = Cue(.176,723)
    c.add(0,c.fm(drop(c,1135,370,62),1.5,.64),.137,.002,31,.52)
    c.add(.004,c.band(970,6900),.072,.002,57,.17)
    c.add(.008,c.fm(drop(c,462,178,42),2,.54),.133,.003,26,.46)
    c.write("wing")
    c = Cue(.243,792)
    for when in (0,.057):
        breech(c,when,.73)
        c.add(when,c.band(360,3520),.163,.003,25,.33)
        c.add(when,c.fm(drop(c,262,86,32),1,.8),.16,.009,18,.54)
    c.write("aft")
    c = Cue(.302,87)
    # A dry pass-by whistle. Pitch drops rapidly at closest approach.
    age = c.t
    env = np.exp(-((age-.064)/.049)**2)
    hz = 534+834/(1+np.exp(69*(age-.065)))
    c.add(0,c.fm(hz,1.54,.26)*env,.247,.025,1.25,.49)
    c.add(0,c.band(1540,7440)*env,.19,.018,2.15,.23)
    c.add(.04,c.band(173,1550),.24,.018,15,.27)
    c.write("flyby")
    c = Cue(.464,705)
    # A low, doubled resonance under the gun identifies a living mount.
    for start, root in [(0,122),(.039,178)]:
        v = drop(c,root*3.5,root,19)+13*np.sin(58*c.t)
        c.add(start,c.fm(v,.51,1.31+np.sin(79*c.t)*.71,.27),.39,.017,7,.46)
        c.add(start,c.band(360,2180),.276,.031,13,.133)
    c.write("symbiote")


def hulls():
    # Three materials at the point of contact. The collapsing shield
    # gets a separate descending fall in effects.py.
    c = Cue(.238,24)
    c.add(0,c.band(1000,9930),.092,.001,39,.35)
    c.add(.004,c.fm(drop(c,535,149,35),2.82,1.8),.146,.002,27,.56)
    c.add(.013,c.fm(1685,2.19,.41),.184,.002,19,.079)
    c.write("impact")
    c = Cue(.19,467)
    c.add(0,c.band(1520,8500),.073,.001,47,.29)
    for f in (1120,1681,2320):
        c.add(0,c.fm(drop(c,f*1.16,f,48),2,.52),.173,.001,24,.28)
    c.write("ping")
    c = Cue(.43,91)
    breech(c,0,1.07)
    c.add(0,c.band(168,1840),.302,.002,12,.42)
    for i,note in enumerate([267,342,605,754]):
        c.add(.004*i,c.fm(drop(c,note*1.6,note,62),1.76,.81),.389,.004,11+i,.27)
    c.add(.113,c.band(670,5100),.194,.008,27,.146)
    c.write("hit",1.45)
    c = Cue(.37,117)
    c.add(0,c.band(620,7430),.098,.001,37,.28)
    for i,f in enumerate([311,466,622]):
        v = f*(1+.67*np.sin(np.minimum(1,c.t/.17)*3.14159))
        c.add(.011*i,c.fm(v,2,1.11+.43*np.sin(c.t*67)),.318,.004,11,.39-.06*i)
    c.write("shield")

    # Split the first flash, pressure front and metal tail in time.
    for size, name in enumerate(("blast","detonate","rupture")):
        length = [.68,1.12,1.64][size]
        stretch = [1,1.59,2.36][size]
        c = Cue(length,2100+size)
        c.add(0,c.band(1200,9160),.16,.0009,32,.48)
        c.add(.002,c.fm(drop(c,444,76,42),1.5,1.86),.188,.002,18,.62)
        c.add(.016,c.band(163,2740),length*.86,.01,9/stretch,.48)
        c.add(.019,c.fm(drop(c,129,42,13/stretch),1,.91),length*.83,.026,8/stretch,.63)
        c.add(.03,c.band(53,430),length*.91,.014,6.3/stretch,.56)
        for i in range(4+size*4):
            start = c.rng.uniform(.055,length*.66)
            key = c.rng.uniform(610,3140)
            c.add(start,c.fm(drop(c,key,key*.37,43),1.6,.84),.11,.002,39,.134)
            c.add(start,c.band(873,5750),.083,.001,29,.16)
        if size:
            c.add(.193*stretch,c.band(108,891),.39*stretch,.034,9/stretch,.31)
        c.write(name,1.21)


if __name__=="__main__":
    primaries()
    secondaries()
    hulls()
