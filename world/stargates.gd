extends RefCounted

# Every location uses the same id as its flight record before the difficulty
# prefix. Wins and map keys survive a new warrant and a new layout.
const Region = preload("res://world/rogue_map.gd")
const Routes = preload("res://routes.gd")
const Story = preload("res://world/campaign.gd")
const Frontier = preload("res://world/frontier.gd")
const Field = preload("res://world/field.gd")
const Vault = preload("res://world/vault.gd")
const Hunt = preload("res://world/siege.gd")
const Gauntlet = preload("res://world/gauntlet.gd")
const Challenge = preload("res://world/difficulty.gd")
const Commanders = preload("res://world/commanders.gd")
const Relics = preload("res://world/relics.gd")
const Bio = preload("res://world/biology.gd")
const Affix = preload("res://world/affixes.gd")
const SIGHT = 370.0
const SIGNAL = 620.0
const TITLES = {
	"sector":Routes.NAMES, "story":Story.TITLES, "frontier":Frontier.NAMES,
	"secret":Field.NAMES, "vault":Vault.NAMES, "hunt":Hunt.NAMES,
	"hive":["The Hive"], "gauntlet":["Gauntlet"]
}

var _sites = {}
var _zones = {}
# Absence means unknown. False means sighted. True means flown at least once.
var _charted = {}
var _maps = [false,false,false]
var _vaults = [false,false,false]

func _init():
	var zone = Region.DRIFT
	_add(zone,Vector2(0,383),"south","sector",0,"Lantern survivors are calling. Break the Warden's blockade.")
	_add(zone,Vector2(765,65),"east","story",0,"Rescue the lifeboats and cover Jade's ferry.")
	_add(zone,Vector2(1620,15),"far east","frontier",0,"A distress call under the ice. Break the mines.")
	_add(zone,Vector2(-785,55),"west","secret",0,"The Ministry is tapping every rescue frequency.")
	_add(zone,Vector2(-1620,15),"far west","vault",0,"Break the tide seals and sink the Abyssal crab.")

	zone = Region.CINDER
	_add(zone,Vector2(-800,80),"west","sector",1,"Track the ore convoy to the Furnace. Shut it down.")
	_add(zone,Vector2(-800,-645),"northwest","story",1,"Vega needs a gap in the grid. Hit the generators.")
	_add(zone,Vector2(800,-645),"northeast","frontier",1,"Cut the last ore train loose before it reaches the front.")
	_add(zone,Vector2(-720,650),"southwest","secret",1,"Someone has been diverting fuel from the Maru.")
	_add(zone,Vector2(0,645),"south","vault",1,"Dodge molten vents and hunt the Cinder drake.")

	zone = Region.MERCY
	_add(zone,Vector2(-1600,625),"southwest","sector",2,"Cross the sky bridge. Bring down the Archon.")
	_add(zone,Vector2(-800,-640),"northwest","story",2,"Sweep Choir's minefield and see the ferry home.")
	_add(zone,Vector2(800,-620),"northeast","frontier",2,"The island is mimicking your signal. Burn the bloom.")
	_add(zone,Vector2(10,70),"central","secret",2,"Ministry guns have the medical shuttles pinned down.")
	_add(zone,Vector2(0,658),"south","vault",2,"Break the seals before the Oracle lines up a shot.")

	zone = Region.REACH
	_add(zone,Vector2(-550,0),"west","frontier",3,"Cut power to the drydock. Sundown is waking up.")
	_add(zone,Vector2(-1250,-270),"northwest","hunt",0,"Slip through the crossfire. Disable the carrier engines.")
	_add(zone,Vector2(-1220,640),"southwest","hunt",1,"Dodge thermal lances and burn through the gun decks.")
	_add(zone,Vector2(1260,625),"southeast","hunt",2,"Shake the missile lock and break the command tower.")

	zone = Region.COURT
	_add(zone,Vector2(0,35),"central","hive",0,"Mutate through four chambers. Kill the Empress.")
	_add(zone,Vector2(1400,535),"southeast","gauntlet",0,"Seven flagships. One ship. Choose repairs or risk.")

