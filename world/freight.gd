extends RefCounted

# Winning a Drift flight brings the Ministry's confiscation convoy
# into radio range. An investigation-first pilot can find it after one log.
const DRIFT = 1
const REACH = 4
const Salvage = preload("res://world/salvage.gd")

static func id(area):
	return "%d/convoy"%area

static func available(state,area):
	if state.taken.has(id(area)):
		return false
	return area==REACH or (area==DRIFT and (state.lantern.called(DRIFT) or state.evidence(0) or state.evidence(1)))

static func name_of(area):
	return "Tithe Runner" if area==DRIFT else "Crown Mint"

static func prize(area):
	return "Wake coil" if area==DRIFT else "Resonance core"

static func credits(area):
	return 105 if area==DRIFT else 175

static func effect(area):
	return "Half dash cooldown" if area==DRIFT else "Kills restore 5 shield"

static func item(area):
	if area not in [DRIFT,REACH]:
		return null
	var coil = area==DRIFT
	return {"freight":area,"slot":6 if coil else 3,"model":2 if coil else 1,"tier":3,
		"level":4 if coil else 6,"xp":0,"base":81 if coil else 23,
		"mods":{"2":3,"5":12} if coil else {"0":3,"4":17}}

static func preview(gear,area):
	var part = item(area)
	if part:
		Salvage.prepare(gear,part,Salvage.BOSS)
	return part

static func valid(part):
	if not part.has("freight"):
		return true
	var area = part.freight
	if typeof(area) not in [TYPE_FLOAT,TYPE_INT] or area!=int(area) or int(area) not in [DRIFT,REACH]:
		return false
	for field in ["relic","signature","bounty","living","crown","affix","vault"]:
		if part.has(field):
			return false
	part.freight = int(area)
	var original = item(part.freight)
	return part.tier==3 and part.slot==original.slot and part.model==original.model and part.level>=original.level

static func recovered(gear,area):
	for bay in [gear.equipped,gear.supports,gear.cargo,gear.reserve,gear.pending_rewards]:
		for part in bay:
			if part and part.get("freight")==area:
				return true
	return false

static func reward(run,g,position):
	var area = run.map.area
	var part = item(area)
	if not part:
		return
	part.locked = not recovered(run.gear,area)
	run.gear.scrap += credits(area)
	run.loot(g,part,position,Salvage.BOSS)
	run.burst(position+Vector2(0,38),12,"ffd28c",1.25,"Cargo    +%d"%credits(area),null,"bounty")
	return part
