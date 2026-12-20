extends RefCounted

# Slots point to the actual parts. Serialize their inventory addresses only at
# save time, after every swap, sort and delivery has settled.
const MOUNTS = [32,33,34,35,36,37,38,39,72,73,74]
const PRICE = 110
const BASIC = [0,4,2,7]
const AMOUNT = [1,6,2,12]
const BOOST = [1,5,3,6]
const EXTRA = [8,24,12,45]
const NAMES = ["Ember","Bastion","Storm","Vortex"]
const SPECIALS = ["Firestorm","Mirror","Thunderhead","Recovery"]
const NOTES = [
	"Fire five guided barrages over 3 seconds.",
	"Reflect nearby enemy rounds for 5 seconds.",
	"Send three waves of lightning through the fleet.",
	"Pull in drops for 8 seconds and repair 40 hull."
]
const COLOR = [Color("ff864f"),Color("46bcff"),Color("ce82ff"),Color("67ef9d")]
const IMAGE = preload("res://assets/chips.png")
var stock = [1,1,1,1]
var slots = [[],[],[]]
var frames = [0,0,0]
var cores = [-1,-1,-1]

static func icon(canvas,kind,p,diameter):
	var size = IMAGE.get_width()/2
	var box = Rect2(Vector2(kind%2,kind/2)*size+Vector2(3,3),Vector2.ONE*(size-6))
	canvas.draw_texture_rect_region(IMAGE,Rect2(p-Vector2.ONE*diameter*.5,Vector2.ONE*diameter),box)

static func counts(parts):
	var tally = [0,0,0,0]
	for part in parts:
		if part and part.has("chip"):
			tally[part.chip] += 1
	return tally

static func special(parts):
	var tally = counts(parts)
	for i in 4:
		if tally[i]>=6:
			return i
	return -1

func install(gear,index,kind):
	var part = gear.at(index)
	if not part or part.level<4 or (kind!=-1 and not gear.mounted(index)) or kind not in range(-1,4) or part.get("chip",-1)==kind:
		return false
	if kind>=0:
		if stock[kind]>0:
			stock[kind] -= 1
		elif gear.scrap>=PRICE:
			gear.scrap -= PRICE
		else:
			return false
	if part.has("chip"):
		stock[part.chip] += 1
		part.erase("chip")
	if kind>=0:
		part.chip = kind
	return true

func holds(part):
	if not part:
		return false
	for row in slots:
		for member in row:
			if is_same(member,part):
				return true
	return false

func current(gear,index):
	if slots[index].is_empty() or frames[index]!=gear.airframe or cores[index]!=gear.core:
		return false
	for i in MOUNTS.size():
		if not is_same(gear.at(MOUNTS[i]),slots[index][i]):
			return false
	return true

func assign(gear,index):
	slots[index] = gear.equipped+gear.supports
	frames[index] = gear.airframe
	cores[index] = gear.core

func addresses(gear,parts):
	var result = []
	for part in parts:
		result.append(gear.locate(part))
	return result

func encode(gear):
	var saved = []
	for row in slots:
		saved.append(addresses(gear,row))
	return {"stock":stock,"slots":saved,"frames":frames,"cores":cores}

func recall(gear,index):
	var row = slots[index]
	if row.is_empty():
		return false
	var from = addresses(gear,row)
	var space = []
	for i in gear.END:
		if not gear.mounted(i) and (not gear.at(i) or i in from):
			space.append(i)
	var displaced = []
	for i in MOUNTS:
		if gear.at(i) and i not in from:
			displaced.append(gear.at(i))
	# Validate first. A saved build with empty mounts can need extra storage.
	if displaced.size()>space.size():
		return false
	for i in from:
		if i>=0:
			gear.put(i,null)
	for i in MOUNTS.size():
		gear.put(MOUNTS[i],row[i])
	for i in displaced.size():
		gear.put(space[i],displaced[i])
	gear.airframe = frames[index]
	gear.core = cores[index]
	gear.deliver_rewards()
	return true

func decode(gear,inventory,data,access=[]):
	if not data is Dictionary or not data.get("stock") is Array or not data.get("slots") is Array:
		return false
	if data.stock.size()!=4 or data.slots.size()!=3:
		return false
	var stored = data.get("cores",[-1,-1,-1])
	if not stored is Array or stored.size()!=3:
		return false
	for i in 3:
		if not gear.Core.valid(stored[i],access if access else gear.cores):
			return false
		cores[i] = int(stored[i])
	var saved_frames = data.get("frames",[0,0,0])
	if not saved_frames is Array or saved_frames.size()!=3:
		return false
	for i in 3:
		if not gear.Hull.valid(saved_frames[i]):
			return false
		frames[i] = int(saved_frames[i])
	for i in 4:
		var amount = data.stock[i]
		if typeof(amount) not in [TYPE_INT,TYPE_FLOAT] or amount<0 or amount!=int(amount):
			return false
		stock[i] = int(amount)
	for i in 3:
		var row = data.slots[i]
		if not row is Array or row.size() not in [0,MOUNTS.size()]:
			return false
		var taken = []
		for j in row.size():
			var key = row[j]
			if typeof(key) not in [TYPE_INT,TYPE_FLOAT] or key!=int(key) or key< -1 or key>=gear.END:
				return false
			key = int(key)
			var part = inventory[key] if key!=-1 else null
			if key!=-1:
				if not part or part.slot!=gear.mount_type(MOUNTS[j]) or key in taken:
					return false
				taken.append(key)
			slots[i].append(part)
	return true
