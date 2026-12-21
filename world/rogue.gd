extends RefCounted

# One record per pilot. Combat rewards, discoveries and casualties are committed
# in the same atomic write as the parts in the two bays.
const ROSTER = [
	["Rook Vale", "Interceptor", 70, 160, "A quick twin cannon covers your flank."],
	["Kit Arden", "Field medic", 100, 130, "Repairs 4 hull every six seconds in combat."],
	["Nox Sato", "Gunner", 135, 220, "Slow, heavy volleys cut through a pack."]
]
const BRIEF = [
	"The Ministry says you fired on the Lantern convoy. You were flying rescue.",
	"You deserted when they ordered you to sign a confession.",
	"Two derelict freighters carry the originals. Beat their patrols to the logs,",
	"then take the evidence to the transmitter at High Court."
]
const FILES = [
	["The forged order", "Cinder Maru", "Your call sign was spliced into the order after the convoy burned."],
	["The survivor list", "Blue Mercy", "The Ministry paid to move witnesses it had already declared dead."],
	["The open channel", "High Court", "Every ship in the Republic hears the uncut order. Your warrant falls."]
]
const WITNESSES = {
	2:["Dockhand Sol", "I watched them load a second recorder onto the Maru.", "Same serial number. Different orders. I kept the shipping tag."],
	3:["Nurse Elian", "I treated the survivors. Then a Ministry team came for the charts.", "They left my patients in a locked ward. You got here in time."],
	5:["Clerk Lin", "I filed the warrant against you two days before the attack.", "The signature belongs to Voss. I'll say it under oath."]
}
const OPENING = 160
const Tide = preload("res://world/tide.gd")
const Ash = preload("res://world/ash.gd")
const PRICE = [75,60,50,75,65,65,60,40,55,55]
const BET = 55
var started = false
var cycle = 0
var visited = 1
var taken = {}
var gates = preload("res://world/stargates.gd").new()
var lantern = preload("res://world/lantern_log.gd").new()
var service = preload("res://world/service_record.gd").new()
var fallen = 0
var escort = -1
var berthed = false
var wins = 0

func encode():
	return {"started":started,"cycle":cycle,"visited":visited,"taken":taken.keys(),
		"gates":gates.encode(),"lantern":lantern.encode(),"fallen":fallen,
		"escort":escort,"berthed":berthed,"wins":wins,"service":service.encode()}

static func decode(raw):
	if not raw is Dictionary:
		return null
	var state = new()
	if not state.gates.decode(raw.get("gates",{})):
		return null
	if not state.lantern.decode(raw.get("lantern",{})):
		return null
	for key in ["started","berthed"]:
		if raw.get(key,false) is not bool:
			return null
		state.set(key,raw.get(key,false))
	for key in ["cycle","visited","fallen","escort","wins"]:
		var v = raw.get(key,state.get(key))
		if typeof(v) not in [TYPE_INT,TYPE_FLOAT] or v!=int(v):
			return null
		state.set(key,int(v))
	if state.escort < -1 or state.escort>=ROSTER.size() or state.fallen<0 or state.fallen>=1<<ROSTER.size():
		return null
	if state.escort>=0 and state.lost(state.escort):
		return null
	if not state.service.decode(raw.get("service",{}),state.fallen,Ash.ZONE):
		return null
	if state.cycle<0 or state.cycle>99999 or state.wins<0 or state.visited<1 or state.visited>=(1<<(Ash.ZONE+1)):
		return null
	if raw.get("taken",[]) is not Array:
		return null
	for id in raw.get("taken",[]):
		if id is not String:
			return null
		state.taken[id] = true
	return state

func enter(gear):
	if not started:
		started = true
		gear.scrap += OPENING

func seen(area):
	return (visited & (1<<area))!=0

func lost(i):
	return (fallen & (1<<i))!=0

func enlisted():
	return escort>=0 and not berthed

func hire(gear,i):
	if i<0 or i>=ROSTER.size() or lost(i):
		return false
	if escort==i:
		berthed = not berthed
		return true
	if escort>=0 or gear.scrap<ROSTER[i][2]:
		return false
	gear.scrap -= ROSTER[i][2]
	escort = i
	berthed = false
	return true

func casualty(area=0):
	if not enlisted():
		return
	service.loss[escort] = clampi(area,0,Ash.ZONE)
	fallen |= 1<<escort
	escort = -1
	berthed = false

func evidence(i):
	return taken.has("%d/boss"%[2,3,5][i])

func witnesses():
	var count = 0
	for area in WITNESSES:
		if taken.has("%d/witness"%area):
			count += 1
	return count

func unlocked(area):
	match area:
		Tide.ZONE: return Tide.available(self)
		Ash.ZONE: return Ash.available(self)
		4: return evidence(0) and evidence(1)
		5: return unlocked(4) and taken.has("4/officer")
	return true

func next_case():
	if not evidence(2) or cycle>=99999:
		return false
	cycle += 1
	visited = 1
	taken.clear()
	return true

func parts_level():
	return mini(8,1+cycle+int(evidence(0))+int(evidence(1)))

func price(slot,gamble):
	return (BET if gamble else PRICE[slot])+5*(parts_level()-1)

# The shop lists the exact part for sale. Only the broker rolls random models
# and affixes. Neither vendor can spend scrap when both bays are full.
func stock(gear,slot):
	var model = (slot+cycle+1)%gear.NAMES[slot].size()
	var bonus = (slot+3)%8
	var changes = {}
	changes[str(bonus)] = maxi(1,roundi(gear.POWER[bonus]*.35))
	return {"slot":slot,"tier":1,"model":model,"level":parts_level(),"xp":0,
		"base":roundi(gear.POWER[slot]*1.18),"mods":changes}

func purchase(gear,slot,gamble):
	var dst = gear.free_slot()
	if slot<0 or slot>=PRICE.size() or dst<0:
		return -1
	var cost = price(slot,gamble)
	if gear.scrap<cost:
		return -1
	var item
	if gamble:
		var roll = randi_range(1,100)
		item = gear.roll(slot,0 if roll<=45 else 1 if roll<=80 else 2 if roll<=96 else 3)
		item.level = parts_level()
	else:
		item = stock(gear,slot)
	gear.scrap -= cost
	gear.put(dst,item)
	return dst
