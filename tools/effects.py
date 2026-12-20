"""One-shot effects made from short two-operator FM notes, filtered noise and pitch sweeps."""
from pathlib import Path
import wave
import numpy as np
from scipy.signal import butter, sosfilt

RATE = 32000
ROOT = Path(__file__).resolve().parents[1] / "assets" / "effects"
ROOT.mkdir(exist_ok=True)
noise = np.random.default_rng(776).standard_normal(RATE*2)
t = np.arange(RATE*2) / RATE
tau = np.pi*2

def tone(hz, end=None, speed=18, ratio=2, attack=1.2, color=26):
    if end is None:
        end = hz
    phase = tau*(t*end+(hz-end)*(1-np.exp(-speed*t))/speed)
    return np.sin(phase+attack*np.exp(-color*t)*np.sin(phase*ratio))

def hiss(low,high):
    return sosfilt(butter(2,[low,high],fs=RATE,btype="bandpass",output="sos"),noise)

def decay(samples,k,fade=.002):
    return samples*np.clip(t/fade,0,1)*np.exp(-k*t)

def write(name,duration,signal,delay=0):
    if delay:
        n = int(RATE*delay)
        signal[n:] += signal[:-n]*.19
    s = signal[:int(RATE*duration)]
    s = np.tanh(s*1.35)
    s *= np.clip((duration-t[:len(s)])/.023,0,1)
    s = .77*s/np.max(abs(s))
    with wave.open(str(ROOT/(name+".wav")), "wb") as out:
        out.setparams((1,2,RATE,len(s),"NONE","not compressed"))
        out.writeframes((s*32767).astype("<i2").tobytes())

def chime(notes,spacing):
    mix = np.zeros_like(t)
    for i,n in enumerate(notes):
        j = int(i*spacing*RATE)
        f = 440*2**((n-69)/12)
        wave = decay(tone(f,ratio=3,attack=1.1),10,.005)
        mix[j:] += wave[:len(wave)-j]
    return mix

