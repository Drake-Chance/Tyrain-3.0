extends SceneTree

const Gear = preload("res://gear.gd")
const Record = preload("res://world/rogue.gd")
const Region = preload("res://world/rogue_map.gd")
const Challenge = preload("res://world/difficulty.gd")
const Commanders = preload("res://world/commanders.gd")

# Use the real launch, combat, completion and reward code. Never touch a pilot
# save, the sound server or a user's settings during the flight matrix.
class Flight extends "res://flight.gd":
	func _init():
		gear.initial(false)
		controls = preload("res://ui/controls.gd").new()
		add_child(controls)
		muted = true

	func set_music():
		pass

	func persist():
		pass

var checks = 0
var failures = 0

func check(ok,description):
	checks += 1
	if not ok:
		failures += 1
		push_error(description)

func _initialize():
	seed(1871)
	geography()
	main_paths()
	sight()
	ferry_first()
	hidden_routes()
	prerequisites()
	flights()
	print("Stargates    %d checks    %d failures"%[checks,failures])
	quit(int(failures>0))

func geography():
	var state = Record.new()
	var sites = state.gates.catalog()
	var map = Region.new()
	var ids = {}
	for site in sites:
		check(not ids.has(site.id),"Unique address "+site.id)
		ids[site.id] = true
		check(site.area!=Region.PORT and site.kind=="stargate" and site.to==-1,"In flight space "+site.id)
		check(site.brief!="" and site.reward!="" and site.title!="" and site.location!="","Briefing for "+site.id)
		check(site.objective!="" and site.duration!="","Commitment and target for "+site.id)
		for other in sites:
			if site.area==other.area and site.id!=other.id:
				check(site.pos.distance_to(other.pos)>=260,"Separate ports "+site.id+" and "+other.id)
		for parity in 2:
			state.cycle = parity
			state.taken.clear()
			map.build(site.area,state)
			for existing in map.sites:
				check(site.pos.distance_to(existing.pos)>=260,"Space near "+existing.id+" and "+site.id)
			check(map.passable(site.pos,Region.RADIUS),"Clear approach "+site.id)
			var start = Region.START[site.area]
			var path = map.route(start,site.pos)
			check(path.is_empty()==(site.id=="gauntlet"),"Only Gauntlet is behind a security door "+site.id)
			state.taken[map.officer()] = true
			map.layout()
			path = map.route(start,site.pos)
			check(not path.is_empty() and path.back()==site.pos,"Accessible "+site.id)
			for pos in path:
				check(map.clear_ray(start,pos,21),"Autopilot route "+site.id)
				start = pos
	check(ids.size()==21,"Exactly 21 physical gates")

# A pilot following the case without completing optional flights still passes
# an open gate in each region, on both layouts of the freighter bulkheads.
func main_paths():
	for cycle in 2:
		for area in range(Region.DRIFT,Region.COURT+1):
			var gear = Gear.new()
			var state = gear.arcade
			state.cycle = cycle
			var map = Region.new()
			map.build(area,state)
			var pos = Region.START[area]
			var goals = [Region.LOCKS[area],Vector2(1600,0)]
			if area==Region.DRIFT:
				goals = [map.sites.filter(func(s): return s.to==Region.CINDER).front().pos]
			state.gates.scan(map,pos,gear)
			for goal in goals:
				for corner in map.route(pos,goal):
					while pos!=corner:
						pos = pos.move_toward(corner,36)
						state.gates.scan(map,pos,gear)
				state.taken[map.officer()] = true
				map.layout()
			var playable = state.gates.found(area).any(func(s): return state.gates.requirement(gear,s)=="")
			check(playable,"Natural approach passes an open gate in "+Region.NAMES[area]+" on warrant "+str(cycle))

