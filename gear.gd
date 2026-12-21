extends RefCounted

signal recovered(part,queued)
signal trained(part,previous)

const Mastery = preload("res://world/mastery.gd")
const Affix = preload("res://world/affixes.gd")
const Wanted = preload("res://world/wanted_rewards.gd")
const Freight = preload("res://world/freight.gd")
const Foundry = preload("res://world/foundry_loot.gd")
const Signature = preload("res://world/trophies.gd")
const Tune = preload("res://world/tuning.gd")
const Core = preload("res://world/cores.gd")
const Rogue = preload("res://world/rogue.gd")
const Salvage = preload("res://world/salvage.gd")
var arcade = Rogue.new()
var core = -1
var cores = [false,false,false,false,false,false]
const Bio = preload("res://world/biology.gd")
const Loadouts = preload("res://world/loadouts.gd")
const Relics = preload("res://world/relics.gd")
const Hull = preload("res://world/airframes.gd")
var builds = Loadouts.new()
var airframe = 0

const SLOTS = ["Main gun", "Missiles", "Targeting", "Reactor", "Shield", "Hull", "Thrusters", "Collector", "Sidekick", "Rear gun"]
const NAMES = [
	["Pulse cannon", "Twin lance", "Scattergun", "Arc emitter", "Sunrail", "Wing drones"],
	["Wasp rack", "Talon pod", "Hornet bay"],
	["Iris sensor", "Eagle eye", "Echo array"],
	["Ion core", "Flux cell", "Nova core"],
	["Arc barrier", "Aegis field", "Halo shield"],
	["Alloy plate", "Titan shell", "Carbon weave"],
	["Vector jets", "Warp drive", "Helix drive"],
	["Salvage rig", "Void magnet", "Tractor coil"],
	["Comet", "Mender", "Prism"],
	["Tail lance", "Buckshot", "Spore pod"]
]
const PATTERNS = ["Single shot","Twin shot","Spread shot","Chain lightning","Piercing rail","Drone wing"]
const PAYLOADS = ["Homing missile","Split volley","Blast radius"]
const COST = [0,95,240,980]
# Mount, model, role, description lines and pattern readout.
const RECIPES = [
	[0,0,"Precision","A fast stream of concentrated plasma.","Steer to keep a target in the firing line.","1 × 100%","0.155 s"],
	[0,1,"Duplex","Parallel lances fire a tight pair of bolts.","Keep both barrels on a heavy hull.","2 × 64%","0.180 s"],
	[0,2,"Crowd control","Five shells sweep a broad cone.","Close the distance to land all five.","5 × 45%","0.265 s"],
	[0,3,"Conduction","A spark jumps to two nearby targets.","Arc through a squadron or a fuel depot.","160% + jumps","0.295 s"],
	[0,4,"Penetration","A burst of light cuts through a column.","Pierces aircraft and ground installations.","1 × 325%","0.480 s"],
	[0,5,"Escort","Two drones flank your ship.","The center cannon still hits ground sites.","3 × 56%","0.235 s"],
	[1,0,"Homing","A single missile tracks the nearest foe.","The light rack reloads quickly.","1 × 100%","0.860 s"],
	[1,1,"Swarm","A pair of fast seeking darts.","Both can lock on to the same ship.","2 × 68%","1.050 s"],
	[1,2,"Demolition","Heavy warhead with a blast radius.","Nearby air targets take splash damage.","1 × 150%","1.420 s"],
	[8,0,"Interceptor","A pair of shots tracks nearby ships.","Discharge for a burst of guided darts.","2 × 65%","0.61 s"],
	[8,1,"Shield tender","Fires a bolt and restores shields on hit.","Discharge to repair your shield.","1 × 90%","0.88 s"],
	[8,2,"Arc drone","Lightning leaps between enemies.","Discharge to arc in three directions.","1 × 140%","1.05 s"],
	[9,0,"Rotary cannon","An aimed burst tracks the closest foe.","Switch to two fixed aft streams.","2 × 65%","0.44 s"],
	[9,1,"Shrapnel","Three short-range flechettes.","Switch to a wide rear-facing fan.","3 × 60%","0.65 s"],
	[9,2,"Demolition","Launch a volatile charge at a target.","Switch to a trail of drifting mines.","1 × 240%","1.12 s"]
]
const RARITY = ["Common", "Rare", "Epic", "Legendary"]
const COLORS = ["b4c5d5", "51b9ff", "c288ff", "ffb446"]
const STATS = ["Damage", "Missile power", "Crit chance", "Fire rate", "Shield", "Hull", "Speed", "Pickup range", "Wing power", "Rear power"]
const UNITS = ["", "", "%", "%", "", "", "", "", "", ""]
const BASE = [7, 0, 3, 0, 0, 80, 325, 72]
const POWER = [9, 18, 9, 15, 40, 40, 55, 100, 12, 15]
const PERKS = ["Extra side shots", "Double salvo", "Triple crit damage", "Kills restore 5 shield",
	"Faster shield regen", "Kills repair 2 hull", "Half dash cooldown", "Double kill scrap", "Faster wing charge", "Faster rear fire"]