snap = decay(hiss(880,8700),90)*.47
punch = decay(tone(210,62,57,1,.5),23)
write("fire",.18,decay(tone(890,220,24),22)*.59+snap+punch)
write("twin",.18,decay(tone(735,295,35,3,.86)+tone(735*1.017,284,31),24)*.38+snap+punch*.82)
write("scatter",.31,decay(hiss(120,6200),26)*1.18+decay(tone(354,76,22),16)*.79+punch,.032)
write("drone",.23,decay(tone(1380,424,39,2,1.02),29)*.61+decay(tone(391,113,36),24)+snap,.048)
write("arc",.35,decay(tone(1260,363,16,1.5,2.0),15)+decay(hiss(1400,8700)*np.sin(t*187),12),.037)
write("rail",.53,decay(tone(1540,84,21,1.6,2.83),9)*.64+decay(hiss(470,5000),25)*.6+punch,.081)
write("rocket",.45,decay(hiss(180,2000),9,.024)+decay(tone(161,640,8),14)*.45+snap,.044)
write("laser",.51,decay(tone(830,87,14,2,3.0),8.6)+decay(hiss(400,5000),18)*.69,.065)
write("hit",.34,decay(hiss(120,3400),15)+decay(tone(450,82,43,2,3.2),16)+punch)
write("shield",.29,decay(tone(342,653,18,2,1.86),17)+snap,.035)
write("blast",.56,decay(hiss(190,4300),24)*1.26+decay(hiss(34,490),10)*2.4+decay(tone(127,39,33,.5,1.5),13),.057)
write("rupture",1.44,decay(hiss(160,5500),9)+decay(hiss(33,440),4)*3.6+decay(tone(93,37,26,.5,2.2),6),.139)
write("dash",.33,decay(tone(100,430,11),14)+decay(hiss(130,3600),11,.045)*1.07)
write("nova",.83,decay(tone(1020,47,15,1,1.93),7)+decay(hiss(50,900),5.6,.064)*2,.136)
write("tick",.078,decay(tone(1130,810,45),50))
write("equip",.23,chime([62,69],.052))
write("loot",.34,chime([78,81,85],.057),.051)
write("up",.87,chime([62,69,74,78,81],.086),.164)
write("alarm",.85,chime([57,58,57,58],.142)+decay(tone(221,110,4),4.8)*.45)
write("secret",1.26,chime([69,74,76,81,78,86],.115),.17)
write("wing",.13,decay(tone(685,282,62,1.3,.81),32)+snap*.36)
write("aft",.22,punch*.61+decay(hiss(172,4210),24)*.78+decay(tone(152,60,36),25),.022)
write("charge",.78,chime([62,65,69,74],.056)+decay(tone(97,933,4,.5,1.2),4,.079)*.67,.074)
# Each set announces its leading edge with the same D, then resolves differently.
write("firestorm",1.08,chime([50,57,62,65,69],.056)+decay(hiss(110,1800),3,.17)*1.6+decay(tone(139,37,8),6),.106)
write("mirror",1.19,chime([62,81,78,81,86],.093)+decay(tone(185,587,7,2,.76),4,.091)*.68,.128)
write("thunder",1.25,chime([62,65,74,77],.045)+decay(tone(1034,71,8,2.48,3.1),4,.018)*.65+decay(hiss(810,7600),4,.036)*.68,.15)
write("recover",1.33,chime([62,66,69,71,76,81],.102)+decay(tone(212,440,9,2,.99),3,.066)*.39,.18)
# Short, separated cues for metal, fuel and electricity. These are authored
# at the same peak level as the older bank, then mixed by role in Godot.
write("fracture",.64,decay(tone(993,241,8,3,2.79),9)+decay(hiss(2200,7800),12)*.61+decay(tone(770,109,5,.5,1.2),7),.074)
write("reform",.45,chime([62,69,76],.05)*.92+decay(tone(260,785,5),9,.018),.06)
write("detonate",.98,decay(hiss(60,420),7,.012)*4.1+decay(hiss(130,2200),8,.027)+decay(tone(252,39,33),9.4),.16)
write("turret",.32,decay(hiss(310,2300),24)*1.1+decay(tone(254,57,21,.5,2.8),17)+punch,.045)
write("ping",.14,decay(tone(887,478,39,2.42,1.41),39)+snap,.019)
write("impact",.24,decay(tone(370,126,32,3.84,2.62),28)*.83+decay(hiss(420,3100),31)+punch*.32,.022)
write("lock",.59,chime([74,81,74],.084)*.58+decay(tone(425,843,4,2,1.63),6,.049),.051)
write("aftershock",.39,decay(hiss(87,850),16)*2.65+decay(hiss(370,3600),15)+decay(tone(86,39,45),11),.061)
# Three stored cells use a quiet ready signal. The discharge cue sits over
# the smaller one-shot sound of each actual weapon.
write("primed",.39,chime([74,81,86],.048)*.76+decay(tone(358,988,6,.5,1.18),11,.015),.046)
write("plasma",.89,decay(tone(386,62,12,.5,2.45),5.7)+decay(tone(1198,153,17,2.3,3),11)*.34+punch+decay(hiss(80,970),9.5),.078)
write("hail",.75,decay(hiss(80,840),10)*2.6+decay(hiss(500,7000),11)*.84+decay(tone(345,67,22,3,4),9)+snap*.68,.063)
write("fork",.72,decay(tone(690,217,8,.504,2.8),6.5,.015)+decay(tone(552,1750,3,3.04,2.3),8.1)*.62+decay(hiss(770,3900),10)*.44,.091)
write("swarm",.84,chime([50,57,62,74,77],.074)*.56+decay(tone(148,566,11,3.9,2.1),8.9)+decay(hiss(235,2650),4.8,.11)*1.1,.072)
# Flagship horn matches the first notes of Siege. A pair of nearly
# unison carriers open up on the downbeat with the two moving mounts.
def timed(signal,seconds):
    n = int(seconds*RATE)
    return np.pad(signal[:len(t)-n],(n,0))

beat = 60/162
horn = np.zeros_like(t)
for pos,key in [(0,50),(.75,45),(1,50),(1.52,53),(2.75,52),(3.5,50)]:
    f = 440*2**((key-69)/12)
    brass = tone(f*.89,f,32,2,2.7,6)+tone(f*1.08,f*1.008,28,1,2.2,9)
    horn += timed(decay(brass,7 if pos<3.5 else 4,.024),pos*beat)