func sight():
	var gear = Gear.new()
	var state = gear.arcade
	var gates = state.gates
	var map = Region.new()
	map.build(Region.DRIFT,state)
	var start = Region.START[Region.DRIFT]
	var first = gates.scan(map,start,gear)
	check(first.size()==1 and first[0].id=="0","Only the Rift calls on first arrival")
	var count = map.sites.size()
	first[0].locked = true
	check(not gates.get_site("0").locked,"Map markers do not mutate flight definitions")
	check(gates.scan(map,start).is_empty() and map.sites.size()==count,"No duplicate contact")
	check(map.closest(first[0].pos)==first[0],"The gate participates in normal interaction")
	check(gates.found().size()==1 and gates.found(Region.CINDER).is_empty(),"Discovery count by region")
	var rift = gates.get_site("0")
	check(gates.signals(map,start).is_empty(),"Known sites have no proxy signals")
	map.build(Region.CINDER,state)
	var ember = gates.get_site("1")
	var behind_wall = Vector2(-1025,365)
	check(map.passable(behind_wall,21) and behind_wall.distance_to(ember.pos)<gates.SIGHT,"Test position near a closed wall")
	check(gates.scan(map,behind_wall,gear).is_empty() and not gates.known("1"),"No sight through a bulkhead")
	check(not gates.signals(map,behind_wall).has(ember.pos),"No signal through a bulkhead")
	check(gates.signals(map,ember.pos+Vector2.UP*500).has(ember.pos),"Transmits in open corridors")
	check(not gates.signals(map,ember.pos+Vector2.UP*660).has(ember.pos),"Distant signals stay hidden")
	gates.scan(map,ember.pos+Vector2.UP*(gates.SIGHT+1))
	check(not gates.known("1"),"Too far to chart a signal")
	gates.scan(map,ember.pos+Vector2.UP*gates.SIGHT)
	check(gates.known("1"),"Exact chart radius")
	var save = JSON.parse_string(JSON.stringify(state.encode()))
	state = Record.decode(save)
	check(state!=null and state.gates.known("0") and state.gates.known("1"),"Save restores charted contacts")
	save.gates.clear()
	check(state.gates.known("0"),"No save alias")
	state.taken["5/boss"] = true
	check(state.next_case() and state.gates.known("0"),"New warrant retains contacts")
	map.build(Region.DRIFT,state)
	check(state.gates.scan(map,Vector2(0,-740)).is_empty(),"No repeat notification after travel")
	check(map.closest(rift.pos).id==rift.id,"Known gate is on the chart from across the zone")
	check(Record.decode({}).gates.found().is_empty(),"Older save with no stargates")
	var retired = Record.decode({"gates":{"retired":true,"0":false}})
	check(retired.gates.known("0") and retired.gates.found().size()==1,"Ignore retired locations without losing the pilot")
	for invalid in [null,[],{7:true},{"0":0}]:
		check(Record.decode({"gates":invalid})==null,"Reject invalid chart data")
	check(Record.new().gates.found().is_empty(),"New pilots have no inherited discoveries")

func shoot_dish(game):
	for sec in 40:
		game.field.position_planes(sec)
		for target in game.field.targets:
			if target.kind=="relay":
				game.field.strike(game,target,999)

func ferry_first():
	var game = Flight.new()
	var gear = game.gear
	var map = Region.new()
	var gates = gear.arcade.gates
	var ferry = gates.get_site("story-0")
	var secret = gates.get_site("secret-0")
	map.build(ferry.area,gear.arcade)
	gates.scan(map,ferry.pos,gear)
	check(not gates.known("0") and gates.prepare(game,ferry),"A different approach can reach the ferry first")
	game.launch()
	shoot_dish(game)
	game.finish(false)
	var lead = gates.trail(gear,ferry,game.field.discovered)
	check(lead.contains(secret.location) and lead.contains(secret.title),"Follow the dish despite a failed rescue")
	gates.scan(map,secret.pos,gear)
	check(gates.prepare(game,secret),"Ferry chart opens a route before the blockade")
	game.free()

func hidden_routes():
	var game = Flight.new()
	var gear = game.gear
	var map = Region.new()
	var gates = gear.arcade.gates
	for i in 3:
		var sector = gates.get_site(str(i))
		var secret = gates.get_site("secret-"+str(i))
		var vault = gates.get_site("vault-"+str(i))
		map.build(sector.area,gear.arcade)
		for hidden in [secret,vault]:
			gates.scan(map,hidden.pos,gear)
			check(not gates.known(hidden.id) and not gates.signals(map,hidden.pos).has(hidden.pos),"Hidden until first attempt "+hidden.id)
		check(not gates.prepare(game,sector),"No launch before sighting "+sector.id)
		gates.scan(map,sector.pos,gear)
		check(gates.prepare(game,sector),"Sector available "+sector.id)
		# The gate departure is saved before crossing. An interrupted flight
		# should leave a discoverable trace without granting a key or a win.
		var recovered = Record.decode(JSON.parse_string(JSON.stringify(gear.arcade.encode())))
		var restored_map = Region.new()
		restored_map.build(sector.area,recovered)
		var trace = recovered.gates.scan(restored_map,secret.pos)
		check(trace.size()==1 and trace[0].id==secret.id,"Trace survives interrupted crossing "+secret.id)
		check(not recovered.gates.prepare(game,secret),"Interruption grants no key "+secret.id)
		game.launch()
		game.finish(false)
		gates.scan(map,secret.pos,gear)
		check(gates.known(secret.id) and not gates.prepare(game,secret),"Trace visible but missing key "+secret.id)
		check(gates.requirement(gear,secret).contains(sector.title),"First key hint "+secret.id)

		# Blowing up the actual dish grants the chart even if the pilot loses.
		gates.prepare(game,sector)
		game.launch()
		shoot_dish(game)
		game.finish(false)
		check(gear.maps[i] and gates.trail(gear,sector).contains(secret.location),"Follow dish trace "+sector.id)
		check(gates.prepare(game,secret),"Unlock without sector win "+secret.id)
		game.launch()
		game.finish(false)
		gates.scan(map,vault.pos,gear)
		check(gates.known(vault.id) and not gates.prepare(game,vault),"Missing vault key "+vault.id)
		check(gates.requirement(gear,vault).contains(secret.title),"Second key hint "+vault.id)

		# Destroy all six marked objects and pass through the moving ring.
		gates.prepare(game,secret)
		game.launch()
		for sec in 78:
			game.field.position_planes(sec)
			for target in game.field.targets:
				if target.objective and target.hp>0:
					game.field.strike(game,target,999)
		check(game.field.progress==6 and game.vault.life>0,"Six targets open the ring "+vault.id)
		game.pilot = game.vault.gate
		game.vault.claim(game,1.0/60)
		game.finish(false)
		check(gear.vaults[i] and gates.trail(gear,secret).contains(vault.location),"Follow ring trace "+vault.id)
		check(gates.prepare(game,vault),"Vault key survives defeat "+vault.id)
		gates.reset(game)
		check(game.vault.pending==-1 and not game.flying,"Cancel pending flight "+vault.id)
	game.free()

