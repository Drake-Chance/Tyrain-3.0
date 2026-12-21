extends RefCounted

# Captured Ministry prototypes. Each pilot's tactic suggests what the
# recovered part does. Use fixed models and mods so the intel is truthful.
const Traits = preload("res://world/affixes.gd")
const Salvage = preload("res://world/salvage.gd")
const NAMES = ["","Slipjet","Shattercap","Lifeline","Eventide","Verdict"]
const MOUNTS = [-1,6,1,4,0,3]
const MODELS = [-1,1,2,1,2,2]
const EFFECTS = [-1,Traits.SALVO,Traits.CULL,Traits.REPRIEVE,Traits.LUNGE,Traits.WILDFIRE]
const POWER = [0,76,25,56,13,21]
const MODS = [{},{"3":6,"4":12},{"0":3,"2":4},{"5":18,"6":14},{"3":7,"2":4},{"0":4,"4":15}]
const SLOTS = ["","Thrusters","Missiles","Shield","Main gun","Reactor"]
const PAY = [0,55,75,75,95,125]

static func pay(area):
	return PAY[area] if area in range(1,6) else 0

static func summary(area):
	if area not in range(1,6):
		return ""
	return NAMES[area]+"   /   "+SLOTS[area]+"   /   "+Traits.NAMES[EFFECTS[area]]

static func icon(area):
	if area not in range(1,6):
		return null
	return {"bounty":area,"tier":2,"level":1,"xp":0,"slot":MOUNTS[area],"model":MODELS[area],
		"affix":EFFECTS[area],"base":POWER[area],"mods":MODS[area].duplicate()}

static func preview(area,cycle,gear=null):
	var part = icon(area)
	if part:
		part.level = mini(8,3+int(area>=4)+cycle)
		if gear:
			Salvage.prepare(gear,part,Salvage.BOSS)
	return part

static func valid(item):
	if not item.has("bounty"):
		return true
	var id = item.bounty
	if typeof(id) not in [TYPE_FLOAT,TYPE_INT] or int(id)!=id or int(id) not in range(1,6):
		return false
	item.bounty = int(id)
	if item.has("relic") or item.has("living") or item.has("signature") or item.has("crown") or item.has("vault"):
		return false
	return item.tier==2 and item.slot==MOUNTS[int(id)] and item.model==MODELS[int(id)] and item.get("affix")==EFFECTS[int(id)]

static func recovered(gear,area):
	for bay in [gear.equipped,gear.supports,gear.cargo,gear.reserve,gear.pending_rewards]:
		for part in bay:
			if part and part.get("bounty")==area:
				return true
	return false

static func claim(run,g,e):
	var area = run.map.area
	var part = preview(area,run.record.cycle)
	if not part:
		return
	# Protect the first copy. Salvage later copies individually if desired.
	part.locked = not recovered(run.gear,area)
	run.gear.scrap += pay(area)
	run.loot(g,part,e.pos,run.Salvage.BOSS)
	run.burst(e.pos+Vector2(0,34),12,"ffd28c",1.1,"Bounty   +%d"%pay(area),null,"bounty")
	return part
