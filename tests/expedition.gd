extends "res://tests/arcade.gd"

# Drive the real input boundary and clock for a fresh game and a complete
# round trip. Only the isolated route matrix below grants mission keys.
func tap(code):
	press(code)
	press(code,false)

func pad(id):
	var event = InputEventJoypadButton.new()
	event.button_index = id
	event.device = 0
	for value in [true,false]:
		event.pressed = value
		game._input(event)

func test():
	seed(727)
	growth()
	seed(727)
	path = "user://gate-trip-%d.json"%Time.get_ticks_usec()
	boot()
	check(game.gear.cargo.count(null)==31 and game.gear.cargo[0].model==1,"One optional Twin lance in a fresh hold")
	check(game.SAVE=="user://explore-v1.json" and not game.gear.arcade.started,"Separate pilot save")
	tap(KEY_ENTER)
	check(panel.panel=="intro" and mode.visible,"Explore is the starting mode")
	tap(KEY_ENTER)
	check(run.map.area==0 and game.gear.scrap==160,"Advance and safe harbor")
	hangar()
	tap(KEY_4)
	tap(KEY_ENTER)
	tap(KEY_ESCAPE)
	tap(KEY_ENTER)
	check(panel.panel=="jumps","Waypoints are the default port action")
	tap(KEY_ENTER)
	check(run.map.area==1 and run.record.escort==0,"Launch into Picket Drift with Rook")
	var pilot = game.gear
	var markers = run.record.gates.found()
	check(markers.size()==1 and markers.front().id=="0","First arrival charts only The Rift")
	tap(KEY_TAB)
	var chart = panel.chart
	var rift_pin = chart.pins.filter(func(p): return p.goal and p.goal.kind=="stargate").front()
	check(chart.pins[chart.at(rift_pin.box.get_center())].goal.id=="0","Gate labels and icons point to the same marker")
	pad(JOY_BUTTON_DPAD_RIGHT)
	check(chart.index==0 and panel.panel=="map","Pad can target chart entries")
	tap(KEY_ESCAPE)
	tick(720)
	check(run.hull==run.stats[5] and run.shield==run.stats[4] and run.rounds.is_empty(),"Time to read the first signal")
	click(markers.front().pos+mode.offset())
	tick(80)
	check(panel.panel=="gate" and game.trip.site.id=="0" and not game.flying,"Click makes a physical approach and opens the briefing")
	if panel.panel!="gate":
		game.free()
		quit(1)
		return
	var pos = run.pos
	var enemies = run.enemies.duplicate(true)
	var hp = run.wing_hp
	tap(KEY_RIGHT)
	tap(KEY_O)
	check(game.ship_ui.visible and game.ship_ui.origin=="explore" and mode.visible,"One Ship before the flight")
	tap(KEY_ESCAPE)
	check(panel.panel=="gate" and game.trip.rank==1,"Refit returns to the same flight choice")
	tap(KEY_F2)
	check(game.school.active and not is_same(pilot,game.gear),"Optional flight lesson at the gate")
	tap(KEY_ESCAPE)
	tap(KEY_ESCAPE)
	check(mode.visible and panel.panel=="gate" and pilot==game.gear and game.trip.rank==1,"School restores the pilot at the same gate")
	click(panel.Briefing.PREV.get_center())
	check(game.trip.rank==0,"Choose standard")
	click(panel.GO.get_center())
	check(game.flying and not mode.visible and game.record_id()=="0" and is_same(game.gear,pilot),"Cross the Rift with your own ship")
	tick(100)
	game.pause_on_blur()
	check(game.flying and game.dock and game.trip.active(),"Focus loss pauses the sortie")
	check(game.ship_ui.visible and game.ship_ui.field(),"Same controls pause a flight")
	tap(KEY_ESCAPE)
	check(game.flying and not game.dock and not game.ship_ui.visible,"Resume after pause")
	fly()
	check(game.victory and game.prize!=null and game.prize.relic==0,"Beat Warden and obtain Crosswind")
	check(run.record.service.flights[0]==1 and run.record.service.rank(0)==1,"The gate crew earns one promotion")
	check(game.earned_xp>0 and pilot.equipped[0].level>1 and pilot.locate(game.prize)>=0,"XP and loot applied to the actual pilot")
	check(run.pos==pos and run.wing_hp==hp and run.enemies==enemies,"Exploration stays frozen through a long flight")
	for key in [KEY_TAB,KEY_N,KEY_3]:
		tap(key)
	check(not game.front.visible and game.trip.active(),"Debrief cannot skip to a separate campaign")
	tap(KEY_D)
	check(game.flight_log.visible,"Open the flight log")
	tap(KEY_ENTER)
	check(game.ship_ui.visible and not game.flight_log.visible and game.ship_ui.origin=="debrief","Inspect real salvage")
	check(not game.ship_ui.home(),"A debrief does not grant port services")
	tap(KEY_ESCAPE)
	check(not game.ship_ui.visible and game.trip.active() and not game.dock,"Return to the same gate report")
	tap(KEY_ENTER)
	check(not game.trip.active() and mode.visible and panel.panel=="" and run.pos==pos,"Inspect returns to the gate")
	check(run.invincible>=2 and run.wing_guard>=2 and run.wing_hp==hp,"Return protection without healing wounded crew")
	check(run.map.closest(pos).completed and run.stats==pilot.stats(),"World reflects gate win and levels")
	check(mode.crew.left>0 and mode.crew.ability(run).contains("Wingmate") and game.relay.pilot==-1,"Promotion survives the debrief and the relay stands down")
	abort_and_retry()
	var scrap = pilot.scrap
	var loadout = pilot.equipped.duplicate(true)
	game.free()
	boot()
	tap(KEY_ENTER)
	check(mode.visible and run.map.area==0 and panel.panel=="" and game.gear.scrap==scrap,"Restart in port with no duplicate advance")
	check(game.gear.equipped==loadout and run.record.enlisted() and run.record.gates.known("0"),"Crew, discoveries and equipment survive restart")
	check(run.record.service.flights[0]==1 and run.record.service.rank(0)==1 and mode.crew.left<=0,"Aborting does not earn another win or repeat the promotion after restart")
	matrix()
	game.free()
	DirAccess.remove_absolute(path)
	print("%d of %d excursion checks passed"%[checks-failures,checks])
	quit(int(failures>0))