const MAX_LEVEL = 10
const CAPACITY = 32
var equipped = []
var supports = [null,null,null]
var cargo = []
var reserve = []
var scrap = 0
var spores = 0
var record = 0
var records = {}
var maps = [false,false,false]
var vaults = [false,false,false]
var badges = [0,0,0]
var pending_rewards = []
# Session-only notifications. Keep references to the actual rolls so a sort,
# a duplicate model or a reward delivered into a sold slot can't move a badge.
var recent = []
var priority_slot = -1
var auto_salvage = 0

func roll(slot = -1, quality = -1, model = -1):
	if slot == -1:
		slot = randi_range(0, SLOTS.size()-1)
	if quality == -1:
		var chance = randf()
		quality = 3 if chance < 0.045 else 2 if chance < 0.2 else 1 if chance < 0.55 else 0
	if model == -1:
		model = randi_range(0, NAMES[slot].size()-1)
	var mods = {}
	var pool = range(8)
	if slot<8:
		pool.erase(slot)
	pool.shuffle()
	for i in mini(2,quality):
		var stat = pool[i]
		mods[str(stat)] = maxi(1, roundi(POWER[stat] * randf_range(0.18, 0.42)))
	return {"slot":slot, "tier":quality, "model":model, "level":1, "xp":0,
		"base":roundi(POWER[slot] * (1 + quality * 0.16) * randf_range(0.95, 1.1)), "mods":mods}

func support_kit():
	# Standard hardware for new pilots and older saves. No random bonuses.
	for i in 3:
		var slot = 8 if i<2 else 9
		supports[i] = {"slot":slot,"tier":0,"model":1 if i==1 else 0,
			"level":1,"xp":0,"base":POWER[slot],"mods":{}}

func initial(full_kit=true):
	support_kit()
	cargo.resize(CAPACITY)
	reserve.resize(CAPACITY)
	for i in 8:
		equipped.append(roll(i, [1,0,1,2,1,0,1,0][i], 0))
	var kinds = [0,4,6,3,2,1,7,5, 1,0,5,4,3,6]
	# Expeditions start with one spare to compare. The wider selection is
	# available for the training scenarios and the equipment test bench.
	for i in kinds.size() if full_kit else 1:
		cargo[i] = roll(kinds[i], [2,1,0,3,1,2,0,1,0,1,2,0,1,1][i], 1 if i < 8 else 2)

func relic(i):
	var part = roll(Relics.SLOTS[i],3,Relics.MODELS[i])
	part.relic = i
	# Protect the first copy even if it ends up in the delivery queue.
	if Relics.best(self,i)<0 and not Relics.awaiting(self,i):
		part.locked = true
	return part

func reproduce(i):
	var address = free_slot()
	if address<0 or scrap<Relics.PRICE or not Relics.access(self,i):
		return -1
	var item = relic(i)
	put(address,item)
	scrap -= Relics.PRICE
	return address

