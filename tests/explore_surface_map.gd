extends "res://tests/explore_bearing.gd"

const Card = preload("res://ui/surface_intel.gd")
const Survey = Card.Survey
const Surface = Survey.Surface
const Tide = Surface.Tide

func test():
	seed(774)
	path = "user://surface-map-%d.json"%Time.get_ticks_usec()
	boot()
	game.gear.arcade.enter(game.gear)
	mode.start()
	mode.options.values.auto_fire = false
	chart = panel.chart
	bearing = chart.bearing
	survey_data()
	first_descent()
	choose_route()
	cape_routes()
	orbital_leads()
	cut_power()
	nursery()
	game.stop_audio()
	game.free()
	for file in [path,path+".bak",path+".new"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	print("%d of %d surface chart checks passed"%[checks-failures,checks])
	quit(int(failures>0))

func survey_data():
	for rect in [panel.CHART,panel.LOCAL_MAP]:
		var survey = Survey.build(rect)
		check(survey.rims.size()==Survey.Coast.shores().size(),"Every island is represented")
		check(survey.roads.size()==Survey.Coast.roads().size(),"Every coastal service road is present")
		for patch in survey.fills:
			var valid = true
			for p in patch[0]:
				valid = valid and rect.grow(.1).has_point(p)
			check(valid,"Terrain and surf are clipped to the chart")
		for pos in Tide.SITES+[Tide.DREDGE,Tide.EXIT,Tide.NEST]:
			var p = Survey.project(rect,pos)
			var actual = (p-rect.get_center())*Tide.BOUNDS.size/rect.size
			check(actual.distance_to(pos)<.01,"The chart and pointer agree on world positions")
	for text in Card.COUNTERS+Card.LIGHTS+[Card.BREAKER,Card.BACKWASH]:
		check(mode.radio.wrap_lines(panel,text,378,18).size()<=3,"Tactics fit above the reward")

func fly_course():
	run.invincible = 60
	for i in 1600:
		if not run.path or panel.panel:
			break
		tick(1)
	check(not run.path and not panel.panel,"A plotted route arrives without opening an unrelated panel")

func first_descent():
	mode.jump(Sector.DRIFT)
	tap(KEY_TAB)
	check(not chart.pins.any(func(p):return p.entity.kind=="descent"),"First launch is still focused on the investigation")
	tap(KEY_ESCAPE)
	run.record.lantern.open(1)
	mode.arrive(Sector.DRIFT)
	tap(KEY_TAB)
	check(chart.index<0 and chart.pins.front().title=="Cinder Maru","The open inlet is an optional stop")
	var entry = marker("1/descent")
	check(entry.entity.kind=="descent" and entry.world==Tide.DESCENT,"Descent uses its physical entrance")
	right_click(entry.point)
	check(chart.marked==entry.id and chart.pins[chart.index]==entry,"Right click selects the entrance")
	tap(KEY_ENTER)
	check(mode.waypoint==entry.entity and clear_route(),"The descent is a normal travel course")
	fly_course()
	check(run.map.area==Tide.ZONE and run.record.seen(Tide.ZONE),"Arrival discovers the coast")
	bearing.update(mode)
	check(not bearing.tracked and bearing.id==Tide.id(0),"Intake is closest on arrival")
	pad(JOY_BUTTON_BACK)
	check(not chart.roster and chart.pins.size()==8 and chart.index<0,"Three pumps, three stores, the dredge and the west exit")
	pad(JOY_BUTTON_DPAD_RIGHT)
	check(chart.index==0 and chart.pins[0].id==Tide.id(0),"First pad step selects the local objective")
	pad(JOY_BUTTON_X)
	check(bearing.tracked==Tide.id(0) and not run.tide.active,"A pin alone does not start the encounter")
	pad(JOY_BUTTON_X)
	for i in 4:
		var item = marker(Tide.id(i))
		chart.hover(item.box.get_center())
		check(chart.pins[chart.index]==item and chart.at(item.point)==chart.index,"Label and icon agree")
		check(not item.goal and not chart.contact() and not chart.bridge_target(),"Coastal target cannot trigger an orbital case file")
		click(Survey.badge_pos(i))
		check(chart.index<0,"Clicking the active status clears inspection")
		click(Survey.badge_pos(i))
		check(chart.pins[chart.index]==item,"A status shortcut inspects its station")
		click(Survey.badge_pos(i))
	tap(KEY_ESCAPE)

func choose_route():
	for i in 3:
		mode.arrive(Tide.ZONE)
		var e = run.tide.sites[i]
		tap(KEY_TAB)
		var item = marker(e.id)
		chart.preview_course(panel,item)
		check(chart.preview==e and chart.route.back()==e.pos,"Route preview reaches "+e.title)
		check((chart.route.size()>1)==(i!=0),"Either lift can be approached by its coast")
		var preview = chart.route.duplicate()
		right_click(item.point)
		click(item.box.get_center())
		check(clear_route() and run.path.size()==preview.size(),"Flight follows the chart")
		check(run.path.slice(0,-1)==preview.slice(0,-1),"Any detour matches the preview")
		check(absf(run.path.back().distance_to(e.pos)-210)<1,"Course stops within Pulse range")
		bearing.update(mode)
		check(bearing.id==e.id and bearing.route[0]==run.path[0],"Arrow guides the pilot through the detour")
		run.invincible = 60
		var wrong = false
		for step in 900:
			if not run.path:
				break
			tick(1)
			if run.tide.active and run.tide.index!=i:
				wrong = true
		check(not wrong and run.tide.active and run.tide.index==i,"No accidental pump fight before "+e.title)
		bearing.locate(panel)
		check(not bearing.marker.has_area(),"Local combat replaces the redundant arrow")
		tap(KEY_TAB)
		var clock = e.cd
		var warning = e.windup
		tick(15)
		check(chart.pins[chart.index].id==e.id and e.cd==clock and e.windup==warning,"Inspection pauses the attack")
		tap(KEY_ESCAPE)

func orbital_leads():
	var lock = run.record.gates.get_site("story-1")
	mode.arrive(lock.area,lock.pos)
	mode.interact(run.map.closest(run.pos))
	tap(KEY_L)
	mode.arrive(Tide.ZONE)
	var gate = bearing.pinned(mode)
	check(bearing.lead.active() and gate.kind=="gate" and gate.to==Sector.DRIFT,"Follow a stargate lead back into orbit")
	tap(KEY_TAB)
	right_click(marker(Tide.id(2)).point)
	check(not bearing.lead.active() and bearing.tracked==Tide.id(2),"A local pin replaces a gate lead")
	tap(KEY_ESCAPE)
	check(bearing.hunt.start(mode,Sector.DRIFT),"Bounties use the same exit")
	mode.arrive(Tide.ZONE)
	tap(KEY_TAB)
	check(chart.roster and chart.contact()==Sector.DRIFT and chart.pins[chart.index].entity.to==Sector.DRIFT,"The active bounty remains available")
	tap(KEY_ENTER)
	fly_course()
	check(run.map.area==Sector.DRIFT and run.pos.distance_to(Tide.DESCENT)<150 and bearing.hunt.area==Sector.DRIFT,"Return to the actual inlet with bounty intact")
	bearing.hunt.clear()

func cape_routes():
	# Origins near the coast, including the narrow water between active
	# defenses. A course to stores should not start an unrelated battle.
	mode.arrive(Tide.ZONE)
	var origins = [Tide.START,Vector2(-2240,-800),Vector2(-1161,-630),
		Vector2(-2350,870),Vector2(3240,-1070),Vector2(3390,720),Vector2(0,0)]
	for start in origins:
		run.pos = start
		for target in run.map.sites+run.tide.sites.slice(0,3):
			var steps = Surface.route(run,target)
			var previous = start
			var safe = true
			for step in steps:
				safe = safe and run.map.passable(step,21)
				for e in run.enemies:
					if e.tide<0 or e.dormant or e.id==target.id or (e.tide==4 and Tide.id(e.plant)==target.id):
						continue
					var point = Geometry2D.get_closest_point_to_segment(e.pos,previous,step)
					if start.distance_to(e.pos)>(565 if e.tide==4 else 640):
						safe = safe and point.distance_to(e.pos)>=(565 if e.tide==4 else 640)
				previous = step
			check(safe and steps.back()==target.pos,"Safe plotted route from %s to %s"%[start,target.title])
			if start==Vector2(-1161,-630) and target.pos==Tide.CACHES[1]:
				check(Surface.path_length(start,steps)<6000,"Take the northern passage instead of circling the sea")

func defeat_station(i):
	var e = run.tide.sites[i]
	run.hit(e,999999)
	tick(1)
	bearing.update(mode)
	check(run.record.taken.has(Tide.id(i)) and not run.tide.sites[i],"Offline marker for "+e.title)

func cut_power():
	mode.arrive(Tide.ZONE)
	var ship = run.tide.sites[3]
	tap(KEY_TAB)
	var item = marker(ship.id)
	chart.hover(item.point)
	chart.preview_course(panel,item)
	check(chart.preview==run.tide.sites[0] and chart.route.back()==Tide.SITES[0],"Locked dredge previews the first pump")
	tap(KEY_ENTER)
	check(bearing.tracked==ship.id and bearing.course==Tide.id(0),"Locked course remembers the dredge")
	fly_course()
	defeat_station(0)
	check(bearing.tracked==ship.id and bearing.id in [Tide.id(1),Tide.id(2)],"The same pin now leads to another pump")
	edge_click()
	fly_course()
	var second = run.tide.index
	check(second in [1,2],"Flight reaches the selected lift")
	defeat_station(second)
	check(not ship.locked and bearing.id==ship.id and run.tide.power==3-second,"Two pumps expose the dredge and leave one borrowed attack")
	var origin = run.pos
	run.pos = Vector2(2444,606)
	var previous = run.pos
	for step in Surface.route(run,run.map.sites[1]):
		var closest = Geometry2D.get_closest_point_to_segment(ship.pos,previous,step)
		check(closest.distance_to(ship.pos)>=640,"A tangent escape route does not wake the dredge")
		previous = step
	run.pos = origin
	edge_click()
	check(absf(run.path.back().distance_to(ship.pos)-240)<1,"Stand off the dredge at Pulse range")
	fly_course()
	check(run.tide.index==3,"Reached the unlocked dredge")
	ship.hp = ship.max*.4
	tick(1)
	check(ship.enraged,"Overdrive is available to the briefing")
	defeat_station(3)
	check(not bearing.tracked and bearing.id==run.map.sites.front().id,"The west exit becomes the next objective")
	check(not Surface.signal_at(mode),"No early signal when a lift survives")
	mode.arrive(Tide.ZONE,Tide.SITES[3-second]-Vector2(250,0))
	tick(1)
	defeat_station(3-second)

func nursery():
	var state = run.record
	check(Tide.won(state) and Tide.count(state)==3,"All three pumps offline")
	var lights = mode.brine.LIGHTS
	# A warrant saved after the first light resumes at the second light.
	state.taken[mode.brine.KEYS[0]] = true
	mode.arrive(Tide.ZONE)
	tap(KEY_TAB)
	var item = marker(Surface.NEST)
	check(item.world==lights[1] and item.lights.size()==1,"Resume a partially completed trail")
	click(item.box.get_center())
	check(lights[0] not in run.path and lights[1] in run.path and run.path.back()==Tide.NEST,"Skip previously collected lights")
	var detour = run.pos+Vector2.RIGHT*50
	mode.navigate(detour)
	check(run.path==[detour] and not bearing.course,"A new destination discards the entire nursery course")
	state.taken.erase(mode.brine.KEYS[0])
	mode.arrive(Tide.ZONE)
	var initial = run.pos
	tap(KEY_TAB)
	item = marker(Surface.NEST)
	right_click(item.lights.back())
	check(not item.goal and chart.marked==Surface.NEST and item.world==lights[0],"Any light selects the trail from its first missing checkpoint")
	chart.preview_course(panel,item)
	var steps = chart.route.duplicate()
	check(steps.find(lights[0])>=0 and steps.find(lights[0])<steps.find(lights[1]) and steps.back()==Tide.NEST,"Preview shows the complete route in order")
	tap(KEY_ESCAPE)
	tick(10)
	check(not run.path and run.pos==initial,"A nursery pin alone never steers")
	edge_click()
	check(run.path==steps,"The edge arrow plots the full preview")
	press(KEY_W)
	tick(1)
	press(KEY_W,false)
	check(not run.path and not bearing.course and bearing.tracked==Surface.NEST,"Manual steering cancels the whole route while keeping the pin")
	edge_click()
	tap(KEY_SHIFT)
	tick(1)
	check(run.blink>0 and not run.path and not bearing.course,"Dash immediately hands control back")
	tick(15)
	pad(JOY_BUTTON_BACK)
	pad(JOY_BUTTON_A)
	check(run.path.back()==Tide.NEST and not mode.waypoint,"One deliberate plot commits to the remaining trail")
	run.invincible = 90
	var reached = 0
	for i in 1400:
		tick(1)
		bearing.update(mode)
		var n = mode.brine.count(state)
		if n!=reached:
			check(n==reached+1,"One physical checkpoint per light")
			reached = n
			if n<3:
				check(bearing.tracked==Surface.NEST and bearing.route.back()==lights[n] and run.path.back()==Tide.NEST,"Bearing advances to the next light without another plot")
		if not run.path:
			break
	check(reached==3 and state.taken.has(Surface.NEST),"A single plot delivers the nursery reward")
	check(not bearing.tracked and not Surface.signal_at(mode),"Final delivery clears the secret pin")
	tap(KEY_TAB)
	check(not chart.pins.any(func(p):return p.id==Surface.NEST or p.entity.get("tide",-1)>=0),"Completed contacts leave no stale labels")
	tap(KEY_ESCAPE)