func growth():
	var gear = Gear.new()
	var gun = gear.roll(0,2,1)
	gear.add_xp(gun,240)
	check(gun.level==4 and gear.rank(gun)==1,"Keep the early pattern unlock")
	gear.add_xp(gun,1155)
	check(gun.level==7 and gear.rank(gun)==2,"A wreck plus a whole sector leaves room to grow")
	gear.add_xp(gun,2875)
	check(gun.level==10 and gear.rank(gun)==3 and gun.xp==0,"Veteran loadout reaches the third pattern")

func hangar():
	tap(KEY_I)
	var bay = game.ship_ui
	check(bay.visible and bay.page=="parts" and panel.panel=="stash","Single view from port")
	var pilot = game.gear
	for code in [KEY_TAB,KEY_N,KEY_2]:
		tap(code)
	check(bay.visible and not game.front.visible and game.sector==0,"Ship never exposes campaign shortcuts")
	tap(KEY_E)
	check(pilot.equipped[0].model==1 and bay.source<0,"Fit Twin lance and inspect the installed gun")
	click(bay.TEST.get_center())
	check(game.drill.active and not is_same(game.gear,pilot),"Range gets a separate ship")
	tick(6)
	tap(KEY_ESCAPE)
	check(bay.visible and is_same(game.gear,pilot) and bay.page=="parts","Exit range directly to the same ship")
	check(mode.visible and game.gear.stats()==run.stats,"Ship updates deployed stats")
	tap(KEY_ESCAPE)
	check(not bay.visible and panel.panel=="","One Back action to port")
	pad(JOY_BUTTON_RIGHT_STICK)
	check(bay.visible and bay.pad,"Controller points at the same Ship")
	pad(JOY_BUTTON_B)
	check(mode.visible and not bay.visible and panel.panel=="","Controller returns directly to port")