func graft(slot):
	var item = roll(slot,3,Bio.MODELS[slot])
	item.living = true
	item.locked = true
	return item

func hybrid(index):
	var part = relic(Bio.PARENTS[index])
	part.living = true
	part.locked = true
	add_xp(part,260)
	return part

func specimen(index,difficulty):
	var part = graft(Affix.SLOTS[index])
	part.vault = index
	part.affix = Affix.TRAITS[index]
	part.level = 5+difficulty
	return part

func title(item):
	if Foundry.fitted(item):
		return Foundry.NAME
	if item.has("freight"):
		return Freight.prize(item.freight)
	if item.has("bounty"):
		return Wanted.NAMES[item.bounty]
	if item.has("vault"):
		return Affix.SPECIMENS[item.vault]
	if item.has("signature"):
		return Signature.NAMES[item.signature]
	if Bio.alien(item) and item.has("relic"):
		return Bio.HYBRIDS[Bio.PARENTS.find(item.relic)]
	if Bio.alien(item):
		return Bio.NAMES[item.slot]
	if item.has("relic"):
		return Relics.NAMES[item.relic]
	return NAMES[item.slot][item.model]

# The first pattern is an early reward. The next two need time in the
# field, even when the pilot clears a long blockade between freighters.
const LEVEL_XP = [0,60,80,100,160,220,300,610,1060,1680,0]

func need(item):
	return LEVEL_XP[item.level]

static func rank(item):
	return floori((item.level-1)/3.0) if item else 0

static func pattern(item):
	var stage = rank(item)
	if item.slot==1:
		if item.model==2:
			return "Blast radius %d"%(155+stage*40)
		var count = (item.model+1+stage)*(2 if item.tier==3 else 1)
		return "1 missile per volley" if count==1 else "%d missiles per volley"%count
	if stage==0:
		return "New pattern at level 4"
	match item.model:
		0: return ["","Pulse fan every 3rd shot","Pulse fan every 2nd shot","Continuous pulse fan"][stage]
		1: return ["","Quad every 3rd shot","Quad every 2nd shot","Continuous quad shot"][stage]
		2: return "%d shells per volley"%(5+stage*2)
		3: return "%d arc jumps"%(stage+2)
		4: return "Side rails at ±%d"%(stage*28+32)
		_: return ["","Drone burst every 3rd shot","Drone burst every 2nd shot","Continuous drone burst"][stage]

func power(item):
	return item.base + (item.level - 1) * maxi(1, roundi(POWER[item.slot] * 0.12))

func bonuses(item):
	var result = [0,0,0,0,0,0,0,0,0,0]
	if item:
		result[item.slot] = power(item)
		var tuned = item.get("tune")
		for key in item.mods:
			if not tuned or int(key)!=tuned.source:
				result[int(key)] += item.mods[key]
		if tuned:
			result[tuned.target] += Tune.amount(POWER,tuned.target,tuned.grade)
	return result

func legendary(slot):
	return equipped[slot] != null and equipped[slot].tier == 3

func stats():
	return stats_for(equipped+supports)

func stats_for(parts,frame=-1,computer=-2):
	var result = BASE.duplicate()
	var offset = Hull.OFFSETS[airframe if frame<0 else frame]
	for i in result.size():
		result[i] += offset[i]
	var chips = builds.counts(parts)
	for i in 4:
		result[builds.BASIC[i]] += chips[i]*builds.AMOUNT[i]
		if chips[i]>=3:
			result[builds.BOOST[i]] += builds.EXTRA[i]
	for item in parts:
		var values = bonuses(item)
		for i in 8:
			result[i] += values[i]
	Bio.apply(result,parts,computer if computer!=-2 else core)
	return result

func add_xp(item, amount):
	var before = item.level
	item.xp += amount
	while item.level < MAX_LEVEL and item.xp >= need(item):
		item.xp -= need(item)
		item.level += 1
	if item.level == MAX_LEVEL:
		item.xp = 0
	return item.level - before

