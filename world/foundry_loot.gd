extends RefCounted

const Salvage = preload("res://world/salvage.gd")
const NAME = "Bellwire"
const EFFECT = "Dash to arc between up to three enemies."
const TINT = Color("ffb95e")
const VOLT = Color("9dfff3")
const BASE = 17
const BONUSES = {"3":5,"6":18}
const FIELDS = ["bellwire","slot","model","tier","base","mods","level","xp","locked","chip","tune","mastery"]

# The twins' weapon fits either sidekick mount. Use the same guaranteed
# minimum in the chart preview and at the moment of recovery.
static func reward(gear):
	var item = {"bellwire":true,"slot":8,"model":2,"tier":3,"level":6,"xp":0,
		"base":BASE,"mods":BONUSES.duplicate(),"locked":true,"chip":2}
	return Salvage.prepare(gear,item,Salvage.BOSS)

static func fitted(item):
	return item is Dictionary and item.get("bellwire") is bool and item.bellwire

static func valid(item):
	if not item.has("bellwire"):
		return true
	if not fitted(item) or item.get("mods") is not Dictionary or item.mods.size()!=BONUSES.size():
		return false
	for key in item:
		if key not in FIELDS:
			return false
	for key in ["slot","model","tier","base","level","xp"]:
		var v = item.get(key)
		if typeof(v) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(v) or v!=int(v):
			return false
	for key in BONUSES:
		var v = item.mods.get(key)
		if typeof(v) not in [TYPE_FLOAT,TYPE_INT] or v!=BONUSES[key]:
			return false
	return item.slot==8 and item.model==2 and item.tier==3 and item.level>=6 and item.base==BASE

# A second copy still works as a separate Prism cannon. The strongest
# equipped copy drives one wire, so duplicates cannot double the burst.
static func source(gear):
	var wing = -1
	for i in 2:
		var part = gear.supports[i]
		if fitted(part) and (wing<0 or part.level>gear.supports[wing].level):
			wing = i
	return wing

static func reach(gear,part):
	return 300+32*gear.rank(part)

static func damage(gear,part,i):
	return roundi(gear.power(part)*2.2*(1-.2*i))

static func detail(gear,part):
	return "Dash arc   /   %d m   /   %d, %d, %d damage   /   One chain"%[reach(gear,part),
		damage(gear,part,0),damage(gear,part,1),damage(gear,part,2)]
