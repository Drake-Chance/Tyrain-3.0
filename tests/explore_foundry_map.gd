extends "res://tests/explore_bearing.gd"

const Card = preload("res://ui/foundry_intel.gd")
const Forge = Card.Forge
const Ash = Sector.Ash

func test():
	seed(776)
	path = "user://foundry-map-%d.json"%Time.get_ticks_usec()
	boot()
	game.gear.arcade.enter(game.gear)
	mode.start()
	mode.options.values.auto_fire = false
	chart = panel.chart
	bearing = chart.bearing
	discovery()
	badges()
	bay_threshold()
	west_passage()
	orbital_pins()
	presses()
	game.stop_audio()
	game.free()
	for file in [path,path+".bak",path+".new"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	print("%d of %d Foundry chart checks passed"%[checks-failures,checks])
	quit(int(failures>0))

func check_labels():
	var boxes = []
	for i in chart.pins.size():
		var pin = chart.pins[i]
		check(chart.at(pin.point)==i,"Distinct symbol for "+pin.title)
		if pin.box.has_area():
			check(panel.CHART.encloses(pin.box) and chart.at(pin.box.get_center())==i,"Clickable "+pin.title)
			check(bearing.safe(pin.box,boxes),"No overlapping labels at "+pin.title)
			boxes.append(pin.box)

func fly_course():
	run.invincible = 60
	for i in 1400:
		if not run.path or panel.panel:
			break
		tick(1)
	check(not run.path and not panel.panel,"A plotted course arrives without opening any other panel")

func discovery():
	mode.arrive(Sector.CINDER)
	tap(KEY_TAB)
	check(not chart.pins.any(func(p):return p.id==Ash.LIFT_ID),"The hidden hold stays off the chart before either clue")
	tap(KEY_ESCAPE)
	var known = {}
	for gate in run.record.gates.catalog():
		known[gate.id] = false
	run.record.gates.decode(known)
	run.record.lantern.open(Sector.CINDER)
	run.record.taken[Ash.WITNESS] = true
	for cycle in [0,1,2,37]:
		run.record.cycle = cycle
		mode.arrive(Sector.CINDER)
		tap(KEY_TAB)
		check_labels()
		var lift = marker(Ash.LIFT_ID)
		chart.preview_course(panel,lift)
		check(chart.route and chart.route.back()==Ash.LIFT and lift.goal.kind=="lift","Sol reveals a reachable lift on deck %d"%cycle)
		check(chart.pins.front().id==run.map.officer(),"The optional visit keeps the case objective")
		tap(KEY_ESCAPE)
	run.record.taken.erase(Ash.WITNESS)
	run.record.cycle = 0
	mode.arrive(Sector.CINDER)
	var safe = bearing.find(mode,Ash.SAFE)
	run.pos = safe.pos
	mode.interact(safe)
	tap(KEY_TAB)
	check_labels()
	var entry = marker(Ash.LIFT_ID)
	right_click(entry.point)
	check(chart.marked==entry.id and chart.pins[chart.index]==entry,"The safe reveals an immediate, pinnable lift")
	click(entry.box.get_center())
	check(mode.waypoint==entry.goal and clear_route(),"Click a label to travel to the physical lift")
	fly_course()
	bearing.update(mode)
	check(run.map.area==Ash.ZONE and not bearing.tracked and bearing.id==Ash.id(0),"Lift resets deck pins and suggests Hammer")

func badges():
	pad(JOY_BUTTON_BACK)
	check(not chart.roster and chart.index<0 and chart.pins.size()==5,"Two presses, two lockers and a return lift")
	check_labels()
	for pin in chart.pins:
		check(pin.box.has_area(),"Every Foundry destination is labelled")
		for rect in [panel.CHART,panel.LOCAL_MAP]:
			var p = Forge.project(rect,pin.world)
			check((p-rect.get_center()).distance_to(pin.world*rect.size/run.map.bounds.size)<.01,"Minimap and chart agree on "+pin.title)
	for text in Card.COUNTER+[Card.WIRE,Card.REEL,Card.SHORT,Card.EXPOSED]:
		check(mode.radio.wrap_lines(panel,text,378,18).size()<=2,"Tactics fit above the reward preview")
	pad(JOY_BUTTON_DPAD_RIGHT)
	check(chart.index==0 and chart.pins[0].id==bearing.id,"D-pad starts at the current press")
	pad(JOY_BUTTON_X)
	check(bearing.tracked==Ash.id(0) and not run.forge.active,"Pinning a press keeps it asleep")
	pad(JOY_BUTTON_X)
	for i in 2:
		var item = marker(Ash.id(i))
		chart.hover(item.box.get_center())
		check(chart.pins[chart.index]==item and not chart.contact() and not chart.bridge_target(),"Hover opens only this press")
		click(Forge.badge(i))
		check(chart.index<0,"Click the selected press for route options")
		click(Forge.badge(i))
		chart.hover(marker(Ash.NORTH).point)
		check(chart.pins[chart.index]==item,"Status shortcut holds focus on the way to Pin")
		click(Forge.badge(i))
	tap(KEY_ESCAPE)

func bay_threshold():
	# The map changes rooms at x=400 but the fight starts at x=460.
	# A pilot can turn back halfway through any of the three hatches.
	for start in [Vector2(423,523),Vector2(445,-753),Vector2(459,-902),Vector2(459,0)]:
		run.pos = start
		for site in run.map.sites:
			var steps = Forge.route(run,site)
			var point = start
			var valid = true
			for step in steps:
				valid = valid and step.x<460 and run.map.clear_ray(point,step,bearing.CLEARANCE)
				point = step
			check(steps and valid and point==site.pos,"Turn back from %s to %s without waking the pair"%[start,site.title])
	# A withdrawing press may still be close to the west wall. Hand off
	# to manual steering at the same distance as for a dormant contact.
	run.pos = Vector2(-1756,877)
	var e = run.forge.twins[1]
	e.pos = Vector2(672,574)
	var approach = Forge.approach(run,e)
	check(approach and absf(approach.back().distance_to(e.pos)-Forge.RANGE)<1,"Never plan a collision with a returning press")

func west_passage():
	# Approaching a second locker must not wake the bosses while the
	# pilot is still exploring. Use both orders and both input schemes.
	for first in [Ash.NORTH,Ash.SOUTH]:
		run.record.taken.erase(Ash.NORTH)
		run.record.taken.erase(Ash.SOUTH)
		mode.arrive(Ash.ZONE)
		for key in [first,Ash.SOUTH if first==Ash.NORTH else Ash.NORTH]:
			tap(KEY_TAB)
			var item = marker(key)
			right_click(item.point)
			chart.preview_course(panel,item)
			var steps = chart.route.duplicate()
			check(steps and steps.back()==item.world and steps.all(func(p):return p.x<424),"Cross on the west side for "+item.title)
			if key==first:
				pad(JOY_BUTTON_A)
			else:
				click(item.box.get_center())
			bearing.update(mode)
			check(clear_route() and run.path==steps and bearing.route==steps,"Chart, arrow and flown course agree")
			fly_course()
			check(run.record.taken.has(key) and not run.forge.active,"Collect "+item.title+" without entering the bay")
			bearing.update(mode)
			check(not bearing.tracked and bearing.id in [Ash.id(0),Ash.id(1)],"Opened locker pin retires")
		tap(KEY_TAB)
		check(chart.pins.size()==3,"No stale locker destinations")
		click(marker("7/exit").box.get_center())
		fly_course()
		check(run.map.area==Sector.CINDER and run.pos.distance_to(Ash.LIFT)<180,"The west lift returns to the same hold")

func orbital_pins():
	var goal = run.record.gates.get_site("story-1")
	for hunt in [true,false]:
		var started = bearing.hunt.start(mode,Sector.CINDER) if hunt else bearing.lead.start(mode,goal)
		check(started,"Start a cross-sector assignment")
		mode.arrive(Ash.ZONE)
		bearing.update(mode)
		check(not bearing.pinned(mode) and bearing.waypoint(mode)==-1 and bearing.id==Ash.id(0),"Local guidance takes precedence underground")
		tap(KEY_TAB)
		check(not chart.roster and not chart.contact() and not chart.next_ace(panel),"No orbital contacts in the Foundry")
		right_click(marker(Ash.id(1)).point)
		check(chart.marked==Ash.id(1),"A local pin is available")
		click(marker("7/exit").point)
		fly_course()
		check(run.map.area==Sector.CINDER and bearing.pinned(mode),"Return to the suspended assignment")
		check(bearing.hunt.area==Sector.CINDER if hunt else bearing.lead.id==goal.id,"Same target after the lift")
		bearing.hunt.clear()
		bearing.lead.clear()

func presses():
	for i in 2:
		mode.arrive(Ash.ZONE)
		tap(KEY_TAB)
		click(Forge.badge(i))
		var item = marker(Ash.id(i))
		chart.preview_course(panel,item)
		check(not item.goal and chart.preview==run.forge.twins[i] and chart.route.back()==item.world,"The preview ends at the contact")
		tap(KEY_Q)
		tap(KEY_ENTER)
		check(clear_route() and absf(run.path.back().distance_to(item.world)-Forge.RANGE)<1,"Stop at firing range instead of ramming")
		fly_course()
		check(run.forge.active and bearing.tracked==item.id,"The smelter approach starts the fight")
		bearing.locate(panel)
		check(not bearing.marker.has_area() or bearing.safe(bearing.marker,bearing.exclusions(panel)),"Keep the wire and life bars clear")
	run.record.taken[Ash.id(1)] = true
	mode.arrive(Ash.ZONE)
	bearing.update(mode)
	check(bearing.id==Ash.id(0),"Guide to the surviving press")
	tap(KEY_TAB)
	click(Forge.badge(1))
	check(panel.feedback.contains(Ash.PAIR[1]) and chart.index<0,"An offline badge cannot select a dead press")
	tap(KEY_ESCAPE)
	run.pos = Vector2(738,0)
	for i in 90:
		tick(1)
		if run.forge.reel:
			break
	check(run.forge.reel!=null,"The surviving press arms a Reel")
	tap(KEY_TAB)
	check_labels()
	var wire = []
	Forge.protect_wire(panel.CHART,run.forge,wire)
	check(wire and bearing.safe(marker(Ash.id(0)).box,wire),"The chart label leaves the sweeping wire clear")
	tap(KEY_ESCAPE)
	run.record.taken[Ash.id(0)] = true
	run.record.taken[Ash.RECORDING] = true
	mode.arrive(Ash.ZONE,Ash.CENTER)
	bearing.update(mode)
	check(bearing.id=="7/exit","With both presses down, guide to the lift")
	edge_click()
	fly_course()
	check(run.map.area==Sector.CINDER,"Return via the active edge marker")