func reward(amount):
	var count = 0
	for item in equipped+supports:
		if not item:
			continue
		var previous = item.level
		if add_xp(item, amount) > 0:
			count += 1
			trained.emit(item,previous)
	return count

func price(item):
	return (item.tier + 1) * 12 + (item.level - 1) * 5

func upgrade_cost(item):
	return Salvage.upgrade_cost(item)

func upgrade(item):
	if item.level >= MAX_LEVEL or scrap < upgrade_cost(item):
		return false
	scrap -= upgrade_cost(item)
	add_xp(item, need(item) - item.xp)
	return true

# Preserve the original slot addresses. Cargo 0–31, mounts 32–39, reserve 40–71.
const RESERVE = CAPACITY+8
const SUPPORT = RESERVE+CAPACITY
const END = SUPPORT+3
const SUPPORT_LABELS = ["Left wing","Right wing","Rear gun"]

func mount_type(index):
	if index>=SUPPORT:
		return 9 if index==SUPPORT+2 else 8
	return index-CAPACITY

func destination(item):
	if item.slot==8:
		return SUPPORT+1 if supports[0] and not supports[1] else SUPPORT
	if item.slot==9:
		return SUPPORT+2
	return CAPACITY+item.slot

func mounted(index):
	return (index>=CAPACITY and index<RESERVE) or (index>=SUPPORT and index<END)

func alternatives(port):
	# Use addresses, not item equality. Identical rolls can have different
	# pins and saved ships. A fitted sidekick isn't a spare for the other wing.
	var result = []
	if mounted(port):
		var kind = mount_type(port)
		for base in [0,RESERVE]:
			for i in CAPACITY:
				var part = at(base+i)
				if part and part.slot==kind:
					result.append(base+i)
	return result

func at(index):
	if index<0 or index>=END:
		return null
	if index>=SUPPORT:
		return supports[index-SUPPORT]
	if index>=RESERVE:
		return reserve[index-RESERVE]
	return cargo[index] if index < CAPACITY else equipped[index-CAPACITY]

func acknowledge(item):
	if not item:
		return
	for i in recent.size():
		if is_same(recent[i],item):
			recent.remove_at(i)
			return

func put(index, item):
	if recent and not is_same(at(index),item):
		acknowledge(at(index))
	if index>=SUPPORT:
		supports[index-SUPPORT] = item
	elif index>=RESERVE:
		reserve[index-RESERVE] = item
	elif index<CAPACITY:
		cargo[index] = item
	else:
		equipped[index-CAPACITY] = item

func free_slot(prefer_reserve=false):
	for in_reserve in [prefer_reserve,not prefer_reserve]:
		var i = reserve.find(null) if in_reserve else cargo.find(null)
		if i>=0:
			return (RESERVE if in_reserve else 0)+i
	return -1

func deliver_rewards():
	while not pending_rewards.is_empty():
		var index = free_slot()
		if index<0:
			return
		var item = pending_rewards.pop_front()
		put(index,item)
		recent.push_front(item)

func priority(item):
	return item.slot==priority_slot

func filtered(item):
	return auto_salvage>item.tier and item.level==1 and item.xp==0 and not priority(item) and can_recycle(item) and not item.has("affix") and not Bio.alien(item)

func collect(item):
	var index = free_slot()
	if index<0:
		if item.tier==3 or item.has("chip") or item.has("bounty") or (item.tier==2 and priority(item)):
			pending_rewards.append(item)
			recovered.emit(item,true)
			return true
		scrap += price(item)
		return false
	put(index,item)
	recent.push_front(item)
	recovered.emit(item,false)
	return true

func move_item(src, dst):
	if src < 0 or dst < 0 or src >= END or dst >= END or src == dst:
		return false
	var a = at(src)
	var b = at(dst)
	if not a or (mounted(dst) and a.slot != mount_type(dst)):
		return false
	if b and mounted(src) and b.slot != mount_type(src):
		return false
	put(src,b)
	put(dst,a)
	deliver_rewards()
	return true

func protected_item(item):
	return item and item.get("locked",false)

