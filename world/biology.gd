extends RefCounted

# Living technology keeps a compatible base weapon. A saved item carries
# only its identity and normal equipment data. Timers belong to the flight.
const Razor = preload("res://world/razor.gd")
const Strain = preload("res://world/strains.gd")
const Core = preload("res://world/cores.gd")
const PARENTS = [7,1,9]
const HYBRIDS = ["Borealis","Sunspore","Duskthorn"]
const NAMES = ["Fang bloom","Egg sac","Hunt eye","Second heart","Spore veil",
	"Carapace","Molt jets","Tendrils","Hatchling","Stinger"]
const MODELS = [0,2,2,2,2,2,2,2,0,2]
const BIO = Color("b4f65f")
const LINES = ["Glacier","Kiln","Raptor","Brood"]
const COLORS = [Color("65d5ff"),Color("ffbe55"),Color("ff7469"),BIO]
const EFFECT = [
	"Every third volley fires homing larvae.",
	"A blast scatters six acidic spines.",
	"Every sixth critical hit restores hull.",
	"Fires faster while shields are down.",
	"Shield break launches homing larvae.",
	"Kills repair hull. Shield capacity falls by 30.",
	"Dash to shed a trail of explosive spores.",
	"Collect a part to regenerate your hull.",
	"Wing command hatches a swarm.",
	"Switch rear aim to eject an acid mine."
]
# Values modify secondary systems. Each model keeps its rolled primary.
const TUNING = {
	2:[{}, {2:11,3:-12}, {1:14,0:-3}],
	3:[{}, {3:25,4:-22}, {0:8,3:-21}],
	4:[{}, {4:42,6:-36}, {3:22,4:-24}],
	5:[{}, {5:55,6:-68}, {6:70,5:-30}],
	6:[{}, {6:74,4:-20}, {4:25,6:-36}],
	7:[{}, {7:110,6:-52}, {1:12,7:-45}]
}
const NOTES = {
	2:["Steady aim","+11% crit   /   −12% fire rate","+14 missiles   /   −3 damage"],
	3:["Stable output","+25% fire rate   /   −22 shield","+8 damage   /   −21% fire rate"],
	4:["Balanced field","+42 shield   /   −36 speed","+22% fire rate   /   −24 shield"],
	5:["Balanced armor","+55 hull   /   −68 speed","+70 speed   /   −30 hull"],
	6:["Balanced thrust","+74 speed   /   −20 shield","+25 shield   /   −36 speed"],
	7:["Balanced intake","+110 range   /   −52 speed","+12 missiles   /   −45 range"]
}
const BONUSES = [
	["+18 shield","+25 hull"],
	["+16 missile power","+7 gun damage"],
	["+15% fire rate","+15% crit chance"],
	["Hatch larvae on the 8th kill","Swarm repairs 12 hull"]
]
var critical_hits = 0
var kills = 0
var cooldown = 0.0
var shell = 0.0
var active = [0,0,0,0]

static func alien(item):
	return item!=null and item.get("living",false)

static func valid(item):
	if not Strain.valid(item) or not Razor.valid(item):
		return false
	if not item.has("living"):
		return true
	if not (item.living is bool and item.living and item.tier==3 and item.model==MODELS[item.slot]):
		return false
	return not item.has("relic") or int(item.relic) in PARENTS

static func family(item):
	if alien(item):
		return 3
	return item.model if item.slot in TUNING else -1

static func counts(parts):
	var result = [0,0,0,0]
	for item in parts:
		if item:
			var line = family(item)
			if line>=0:
				result[line] += 1
	return result

static func apply(result,parts,core=-1):
	for item in parts:
		if not item:
			continue
		if alien(item):
			Strain.modify(item,result)
			if item.slot==5:
				result[4] -= 30
		elif TUNING.has(item.slot):
			var tuning = TUNING[item.slot][item.model]
			for stat in tuning:
				result[stat] += tuning[stat]
	var sets = counts(parts)
	for i in 3:
		if sets[i]>=3:
			result[[4,1,3][i]] += [18,16,15][i]
		if sets[i]>=5:
			result[[5,0,2][i]] += [25,7,15][i]
	Core.apply(result,core)
	for i in 8:
		result[i] = maxi(result[i],[1,0,0,-50,0,28,150,45][i])
	result[2] = mini(100,result[2])