func fly():
	for frame in 60*420:
		var target = game.nearest(Vector2(game.pilot.x,560))
		if game.tide.active and frame%5==0:
			game.point_ship(Vector2(game.tide.walls.center(game.tide.t),650+sin(game.elapsed*2.3)*105))
		elif target and frame%5==0:
			var lane = target.pos.x
			if target.elite:
				lane += cos(target.age*.68)*120
			for beam in game.beams:
				if absf(lane-beam.x)<75:
					lane += -105 if lane>720 else 105
			game.point_ship(Vector2(lane,650+sin(game.elapsed*2.3)*105))
		if game.shots.filter(func(b): return b.bad).size()>=8:
			game.pulse()
		tick(1)
		if not game.flying:
			break
	print("First gate / ",int(game.elapsed),"s / ",game.kills," kills / ",game.earned_xp," XP / ",game.loot_count," finds / ",game.outcome)

func abort_and_retry():
	var before = run.pos
	pad(JOY_BUTTON_A)
	pad(JOY_BUTTON_DPAD_RIGHT)
	pad(JOY_BUTTON_A)
	check(game.flying and game.command.rank==1,"Re-enter with Overrun I")
	tick(15)
	tap(KEY_ESCAPE)
	tap(KEY_END)
	tap(KEY_RIGHT)
	tap(KEY_ENTER)
	check(not game.flying and game.outcome=="Flight ended" and game.trip.active(),"Abort ends only the sortie")
	click(game.RETURN_SHIP.get_center())
	check(mode.visible and run.pos==before and run.map.closest(run.pos).completed,"Prior clear survives an abort")
	tap(KEY_E)
	tap(KEY_ENTER)
	check(game.command.rank==0,"No stale escalation on next flight")
	game.immune = 0
	game.damage(10000)
	tick(120)
	check(not game.flying and not game.victory,"Disable the ship")
	tap(KEY_ESCAPE)
	check(mode.visible and run.pos==before and run.record.escort==0,"Loss returns to world and does not kill the waiting mercenary")

func matrix():
	var registry = run.record.gates
	var locked = registry.get_site("story-2")
	mode.arrive(locked.area,locked.pos)
	tap(KEY_E)
	tap(KEY_ENTER)
	check(panel.panel=="gate" and game.trip.site.locked and not game.flying,"A charted locked gate cannot launch")
	tap(KEY_ESCAPE)
	var gear = game.gear
	gear.maps.fill(true)
	gear.vaults.fill(true)
	for id in ["story-0","story-1","frontier-0","frontier-1"]:
		gear.records[id] = {"score":50,"wins":1}
	for site in registry.catalog():
		mode.arrive(site.area,site.pos)
		check(run.map.closest(site.pos).id==site.id,"Inspect "+site.id)
		tap(KEY_E)
		if site.route in ["hive","gauntlet"]:
			var sample = game.trip.sample
			tap(KEY_RIGHT)
			check(game.trip.sample==(sample+1)%10,"Choose reward for "+site.id)
		tap(KEY_ENTER)
		check(game.flying and game.record_id()==site.id,"Correct flight through "+site.id)
		if not game.flying:
			break
		tick(1)
		game.finish(false)
		tap(KEY_ENTER)
		check(mode.visible and not game.front.visible and run.map.area==site.area and run.pos==site.pos,"Return "+site.id)
	check(registry.found().size()==21,"All 21 places discovered")
	for area in range(6):
		mode.arrive(area)
		tap(KEY_TAB)
		var chart = panel.chart
		for i in chart.pins.size():
			var pin = chart.pins[i]
			if pin.box.has_area():
				check(panel.CHART.encloses(pin.box) and chart.at(pin.box.get_center())==i,"Named destination selects "+pin.title)
		tap(KEY_ESCAPE)