func can_recycle(item):
	return item and not protected_item(item) and not builds.holds(item) and not item.has("chip")

func salvage(index):
	var item = at(index)
	if mounted(index) or not can_recycle(item):
		return false
	scrap += price(item)
	put(index,null)
	deliver_rewards()
	return true

func recycle(page, apply=false):
	var count = 0
	var value = 0
	for i in CAPACITY:
		var index = page*RESERVE+i
		var item = at(index)
		if item and item.tier==0 and can_recycle(item):
			count += 1
			value += price(item)
			if apply:
				put(index,null)
	if apply:
		scrap += value
		deliver_rewards()
	return [count,value]

func sort_bay(page):
	var bay = cargo if page==0 else reserve
	bay.sort_custom(func(a,b):
		if a==null or b==null:
			return a!=null
		if protected_item(a)!=protected_item(b):
			return protected_item(a)
		if a.slot!=b.slot:
			return a.slot<b.slot
		if a.tier!=b.tier:
			return a.tier>b.tier
		if a.level!=b.level:
			return a.level>b.level
		return a.model<b.model)

func locate(item):
	if not item:
		return -1
	for i in END:
		if is_same(at(i),item):
			return i
	return -1

func craft(blueprint, quality):
	var address = free_slot()
	if blueprint<0 or blueprint>=RECIPES.size() or quality not in [1,2,3] or address<0 or scrap<COST[quality]:
		return -1
	var recipe = RECIPES[blueprint]
	var item = roll(recipe[0],quality,recipe[1])
	scrap -= COST[quality]
	put(address,item)
	return address

func save_game(path):
	var file = FileAccess.open(path + ".new", FileAccess.WRITE)
	if not file:
		return false
	file.store_string(JSON.stringify({"version":7, "arcade":arcade.encode(), "priority":priority_slot,"salvage":auto_salvage, "cores":cores, "core":core, "airframe":airframe, "loadouts":builds.encode(self), "gear":equipped, "supports":supports, "reserve":reserve, "cargo":cargo, "scrap":scrap, "spores":spores, "record":record,"records":records,"maps":maps,"vaults":vaults,"badges":badges,"pending":pending_rewards}))
	file.flush()
	if file.get_error() != OK:
		return false
	file.close()
	return DirAccess.rename_absolute(path + ".new", path) == OK