func _add(area,pos,bearing,route,index,brief):
	var id = route+"-"+str(index)
	var sector = index
	var reward = ""
	var duration = ""
	var boss = ""
	var objective = ""
	match route:
		"sector":
			id = str(index)
			reward = Relics.NAMES[index]+" relic"
			duration = "3–5 min"
			boss = Routes.BOSSES[index]
			objective = "Six waves, then the "+boss
		"story":
			reward = Relics.NAMES[index]+" relic + 200 scrap"
			duration = "5–6 min"
			boss = Routes.BOSSES[index]
			var tasks = Story.TASKS[index]
			objective = Story.ORDERS[tasks[0]]+"  /  "+Story.ORDERS[tasks[1]]
		"frontier":
			id = Frontier.record(index)
			sector = Frontier.BASE[index]
			reward = Relics.NAMES[3+index]+" relic"
			duration = "3–4 min"
			boss = Frontier.BOSSES[index]
			objective = Frontier.ORDERS[index]+" and defeat "+boss
		"secret":
			reward = Relics.NAMES[7+index]+" relic + 120 scrap"
			duration = "%d sec"%Field.RAID_TIME
			objective = Field.ORDERS[index]+" and survive"
		"vault":
			reward = Affix.SPECIMENS[index]+" specimen"
			duration = "%d sec limit"%Vault.LIMIT
			boss = Vault.WARDENS[index]
			objective = "Break the seals each time the core shields itself"
		"hunt":
			reward = Bio.HYBRIDS[index]+" hybrid"
			duration = "%d sec limit"%Hunt.LIMIT
			boss = Hunt.NAMES[index]
			objective = "Destroy three engines, two guns and the bridge"
		"hive":
			id = route
			sector = 2
			reward = "Choose a living part"
			duration = "4–6 min"
			boss = "The Empress"
			objective = "Break both eyes to expose the heart"
		"gauntlet":
			id = route
			reward = "Choose a crowned living part"
			duration = "%d sec per ship"%Gauntlet.LIMIT
			boss = Frontier.BOSSES[Gauntlet.ORDER.back()]
			objective = "Defeat all seven flagships in one flight"
	var site = {"kind":"stargate","id":id,"pos":pos,"title":TITLES[route][index],"to":-1,
		"area":area,"route":route,"index":index,"sector":sector,"brief":brief,"reward":reward,
		"duration":duration,"objective":objective,"boss":boss,
		"location":bearing+" "+Region.NAMES[area],"locked":false,"completed":false}
	_sites[id] = site
	if not _zones.has(area):
		_zones[area] = []
	_zones[area].append(site)

func encode():
	return _charted.duplicate()

func decode(data):
	if data is not Dictionary:
		return false
	var restored = {}
	for id in data:
		if id is not String or data[id] is not bool:
			return false
		# Retiring one location should never invalidate a pilot's inventory.
		if _sites.has(id):
			restored[id] = data[id]
	_charted = restored
	return true

func known(id):
	return _charted.has(id)

# Map markers can acquire per-frame HUD flags. Keep the definitions pristine.
func get_site(id):
	return _sites[id].duplicate() if _sites.has(id) else null

func catalog():
	return _sites.values().duplicate(true)

func found(area=-1):
	var sites = []
	for id in _charted:
		if area<0 or _sites[id].area==area:
			sites.append(get_site(id))
	return sites

func _transmits(site):
	match site.route:
		"secret": return _maps[site.index] or _charted.get(str(site.index),false)
		"vault": return _vaults[site.index] or _charted.get("secret-"+str(site.index),false)
	return true

func _in_sight(map,pos,site,distance):
	return pos.distance_squared_to(site.pos)<=distance*distance and map.clear_ray(pos,site.pos)

# Only the first sighting sends a notification. Charted sites reappear on
# return even if the freighter's bulkheads have moved since the last visit.
func scan(map,pos,gear=null):
	if gear!=null:
		_maps = gear.maps
		_vaults = gear.vaults
	var discoveries = []
	for site in _zones.get(map.area,[]):
		var fresh = not known(site.id)
		if fresh:
			if not _transmits(site) or not _in_sight(map,pos,site,SIGHT):
				continue
			_charted[site.id] = false
		elif map.sites.any(func(s): return s.id==site.id):
			continue
		var marker = site.duplicate()
		map.sites.push_front(marker)
		if fresh:
			discoveries.append(marker)
	return discoveries

# Faint wakes are spatial clues. The radar gets no marker through a bulkhead.
func signals(map,pos):
	var points = []
	for site in _zones.get(map.area,[]):
		if not known(site.id) and _transmits(site) and _in_sight(map,pos,site,SIGNAL):
			points.append(site.pos)
	return points

func clear(gear,site,rank=0):
	var id = site.id
	if rank!=0:
		if site.route!="sector" or rank not in range(1,Commanders.LEVELS.size()):
			return false
		id = Commanders.record(site.sector,rank)
	for level in Challenge.NAMES.size():
		if gear.records.get(Challenge.record(id,level),{}).get("wins",0)>0:
			return true
	return false

func _lead(id):
	var dest = _sites[id]
	return dest.title+"    /    "+dest.location

func requirement(gear,site):
	var i = site.index
	match site.route:
		"story":
			var first = Story.unlocked(gear)
			if i>first:
				return "Clear "+_lead("story-"+str(first))
		"frontier":
			if not Frontier.unlocked(gear,i):
				if not Frontier.won(gear,0):
					return "Clear "+_lead(Frontier.record(0))
				return "Clear Red Mesa in Cinder Maru or Nacre in Blue Mercy"
		"secret","vault":
			if not gear.maps[i]:
				return "Break the gold dish in "+Routes.NAMES[i]
			if site.route=="vault" and not gear.vaults[i]:
				return "Hit all six in "+Field.NAMES[i]+" and fly through the gold ring"
	return ""

