extends RefCounted

const SLOTS = ["Main gun", "Missiles", "Targeting", "Reactor", "Shield", "Hull", "Thrusters", "Collector"]
const NAMES = [
	["Pulse cannon", "Twin lance", "Scattergun"],
	["Wasp rack", "Talon pod", "Hornet bay"],
	["Iris sensor", "Eagle eye", "Echo array"],
	["Ion core", "Flux cell", "Nova core"],
	["Arc barrier", "Aegis field", "Halo shield"],
	["Alloy plate", "Titan shell", "Carbon weave"],
	["Vector jets", "Warp drive", "Helix drive"],
	["Salvage rig", "Void magnet", "Tractor coil"]
]
const RARITY = ["Common", "Rare", "Epic", "Legendary"]
const COLORS = ["b4c5d5", "51b9ff", "c288ff", "ffb446"]
const STATS = ["Damage", "Missile power", "Crit chance", "Fire rate", "Shield", "Hull", "Speed", "Pickup range"]
const UNITS = ["", "", "%", "%", "", "", "", ""]
const BASE = [7, 0, 3, 0, 0, 80, 325, 72]
const POWER = [9, 18, 9, 15, 40, 40, 55, 100]
const PERKS = ["Extra side shots", "Double salvo", "Triple crit damage", "Kills restore 5 shield",
	"Faster shield regen", "Kills repair 2 hull", "Half dash cooldown", "Double kill scrap"]
const MAX_LEVEL = 10
const CAPACITY = 32
var equipped = []
var cargo = []
var scrap = 0
var record = 0
var records = {}
var maps = [false,false,false]
var pending_rewards = []

func roll(slot = -1, quality = -1, model = -1):
	if slot == -1:
		slot = randi_range(0, 7)
	if quality == -1:
		var chance = randf()
		quality = 3 if chance < 0.045 else 2 if chance < 0.2 else 1 if chance < 0.55 else 0
	if model == -1:
		model = randi_range(0, 2)
	var mods = {}
	var pool = range(8)
	pool.erase(slot)
	pool.shuffle()
	for i in mini(2,quality):
		var stat = pool[i]
		mods[str(stat)] = maxi(1, roundi(POWER[stat] * randf_range(0.18, 0.42)))
	return {"slot":slot, "tier":quality, "model":model, "level":1, "xp":0,
		"base":roundi(POWER[slot] * (1 + quality * 0.16) * randf_range(0.95, 1.1)), "mods":mods}

func initial():
	cargo.resize(CAPACITY)
	for i in 8:
		equipped.append(roll(i, [1,0,1,2,1,0,1,0][i], 0))
	var kinds = [0,4,6,3,2,1,7,5, 1,0,5,4,3,6]
	for i in kinds.size():
		cargo[i] = roll(kinds[i], [2,1,0,3,1,2,0,1,0,1,2,0,1,1][i], 1 if i < 8 else 2)

func title(item):
	return NAMES[item.slot][item.model]

func need(item):
	return 40 + 20 * item.level

func power(item):
	return item.base + (item.level - 1) * maxi(1, roundi(POWER[item.slot] * 0.12))

func bonuses(item):
	var result = [0,0,0,0,0,0,0,0]
	if item:
		result[item.slot] = power(item)
		for key in item.mods:
			result[int(key)] += item.mods[key]
	return result

func legendary(slot):
	return equipped[slot] != null and equipped[slot].tier == 3

func stats():
	var result = BASE.duplicate()
	for item in equipped:
		var values = bonuses(item)
		for i in 8:
			result[i] += values[i]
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
	for item in equipped:
		if item and add_xp(item, amount) > 0:
			count += 1
	return count

func price(item):
	return (item.tier + 1) * 12 + (item.level - 1) * 5

func upgrade_cost(item):
	return item.level * 30