func restore(path):
	if not FileAccess.file_exists(path):
		return false
	var json = JSON.new()
	if json.parse(FileAccess.get_file_as_string(path))!=OK:
		return false
	var data = json.data
	if not data is Dictionary or typeof(data.get("version")) not in [TYPE_FLOAT,TYPE_INT]:
		return false
	# JSON parses version numbers as floats. Avoid strict integer array membership.
	if data.version!=int(data.version) or data.version<1 or data.version>7:
		return false
	if data.version>=6 and not Hull.valid(data.get("airframe")):
		return false
	for field in ["scrap","record","spores"]:
		if typeof(data.get(field,0)) not in [TYPE_INT,TYPE_FLOAT] or data.get(field,0)<0:
			return false
	if not data.get("gear") is Array or not data.get("cargo") is Array or data.gear.size() != 8 or data.cargo.size() != CAPACITY:
		return false
	var pending = data.get("pending",[])
	if not pending is Array:
		return false
	var stored = data.get("reserve",[])
	if not stored is Array:
		return false
	if data.version==1:
		stored.resize(CAPACITY)
	if stored.size()!=CAPACITY:
		return false
	var extras = data.get("supports",[]) if data.version>=4 else [null,null,null]
	if not extras is Array or extras.size()!=3:
		return false
	var all_items = data.gear + extras + data.cargo + stored + pending
	for i in all_items.size():
		var item = all_items[i]
		if item == null:
			if i>=all_items.size()-pending.size():
				return false
			continue
		if not item is Dictionary or not item.get("mods") is Dictionary or not Foundry.valid(item):
			return false
		for key in ["slot","tier","model","xp","level","base"]:
			if typeof(item.get(key)) not in [TYPE_INT,TYPE_FLOAT]:
				return false
			item[key] = int(item[key])
		if i<8 and item.slot!=i:
			return false
		if i>=8 and i<11 and item.slot!=mount_type(SUPPORT+i-8):
			return false
		if item.slot not in range(SLOTS.size()) or item.tier not in range(4) or item.model not in range(NAMES[item.slot].size()) or item.level < 1 or item.level > MAX_LEVEL:
			return false
		if item.base<1 or item.xp<0 or item.get("locked",false) is not bool:
			return false
		if item.has("bellwire") and item.xp>=maxi(1,need(item)):
			return false
		if not Relics.valid(item) or not Bio.valid(item) or not Signature.valid(item) or not Affix.valid(item) or not Mastery.valid(item) or not Wanted.valid(item) or not Freight.valid(item):
			return false
		if item.has("relic"):
			item.relic = int(item.relic)
		if item.has("chip"):
			if typeof(item.chip) not in [TYPE_INT,TYPE_FLOAT] or item.chip!=int(item.chip) or int(item.chip) not in range(4) or item.level<4:
				return false
			item.chip = int(item.chip)
		for key in item.mods:
			if not key.is_valid_int() or int(key) not in range(8) or typeof(item.mods[key]) not in [TYPE_FLOAT,TYPE_INT]:
				return false
			item.mods[key] = int(item.mods[key])
		if not Tune.valid(item):
			return false
	var unlocked = data.get("cores",[false,false,false,false,false,false])
	if not unlocked is Array or unlocked.size()!=Core.NAMES.size() or not unlocked.all(func(v): return v is bool):
		return false
	var computer = data.get("core",-1)
	if not Core.valid(computer,unlocked):
		return false
	var decoded = Loadouts.new()
	if data.version>=5 and not decoded.decode(self,data.cargo+data.gear+stored+extras,data.get("loadouts"),unlocked):
		return false
	var case_file = Rogue.decode(data.get("arcade",{}))
	if case_file==null:
		return false
	arcade = case_file
	cores = unlocked
	core = int(computer)
	builds = decoded
	airframe = int(data.airframe) if data.version>=6 else 0
	var requested = data.get("priority",-1)
	var salvage_rule = data.get("salvage",0)
	priority_slot = int(requested) if typeof(requested) in [TYPE_FLOAT,TYPE_INT] and requested==int(requested) and requested>=0 and requested<SLOTS.size() else -1
	auto_salvage = int(salvage_rule) if typeof(salvage_rule) in [TYPE_FLOAT,TYPE_INT] and salvage_rule==int(salvage_rule) and salvage_rule in [1,2,1.0,2.0] else 0
	pending_rewards = pending
	equipped = data.gear
	supports = extras
	if data.version<4:
		support_kit()
	cargo = data.cargo
	reserve = stored
	recent.clear()
	deliver_rewards()
	scrap = int(data.get("scrap",0))
	spores = int(data.get("spores",0))
	record = int(data.get("record",0))
	var discoveries = data.get("maps",[])
	var gates = data.get("vaults",[])
	for i in 3:
		maps[i] = discoveries is Array and discoveries.size()>i and discoveries[i] is bool and discoveries[i]
		vaults[i] = maps[i] and gates is Array and gates.size()>i and gates[i] is bool and gates[i]
	var medals = data.get("badges",[])
	for i in 3:
		badges[i] = 0
		if medals is Array and medals.size()>i and typeof(medals[i]) in [TYPE_INT,TYPE_FLOAT]:
			badges[i] = clampi(int(medals[i]),0,3)
	records.clear()
	var results = data.get("records",{})
	if results is Dictionary:
		for route in results:
			var row = results[route]
			if row is Dictionary and typeof(row.get("score")) in [TYPE_INT,TYPE_FLOAT] and typeof(row.get("wins")) in [TYPE_INT,TYPE_FLOAT]:
				records[route] = {"score":maxi(0,int(row.score)), "wins":maxi(0,int(row.wins))}
	return true