func trail(gear,site,discovered=false):
	var blocked = requirement(gear,site)
	if blocked!="":
		return blocked
	var i = site.index
	var won = clear(gear,site)
	match site.route:
		"sector":
			if not gear.maps[i]:
				return "Shoot the gold dish left of the first bridge" if i==0 else "Break the gold dish to trace a hidden signal"
			if not gear.vaults[i]:
				return "Signal traced to "+_lead("secret-"+str(i))
			if not clear(gear,_sites["vault-"+str(i)]):
				return "Gold ring leads to "+_lead("vault-"+str(i))
		"secret":
			if not gear.vaults[i]:
				return "Destroy all six targets and fly through the gold ring"
			if not clear(gear,_sites["vault-"+str(i)]):
				return "Gold ring leads to "+_lead("vault-"+str(i))
			if not won:
				return "Stay alive until extraction to secure the relic"
		"vault":
			if not won:
				return Vault.HINTS[i]
		"story":
			# The ferry can overfly the dish before the pilot ever finds the
			# corresponding blockade. The signal survives a failed rescue.
			if discovered and gear.maps[i]:
				return "Signal traced to "+_lead("secret-"+str(i))
			if not won:
				var speaker = Story.CREW[Story.SPEAKER[i]]
				return speaker+"    /    "+Story.BRIEFING[i][1 if i==0 else 2]
			var next = Story.unlocked(gear)
			if next<Story.TITLES.size():
				return "Follow the ferry to "+_lead("story-"+str(next))
			return "The ferry is safe. Oriel is ready in Ship    /    Builds."
		"frontier":
			if not won:
				var chip = gear.builds.NAMES[Frontier.PAYOUT[i]]
				return "Bonus at %d targets    /    %s chip and 150 scrap"%[Frontier.GOAL[i],chip]
			if not Frontier.unlocked(gear,3):
				return "Look for Red Mesa in Cinder Maru or Nacre in Blue Mercy"
			if not Frontier.won(gear,3):
				if not gear.arcade.unlocked(Region.REACH):
					return "Both flight logs open the path to the Boneyard"
				return "Trace the fleet to "+_lead(Frontier.record(3))
			return "Oriel is ready in Ship    /    Builds"
		"hunt":
			if not won:
				return Hunt.HINTS[i]
		"hive":
			if not won:
				return "Crack gold cocoons for spores. Break both eyes."
		"gauntlet":
			if not won:
				return "Repairs restore 35% hull. Risks strengthen the prize."
	return _next_signal(gear,site) if won else site.objective

# Give the pilot one useful bearing after closing a branch. The main case
# remains playable even if the pilot leaves every side signal unanswered.
func _next_signal(gear,site):
	var state = gear.arcade
	for other in _zones[site.area]:
		if site.id==other.id or requirement(gear,other)!="" or clear(gear,other):
			continue
		if other.route=="gauntlet" and not state.taken.has("%d/officer"%Region.COURT):
			return "Defeat Colonel Pryce to reach the last gate"
		return "Signal traced to "+_lead(other.id)
	if state.evidence(2):
		return "Take a new warrant at Breakwater"
	if not state.unlocked(Region.REACH):
		var target = Region.CINDER if not state.evidence(0) else Region.MERCY
		if site.area==Region.MERCY and not state.evidence(1):
			target = Region.MERCY
		return "Recover the flight log aboard "+Region.NAMES[target]
	if not state.unlocked(Region.COURT):
		return "Defeat Marshal Pell to breach High Court"
	return "Reach the transmitter at High Court and stop Voss"

# Pending orders are one-shot and independent of the flight still being
# debriefed. Clearing them must leave active modules and record ids intact.
func reset(game):
	game.vault.pending = -1
	game.siege.pending = -1
	game.frontier.pending = -1
	game.command.pending = 0
	game.hive.pending = false
	game.gauntlet.pending = false
	game.pending_story = false
	game.pending_secret = false

func prepare(game,site,rank=0,sample=0):
	if site is not Dictionary or not known(site.get("id","")):
		return false
	var dest = _sites[site.id]
	if requirement(game.gear,dest)!="":
		return false
	if dest.route=="sector" and rank not in range(Commanders.LEVELS.size()):
		return false
	if dest.route in ["hive","gauntlet"] and sample not in range(Bio.NAMES.size()):
		return false
	reset(game)
	game.sector = dest.sector
	match dest.route:
		"sector": game.command.pending = rank
		"story": game.pending_story = true
		"frontier": game.frontier.pending = dest.index
		"secret": game.pending_secret = true
		"vault": game.vault.pending = dest.index
		"hunt": game.siege.pending = dest.index
		"hive":
			game.hive.pending = true
			game.hive.sample = sample
		"gauntlet":
			game.gauntlet.pending = true
			game.gauntlet.sample = sample
	_charted[dest.id] = true
	return true
