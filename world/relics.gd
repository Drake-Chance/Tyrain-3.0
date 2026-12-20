extends RefCounted

const Challenge = preload("res://world/difficulty.gd")
const NAMES = ["Crosswind","Caldera","Crown Glass","White Keel","Switchback","Firefly","Far Field","Undertow","Mantle","Night Veil"]
const SLOTS = [6,1,2,5,9,8,7,0,3,4]
const MODELS = [2,2,1,1,1,0,2,0,1,2]
const SOURCES = ["Warden   /   The Rift","Furnace   /   Ember Fault","Archon   /   Neon Reach",
	"Whitecap   /   Iona","Iron Marshal   /   Red Mesa","Orchid   /   Nacre","Sundown   /   The Boneyard",
	"Ghost Current","Magma Siphon","Blackout"]
const HOOKS = ["Dash","Warhead impact","Five critical hits","Lethal damage","Rear mode switch",
	"Wing command","Collect a part","Fourth volley","Ten kills in a chain","Shield break"]
const RULES = [
	["Dash to launch a fan of guided rockets.","The rockets turn toward nearby ships."],
	["A Hornet blast ejects hot metal.","The fragments fly out in all directions."],
	["Every fifth critical hit restores charge","to both wings, up to a full charge."],
	["Once per flight, survive a fatal hit.","Gain 2 seconds of immunity and repair."],
	["Switch the rear gun mode for a burst.","Fires astern. Recharges in 3 seconds."],
	["Command this wing to launch a salvo","and repair your shield at the same time."],
	["Collect equipment to refill your pulse.","Repairs and overdrives do not count."],
	["Every fourth volley sends out a bolt","that arcs through nearby targets."],
	["Every ten kills in an unbroken chain","trigger a burst of overdrive."],
	["Breaking the shield clears nearby shots.","Lasers can still pass through the veil."]
]
const PRICE = 660
const HUE = Color("ffe094")
var charge = 0
var rescued = false
var cooldown = 0.0
var discharge = 0.0
var veil = 0
var last = -1
var last_time = 0.0

static func valid(item):
	if not item.has("relic"):
		return true
	var i = item.relic
	if typeof(i) not in [TYPE_FLOAT,TYPE_INT] or i!=int(i) or i<0 or i>=NAMES.size():
		return false
	return item.tier==3 and item.slot==SLOTS[int(i)] and item.model==MODELS[int(i)]

static func access(gear,i):
	if i<0 or i>=NAMES.size():
		return false
	var ids = [str(i),"story-"+str(i)] if i<3 else ["frontier-"+str(i-3)] if i<7 else ["secret-"+str(i-7)]
	for mode in 4:
		for id in ids:
			if gear.records.get(Challenge.record(id,mode),{}).get("wins",0)>0:
				return true
	return false

static func best(gear,i):
	var address = -1
	for n in gear.END:
		var part = gear.at(n)
		if not part or part.get("relic",-1)!=i:
			continue
		if gear.mounted(n):
			return n
		if address<0 or part.level>gear.at(address).level:
			address = n
	return address

static func awaiting(gear,i):
	return gear.pending_rewards.any(func(item): return item.get("relic",-1)==i)

static func value(i,rank):
	return [3+rank,6+2*rank,8+3*rank,15+5*rank,5+2*rank,12+6*rank,2+rank,2+rank,2+rank,122+34*rank][i]

static func detail(i,rank):
	return ["%d rockets","%d fragments","+%d%% wing charge","Restore %d%% hull","%d shells","+%d shield",
		"+%d pulse charge","%d lightning jumps","%d s overdrive","Clear %d px"][i]%value(i,rank)

func reset():
	charge = 0
	cooldown = 0
	rescued = false
	discharge = 0
	last = -1
	last_time = 0

func tick(dt):
	cooldown = maxf(0,cooldown-dt)
	discharge = maxf(0,discharge-dt)
	last_time = maxf(0,last_time-dt)

