extends "res://tests/explore_bearing.gd"

const Card = preload("res://ui/bridge_intel.gd")
const ACTIONS = {2:["Press","Rush"],3:["Serum","Quarantine"],5:["Echo","Sweep"]}

func test():
	seed(772)
	path = "user://bridge-intel-%d.json"%Time.get_ticks_usec()
	boot()
	game.gear.arcade.enter(game.gear)
	mode.start()
	chart = panel.chart
	bearing = chart.bearing
	for area in [Sector.PORT,Sector.DRIFT,Sector.REACH]:
		mode.arrive(area)
		tap(KEY_TAB)
		for pin in chart.pins:
			chart.hover(pin.point)
			check(not chart.bridge_target(),"No bridge dossier outside a story interior")
		tap(KEY_ESCAPE)
	for zone in Card.CASES:
		copy_and_layout(zone)
		sealed(zone)
		combat(zone)
	game.stop_audio()
	game.free()
	for file in [path,path+".new"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	print("%d of %d bridge intel checks passed"%[checks-failures,checks])
	quit(int(failures>0))

func copy_and_layout(zone):
	for text in Card.COUNTERS[zone]:
		check(mode.radio.wrap_lines(panel,text,245,17).size()<=4,"Counter fits the hull display")
	check(mode.radio.wrap_lines(panel,Card.OBJECTIVES[zone],378,17).size()<=2,"Two lines of evidence context")
	var loadout = Gear.new()
	loadout.initial()
	for tier in [0,3]:
		loadout.equipped[7] = loadout.roll(7,tier)
		for slot in range(-1,loadout.SLOTS.size()):
			loadout.priority_slot = slot
			var reward = Card.reward(loadout,zone)
			check(panel.bold.get_string_size(reward,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x<=378,"Reward fits "+reward)
			check(reward.contains("250" if tier==3 else "125") and reward.contains("spores")==(zone==5),"Scrap and spore bonus for "+reward)

func sealed(zone):
	mode.arrive(zone)
	var boss = run.bridge.boss
	var map = run.map
	bearing.update(mode)
	check(map.seal and bearing.id==map.officer(),"The key remains the first objective")
	tap(KEY_TAB)
	check(not chart.bridge_target() and chart.index<0,"Evidence is the default behind a lock")
	var item = marker(boss.id)
	var motion = InputEventMouseMotion.new()
	motion.relative = Vector2.ONE
	motion.position = item.box.get_center()
	game._input(motion)
	check(chart.bridge_target()==boss and not chart.contact(),"Hover selects the commander")
	check(Card.status(run,boss).contains(Sector.OFFICERS[zone]),"Names the actual key holder")
	chart.preview_course(panel,item)
	check(chart.preview.id==map.officer() and chart.route.back()==Sector.LOCKS[zone],"Lock preview routes to the key")
	chart.hover(marker(run.pursuit.leader.id).point)
	check(not chart.bridge_target() and chart.contact()==zone,"Ace inspection replaces the bridge briefing")
	right_click(item.point)
	check(chart.bridge_target()==boss and bearing.tracked==boss.id,"Right click pins a commander")
	click(chart.PIN.get_center())
	check(bearing.tracked=="" and chart.bridge_target()==boss,"Pin toggle leaves the briefing available")
	click(item.box.get_center())
	check(not panel.panel and run.path.back()==Sector.LOCKS[zone] and bearing.tracked==boss.id,"Left click flies to the key holder without dropping the commander")
	mode.stop()
	bearing.update(mode)
	check(bearing.id==map.officer(),"Track the key first")
	var officer = bearing.find(mode,map.officer())
	run.hit(officer,999999)
	tick(1)
	bearing.update(mode)
	check(not map.seal and bearing.id==boss.id,"After the key, guidance returns to the commander")
	pad(JOY_BUTTON_BACK)
	check(chart.bridge_target()==boss and Card.status(run,boss)=="Bridge unlocked","Reopening a chosen commander shows the unlocked bridge")
	pad(JOY_BUTTON_X)
	pad(JOY_BUTTON_B)
	pad(JOY_BUTTON_BACK)
	check(chart.index<0 and chart.pins[0].id==boss.id and not chart.bridge_target(),"A suggested commander does not displace evidence")
	pad(JOY_BUTTON_DPAD_RIGHT)
	check(chart.bridge_target()==boss,"The first D-pad step deliberately opens the briefing")
	pad(JOY_BUTTON_X)
	pad(JOY_BUTTON_A)
	check(not panel.panel and clear_route() and run.path.back()==boss.pos,"Pad confirms the course through an open bridge")
	mode.stop()

func combat(zone):
	# Use real bridge phases. Isolate the duel from the patrols around it.
	game.gear.priority_slot = {2:1,3:4,5:6}[zone]
	if zone==Sector.COURT:
		game.gear.equipped[7] = game.gear.roll(7,3)
	mode.arrive(zone,Vector2(1360,0))
	var bridge = run.bridge
	var boss = bridge.boss
	run.enemies = [boss]
	run.scenery.clear()
	bearing.tracked = boss.id
	tick(1)
	panel.bridge_rect = Rect2(466,106,510,94)
	check(panel.bridge_rect.grow(10) in bearing.exclusions(panel),"Commander HUD reserves its space")
	bearing.locate(panel)
	check(bridge.active and bearing.id==boss.id and not bearing.marker.has_area(),"Hide the redundant arrow during a duel")
	panel.bridge_rect = Rect2()
	for phase in [1,2]:
		if phase==2:
			boss.hp = boss.max*.42
			tick(1)
		var action = ACTIONS[zone][phase-1]
		bridge.arm(run,game,action)
		tap(KEY_TAB)
		check(chart.bridge_target()==boss and Card.status(run,boss).contains("Phase %d"%phase),"Show live phase of "+boss.title)
		check(bridge.tip!="" and Card.objective(run).contains(bridge.tip),"Match the live "+action+" counter")
		var windup = boss.windup
		tick(20)
		check(boss.windup==windup,"Reading does not advance the attack")
		tap(KEY_ESCAPE)
	bridge.counter(run,1.0)
	check(Card.objective(run).contains("exposed"),"Successful counter replaces the hazard instruction")
	run.pos = Sector.START[zone]
	tick(1)
	bearing.locate(panel)
	check(not bridge.active and bearing.marker.has_area() and bearing.id==boss.id,"Leaving combat restores the selected destination")
	check(Card.status(run,boss).contains("Phase 2"),"Retreat preserves the captain's remaining hull and phase")
	var quote = Card.reward(game.gear,zone)
	var funds = game.gear.scrap
	var spores = game.gear.spores
	run.hit(boss,999999)
	tick(1)
	bearing.update(mode)
	check(run.record.evidence(Card.CASES[zone]) and not bearing.tracked,"Victory grants the right evidence and clears the old pin")
	check(quote.contains("+%d scrap"%(game.gear.scrap-funds)) and game.gear.spores-spores==(3 if zone==Sector.COURT else 0),"Preview matches the actual payout")
	var reward = game.gear.recent.front()
	check(reward.tier==3 and reward.slot==game.gear.priority_slot and quote.contains(game.gear.SLOTS[reward.slot].to_lower()),"Priority slot gets the advertised legendary part")
	if panel.panel=="evidence":
		tap(KEY_ENTER)