func upgrade(item):
	if item.level >= MAX_LEVEL or scrap < upgrade_cost(item):
		return false
	scrap -= upgrade_cost(item)
	add_xp(item, need(item) - item.xp)
	return true

func deliver_rewards():
	while not pending_rewards.is_empty():
		var index = cargo.find(null)
		if index < 0:
			return
		cargo[index] = pending_rewards.pop_front()

func collect(item):
	var index = cargo.find(null)
	if index < 0:
		if item.tier==3:
			pending_rewards.append(item)
			return true
		scrap += price(item)
		return false
	cargo[index] = item
	return true

# Addresses 0..31 are cargo, 32..39 are mounts. Validate both ends before changing either.
func at(index):
	return cargo[index] if index < CAPACITY else equipped[index - CAPACITY]

func put(index, item):
	if index < CAPACITY:
		cargo[index] = item
	else:
		equipped[index - CAPACITY] = item

func move_item(src, dst):
	if src < 0 or dst < 0 or src >= CAPACITY + 8 or dst >= CAPACITY + 8 or src == dst:
		return false
	var a = at(src)
	var b = at(dst)
	if not a or (dst >= CAPACITY and a.slot != dst - CAPACITY):
		return false
	if b and src >= CAPACITY and b.slot != src - CAPACITY:
		return false
	put(src, b)
	put(dst, a)
	deliver_rewards()
	return true

func salvage(index):
	if index < 0 or index >= CAPACITY or not cargo[index]:
		return false
	scrap += price(cargo[index])
	cargo[index] = null
	deliver_rewards()
	return true

func save_game(path):
	var file = FileAccess.open(path + ".new", FileAccess.WRITE)
	if not file:
		return false
	file.store_string(JSON.stringify({"version":1, "gear":equipped, "cargo":cargo, "scrap":scrap, "record":record,"records":records,"maps":maps,"pending":pending_rewards}))
	file.flush()
	if file.get_error() != OK:
		return false
	file.close()
	return DirAccess.rename_absolute(path + ".new", path) == OK

func restore(path):
	if not FileAccess.file_exists(path):
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or data.get("version") != 1:
		return false
	if not data.get("gear") is Array or not data.get("cargo") is Array or data.gear.size() != 8 or data.cargo.size() != CAPACITY:
		return false
	var pending = data.get("pending",[])
	if not pending is Array:
		return false
	var all_items = data.gear + data.cargo + pending
	for i in all_items.size():
		var item = all_items[i]
		if item == null:
			continue
		if not item is Dictionary or not item.get("mods") is Dictionary:
			return false
		for key in ["slot","tier","model","xp","level","base"]:
			if typeof(item.get(key)) not in [TYPE_INT,TYPE_FLOAT]:
				return false
			item[key] = int(item[key])
		if item.slot not in range(8) or (i < 8 and item.slot != i) or item.tier not in range(4) or item.model not in range(3) or item.level < 1 or item.level > MAX_LEVEL:
			return false
		for key in item.mods:
			if not key.is_valid_int() or int(key) not in range(8) or typeof(item.mods[key]) not in [TYPE_FLOAT,TYPE_INT]:
				return false
			item.mods[key] = int(item.mods[key])
	pending_rewards = pending
	equipped = data.gear
	cargo = data.cargo
	deliver_rewards()
	scrap = int(data.get("scrap",0))
	record = int(data.get("record",0))
	var discoveries = data.get("maps",[])
	for i in 3:
		maps[i] = discoveries is Array and discoveries.size()>i and discoveries[i] is bool and discoveries[i]
	records.clear()
	var results = data.get("records",{})
	if results is Dictionary:
		for route in results:
			var row = results[route]
			if row is Dictionary and typeof(row.get("score")) in [TYPE_INT,TYPE_FLOAT] and typeof(row.get("wins")) in [TYPE_INT,TYPE_FLOAT]:
				records[route] = {"score":maxi(0,int(row.score)), "wins":maxi(0,int(row.wins))}
	return true