# Match the actual part on every trigger, including after an in-flight swap.
# Recharge times and the one rescue belong to the sortie, never to a copy.
func power(game,i,wing=-1):
	var slot = SLOTS[i]
	var item = game.gear.supports[wing] if slot==8 else game.gear.supports[2] if slot==9 else game.gear.equipped[slot]
	if not item or item.get("relic",-1)!=i:
		return 0
	return value(i,game.gear.rank(item))

func signal_event(game,i):
	if last!=i or last_time<=0:
		game.popup(game.pilot+Vector2(0,-63),NAMES[i].to_upper(),HUE)
		last_time = 1.9
		last = i

func dash(game):
	var count = power(game,0)
	if count:
		for i in count:
			game.shoot(game.pilot,Vector2.UP.rotated((i-(count-1)*.5)*.67)*675,game.stats[0]*.72,false,true,"rocket",game.Logbook.RELICS)
		signal_event(game,0)
		game.sfx("rocket")

func detonate(game,shot,point):
	var count = shot.get("fragments",0)
	if count and not game.fleet.ending:
		for i in count:
			var direction = Vector2.from_angle(TAU*i/count+shot.age)
			game.shoot(point+direction*25,direction*662,shot.damage*.16,false,false,"buck",game.Logbook.RELICS)
		game.sfx("scatter")

func critical(game):
	var amount = power(game,2)
	if not amount:
		return
	charge += 1
	if charge>=5:
		charge = 0
		for i in 2:
			game.support.charge[i] = minf(1.0,game.support.charge[i]+amount*.01)
		signal_event(game,2)

func rescue(game):
	var amount = power(game,3)
	if not rescued and amount and game.hull<=0:
		rescued = true
		game.restore_hull("White Keel",ceilf(game.stats[5]*amount*.01))
		game.immune = 2.0
		signal_event(game,3)
		game.sfx("recover")

func switch_mode(game):
	var count = power(game,4)
	if count and cooldown<=0:
		cooldown = 3.0
		for i in count:
			var ray = Vector2.DOWN.rotated((i-(count-1)*.5)*.21)
			game.shoot(game.pilot,ray*820,game.gear.power(game.gear.supports[2])*.67,false,false,"buck",game.Logbook.RELICS)
		signal_event(game,4)
		game.sfx("aft")

func command(game,wing):
	var amount = power(game,5,wing)
	if amount:
		game.restore_shield("Firefly",minf(game.stats[4],game.shield+amount))
		game.arsenal.trace(game.support.position[wing],game.pilot,false)
		signal_event(game,5)

func pickup(game):
	var amount = power(game,6)
	if amount and game.pulse_charge<game.pulse_cost and game.flying:
		game.pulse_charge = mini(game.pulse_cost,game.pulse_charge+amount)
		signal_event(game,6)

func volley(game):
	var amount = power(game,7)
	if amount and game.arsenal.volley%4==0:
		game.shoot(game.muzzle(0,-34),Vector2.UP*1030,game.stats[0]*.86,false,false,"arc",game.Logbook.RELICS)
		game.shots.back().jumps = amount
		game.sfx("arc")

func chain(game):
	var amount = power(game,8)
	if amount and game.chain>0 and game.chain%10==0:
		game.overdrive = maxf(game.overdrive,amount)
		signal_event(game,8)

func fracture(game):
	veil = power(game,9)
	if not veil:
		return
	discharge = .26
	for b in game.shots.duplicate():
		if b.bad and game.pilot.distance_to(b.pos)<=veil:
			b.dispelled = true
			game.shots.erase(b)
			game.defense.clear_rounds("Night Veil")
	signal_event(game,9)

func draw(game):
	if discharge<=0 or game.options.values.low_flash:
		return
	var t = discharge/.26
	var r = veil if game.options.values.reduced_motion else veil*sqrt(1-t)
	game.ring(game.pilot.x,game.pilot.y,r,Color("ce94ff",t),3.5)
