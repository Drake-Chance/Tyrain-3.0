extends RefCounted

# World positions are shared by the flight computer, combat and coast.
# Save identifiers deliberately survive changes in map art and placements.
const ZONE = 6
const DESCENT = Vector2(765,-560)
const SITES = [Vector2(-1520,0),Vector2(380,-1010),Vector2(510,1030)]
const NAMES = ["Intake","North lift","South lift"]
const DREDGE = Vector2(2650,0)
const NEST = Vector2(-1440,1260)
const EXIT = Vector2(-3350,0)
const START = Vector2(-3090,0)
const BOUNDS = Rect2(-3600,-1730,7200,3460)
const CACHES = [Vector2(-2440,-1160),Vector2(1570,-1390),Vector2(2030,1270)]
const Salvage = preload("res://world/salvage.gd")

static func id(i):
	return "6/dredge" if i==3 else "6/pump/%d"%i

static func name_of(i):
	return "Dredge Nine" if i==3 else NAMES[i]

static func position(i):
	return DREDGE if i==3 else SITES[i]

static func available(state):
	return state.lantern.called(1) or state.taken.has("1/convoy") or state.seen(ZONE)

static func count(state):
	var total = 0
	for i in 3:
		total += int(state.taken.has(id(i)))
	return total

static func open(state):
	return count(state)>=2

static func won(state):
	return state.taken.has(id(3))

static func reward(run,g):
	var part = run.gear.graft(8)
	part.level = 6
	run.gear.scrap += 180
	run.loot(g,part,run.tide.wreck,Salvage.BOSS)
	run.burst(run.tide.wreck+Vector2(0,42),15,"ffcf76",1.5,"Dredge    +180",null,"bounty")
	return part