hydraulics = decay(hiss(240,5200),5,.15)*.4+decay(tone(90,199,3,5,.54),5,.18)*.35
write("arrival",1.79,horn*.38+timed(hydraulics,beat)+timed(punch,beat*3),.118)
# Snap, tearing metal, then a delayed low-frequency pressure front.
rip = decay(hiss(860,7400),22)*1.5+decay(tone(910,160,10,2.84,3,8),10)*.61
shock = decay(hiss(36,370),3.98,.025)*3.1+decay(tone(147,34,15,.5,.64),4.6,.019)
echo = decay(hiss(180,3600),5.1,.034)
write("sunder",1.58,rip+timed(shock,.048)+timed(echo,.115)+timed(echo*.6,.262),.151)

# Spatial flybys. The source crosses the pilot near the middle of a
# two-second envelope, with the highest frequencies dropping away first.
passage = np.sin(np.pi*np.minimum(t/1.98, 1.))**1.45
approach = np.exp(-((t-.90)/.31)**2)
spray = hiss(440,7720)*(.21+.06*np.sin(17*t)) + hiss(160,1400)*1.2
falls = passage*(hiss(55,380)*3.3+spray*(.28+approach))
for i in range(21):
    falls += timed(decay(tone(540+94*(i%7),1720,57,1,.36),64)*.13,.32+i*.061)
write("falls",1.98,falls,.109)
rumble = hiss(38,182)*3.8+.16*tone(116,63,1,4,2,.32)
furnace = passage*(rumble+(.3+.22*np.cos(9*t))*hiss(130,4150))
for i in range(9):
    furnace += timed(decay(hiss(1600,6100),46)*.31,.21+i*.163)
write("furnace",1.98,furnace,.073)
motor = tone(396,245,1.1,2,.94,.8)*.12+tone(208,166,.67,3,.78,.16)*.17
crossing = passage*(motor+hiss(56,350)*1.54+hiss(510,3100)*approach*.61)
for i in range(10):
    crossing += timed(decay(hiss(264,5800)+tone(292,116,26,3.4,1.62)*.34,31,.004)*.46,.47+i*.113)
write("crossing",1.98,crossing,.036)

# Short warning a fifth apart, followed by a descending lower operator.
warn = decay(tone(590,554,75,3.0,1.3,18),16,.005)
warn += timed(decay(tone(410,370,48,3.0,1.4,21),12,.004),.138)
warn += timed(decay(tone(208,171,16,1.5,1.76,15),9,.011)*.8,.268)
write("critical",.81,warn,.069)
# A rising glissando settles into a fifth as a plate closes.
weld = decay(tone(170,494,9,2.0,2.1,19),6,.03)*.55
weld += timed(decay(tone(742,740,18,3.0,.84,17),8,.008),.115)*.63
weld += timed(decay(hiss(2200,6700),28,.002)*.17,.05)
write("weld",.73,weld,.045)

# Two opposed actuators hand a plate to the catch. The main lock closes at
# the same instant as the moving bracket in the equipment bay.
latch = decay(hiss(1100,6900)+.37*tone(760,280,63,4,2),51)
servo = decay(tone(573,300,12,2,1.08)*.29+hiss(120,735)*1.24,7,.045)
lock = decay(tone(285,71,38,2.46,3.01),19)+hiss(510,3600)*np.exp(-29*t)
write("install",.76,latch*.43+timed(servo,.08)+timed(latch*.38,.325)+timed(lock,.385),.039)

# A low heartbeat and several short rising formants announce a living graft.
knit = decay(tone(278,604,5,.5,2.7,13)*.48+hiss(270,1380),6,.058)
for i in range(6):
    knit += timed(decay(tone(231+32*i,790+i*128,14,1.5,1.4),19,.011)*.25,.055*i)
pulse = decay(tone(167,77,35,1.68,.66),14,.007)
write("graft",.91,knit+timed(pulse,.27)+timed(pulse*.83,.415),.082)