static func describe(item):
	if item.has("vault"):
		return ["Overdrive doubles Hunt eye repair rate.","Dash missiles burst into six spines each.","Reprieve sheds eight explosive spores."][item.vault]
	if alien(item):
		return EFFECT[item.slot]
	var series = family(item)
	if series<0:
		return ""
	return NOTES[item.slot][series]

static func grade(item):
	return 1+floori((item.level-1)/3.0) if alien(item) else 0

func reset():
	critical_hits = 0
	kills = 0
	cooldown = 0
	shell = 0

func tick(dt):
	cooldown = maxf(0,cooldown-dt)
	shell = maxf(0,shell-dt)

func hatch(game,origin,count,damage,channel=-1):
	if game.fleet.ending:
		return
	for i in count:
		var dir = Vector2.UP.rotated((i-.5*(count-1))*.49)
		game.shoot(origin,dir*515,damage,false,true,"larva",game.Logbook.LIVING if channel<0 else channel)
	game.sfx("wing")

func volley(game):
	var rank = grade(game.gear.equipped[0])
	if rank and game.arsenal.volley%3==0:
		hatch(game,game.pilot,2,game.stats[0]*(.35+.12*rank))
	rank = grade(game.gear.equipped[3])
	if rank and game.shield<=0:
		game.reload /= 1.3+.1*rank

func critical(game):
	var rank = grade(game.gear.equipped[2])
	if rank:
		critical_hits += 1
		var interval = 3 if game.gear.equipped[2].has("vault") and game.overdrive>0 else 6
		if critical_hits%interval==0 and game.hive.corrosion<=0:
			game.restore_hull("Hunt eye",minf(game.stats[5],game.hull+rank+1))

func fracture(game):
	var rank = grade(game.gear.equipped[4])
	if rank and shell<=0:
		shell = 4.0
		hatch(game,game.pilot,4+rank,game.stats[4]*.35)

func on_kill(game):
	var rank = grade(game.gear.equipped[5])
	if rank and game.hive.corrosion<=0:
		game.restore_hull("Carapace",minf(game.stats[5],game.hull+rank))
	if active[3]<2:
		return
	kills += 1
	if kills>=8:
		kills = 0
		hatch(game,game.pilot,active[3]+1,game.stats[0]*.8)
		if active[3]>=4 and game.hive.corrosion<=0:
			game.restore_hull("Brood swarm",minf(game.stats[5],game.hull+12))

func mine(game,p,dir,rank):
	game.shoot(p,dir*145,35+10*rank,false,false,"spore",game.Logbook.LIVING)
	game.shots.back().drifting = true
	game.shots.back().radius = 140+rank*18

func dash(game):
	var rank = grade(game.gear.equipped[6])
	if rank:
		for i in range(-1,2):
			mine(game,game.pilot+Vector2(i*54,7),Vector2.DOWN.rotated(-.57*i),rank)

func collect(game):
	var rank = grade(game.gear.equipped[7])
	if rank and game.hive.corrosion<=0:
		game.restore_hull("Tendrils",minf(game.stats[5],game.hull+6+rank*2))

func command(game,i):
	var rank = grade(game.gear.supports[i])
	if not rank:
		return
	if i==2 and cooldown<=0:
		mine(game,game.pilot,Vector2.DOWN,rank)
		cooldown = 2.5
	elif i<2:
		hatch(game,game.support.position[i],3+rank,game.gear.power(game.gear.supports[i]))

func scatter(game,shot,p):
	if not shot.get("brood",false):
		return
	for i in 6:
		game.shoot(p,Vector2.from_angle(i*TAU/6)*759,shot.damage*.29,false,false,"spine",game.Logbook.LIVING)