func prerequisites():
	var game = Flight.new()
	var gear = game.gear
	var gates = gear.arcade.gates
	var map = Region.new()
	check(not gates.prepare(game,{}) and not gates.prepare(game,null),"Unknown contact cannot launch")
	var story = gates.get_site("story-2")
	map.build(story.area,gear.arcade)
	gates.scan(map,story.pos,gear)
	check(not gates.prepare(game,story) and gates.requirement(gear,story).contains("Lifeboats"),"Trace the first missed rescue")
	gear.records["ace-story-0"] = {"wins":1}
	check(not gates.prepare(game,story) and gates.requirement(gear,story).contains("firebreak"),"Trace the next rescue")
	gear.records["cadet-story-1"] = {"wins":1}
	check(gates.prepare(game,story) and game.pending_story,"Chapter wins across difficulties")
	var yard = gates.get_site("frontier-3")
	map.build(yard.area,gear.arcade)
	gates.scan(map,yard.pos,gear)
	check(not gates.prepare(game,yard) and gates.requirement(gear,yard).contains("Iona"),"Find the first planet")
	gear.records["frontier-0"] = {"wins":1}
	check(not gates.prepare(game,yard) and gates.requirement(gear,yard).contains("Nacre"),"Both branches shown")
	gear.records["veteran-frontier-2"] = {"wins":1}
	check(gates.prepare(game,yard) and game.frontier.pending==3 and not game.pending_story,"Either planet unlocks Sundown and cancels previous order")
	var hive = gates.get_site("hive")
	map.build(hive.area,gear.arcade)
	gates.scan(map,hive.pos,gear)
	check(not gates.prepare(game,hive,0,10),"Reject unknown biomass sample")
	check(gates.prepare(game,hive,0,9) and game.hive.sample==9 and game.frontier.pending==-1,"Choose last living part")
	gates.reset(game)
	check(not game.hive.pending and not game.pending_story and game.frontier.pending==-1,"No pending order after departure")
	gear.records["hive"] = {"wins":1}
	check(gates.trail(gear,hive).contains("Pryce"),"Tell the pilot who controls the bridge")
	gear.arcade.taken[map.officer()] = true
	check(gates.trail(gear,hive).contains("Gauntlet"),"Lead through the unsealed bridge")
	game.free()

func flights():
	var game = Flight.new()
	var gear = game.gear
	var gates = gear.arcade.gates
	var map = Region.new()
	gear.maps.fill(true)
	gear.vaults.fill(true)
	var ids = {}
	for site in gates.catalog():
		map.build(site.area,gear.arcade)
		gates.scan(map,site.pos,gear)
		check(gates.known(site.id),"Site unlocked by chart even before visiting prerequisite "+site.id)
		check(gates.trail(gear,site)!="","Local clue "+site.id)
		var sector = site.route=="sector"
		if sector:
			check(not gates.prepare(game,site,6),"Reject unknown Overrun rank")
		for rank in Commanders.LEVELS.size() if sector else 1:
			var id = site.id if rank==0 else Commanders.record(site.sector,rank)
			check(not gates.clear(gear,site,rank),"No inherited win "+id)
			for level in Challenge.NAMES.size():
				var record = Challenge.record(id,level)
				var sample = level*3
				game.options.values.difficulty = level
				check(gates.prepare(game,site,rank,sample) and not game.flying,"Prepared without starting "+record)
				game.launch()
				game.step(1.0/60)
				check(game.record_id()==record and game.flying and game.elapsed>0,"Actual first combat tick "+record)
				gates.reset(game)
				check(game.record_id()==record,"Neutralizing pending orders preserves the current record "+record)
				game.finish(true)
				check(gear.records.get(record,{}).get("wins",0)==1 and gates.clear(gear,site,rank),"Win credited "+record)
				if site.route in ["hive","gauntlet"]:
					check(game.prize.slot==sample,"Chosen prize delivered "+record)
				else:
					check(site.reward.contains(gear.title(game.prize)),"Promised reward "+record)
				ids[record] = true
	check(ids.size()==36*4 and gear.records.size()==ids.size(),"All 36 routes on all four difficulties")
	game.free()
