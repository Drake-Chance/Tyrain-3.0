extends "res://tests/explore_bearing.gd"

const Intel = preload("res://world/pursuit_intel.gd")
const Wanted = preload("res://ui/wanted_intel.gd")
const Pursuit = preload("res://world/pursuit.gd")
const Rewards = preload("res://world/wanted_rewards.gd")

func test():
	seed(771)
	path = "user://intel-%d.json"%Time.get_ticks_usec()
	boot()
	game.gear.arcade.enter(game.gear)
	mode.start()
	chart = panel.chart
	bearing = chart.bearing
	first_contact()
	discoveries()
	pin_priority()
	follow_hunt()
	sector_routes()
	gauntlet_history()
	claim_bounties()
	game.stop_audio()
	game.free()
	for file in [path,path+".bak",path+".tmp"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	print("%d of %d pursuit intel checks passed"%[checks-failures,checks])
	quit(int(failures>0))

func first_contact():
	tap(KEY_TAB)
	check(not chart.roster and not chart.contact() and chart.pins[0].title=="Waypoints","No bounties before takeoff")
	tap(KEY_ESCAPE)
	check(mode.jump(Sector.DRIFT),"Launch")
	bearing.update(mode)
	check(bearing.title=="Cinder Maru" and not run.pursuit.active,"A fresh pilot has no automatic hunt")
	tap(KEY_TAB)
	var captain = marker(Pursuit.id(1))
	check(not chart.roster and chart.index<0 and chart.pins.front().id==bearing.id,"First map still focuses the case")
	tap(KEY_L)
	check(not chart.contact(),"No roster shortcut before a second sector or bounty")
	chart.hover(captain.box.get_center())
	check(chart.contact()==1 and not captain.goal and captain.title==Pursuit.NAMES[1],"Hover inspects the live patrol")
	click(chart.PIN.get_center())
	check(bearing.hunt.area==1 and chart.marked==captain.id,"Click to pin the captain")
	chart.hover(marker(run.map.officer()).box.get_center())
	check(not chart.contact(),"Hover can return to evidence")
	tap(KEY_ESCAPE)
	tick(20)
	bearing.update(mode)
	check(bearing.id==captain.id and bearing.route.back()==run.pursuit.leader.pos,"Live bearing follows the moving hull")
	check(not run.pursuit.active,"Pinning a patrol never starts combat")
	var start = run.pos
	run.pos = run.pursuit.leader.pos-Vector2(237,0)
	run.pursuit.engage(run)
	bearing.locate(panel)
	check(not bearing.marker.has_area() and bearing.id==captain.id,"A visible ace's banner replaces the duplicate bearing")
	run.pos = start
	bearing.locate(panel)
	check(bearing.marker.has_area() and bearing.id==captain.id,"The same bearing returns as the ace leaves the frame")
	tap(KEY_TAB)
	check(chart.contact()==1,"Pinned captain stays focused on reopening")
	right_click(marker(run.map.officer()).box.get_center())
	check(not bearing.hunt.area and bearing.tracked==run.map.officer(),"An ordinary pin replaces a hunt")
	right_click(captain.point)
	check(bearing.hunt.area==1 and bearing.tracked=="","Right click restores the hunt")
	right_click(panel.CHART.position+Vector2(5,5))
	check(not bearing.hunt.area and not chart.marked,"Right click empty space cancels a hunt")
	tap(KEY_ESCAPE)
	panel.loot_rect = Rect2(913,620,503,126)
	check(panel.loot_rect.grow(10) in bearing.exclusions(panel),"Reward details reserve space on the HUD")
	panel.loot_rect = Rect2()

func discoveries():
	mode.arrive(Sector.CINDER)
	tap(KEY_TAB)
	check(chart.roster and not chart.contact(),"Boarding a derelict expands the roster without taking focus")
	click(Wanted.badge_pos(3))
	check(not chart.contact() and panel.feedback!="" and not bearing.hunt.start(mode,3),"Unvisited contacts remain unknown")
	tap(KEY_L)
	check(chart.contact()==1 and chart.pins[chart.index].entity.to==Sector.DRIFT,"Remote contact highlights the physical exit")
	pad(JOY_BUTTON_LEFT_STICK)
	check(chart.contact()==2 and chart.pins[chart.index].id==Pursuit.id(2),"Pad inspects a live pilot")
	pad(JOY_BUTTON_X)
	check(bearing.hunt.area==2 and run.charge==0,"Pad pins the bounty without pulsing")
	pad(JOY_BUTTON_LEFT_STICK)
	check(not chart.contact() and chart.index<0 and bearing.hunt.area==2,"Roster returns to evidence, preserving the pin")
	click(Wanted.badge_pos(1))
	chart.hover(chart.pins.front().box.get_center())
	check(chart.contact()==1,"Crossing the chart to click Pin preserves a badge selection")
	click(chart.PIN.get_center())
	check(bearing.hunt.area==1 and chart.marked==bearing.hunt.target(mode).id,"Switch to another known bounty")
	tap(KEY_ESCAPE)

func pin_priority():
	var lock = run.record.gates.get_site("story-1")
	mode.arrive(lock.area,lock.pos)
	mode.interact(run.map.closest(run.pos))
	tap(KEY_L)
	check(bearing.lead.id==lock.id and not bearing.hunt.area,"Gate lead replaces a bounty immediately")
	mode.arrive(Sector.DRIFT)
	tap(KEY_TAB)
	check(chart.marked=="gate-lead","Unknown gate has a temporary signal")
	click(Wanted.badge_pos(2))
	tap(KEY_Q)
	check(bearing.hunt.area==2 and not bearing.lead.active() and not chart.pins.any(func(p): return p.id=="gate-lead"),"A bounty removes a synthetic gate lead")
	tap(KEY_ESCAPE)
	tap(KEY_TAB)
	click(marker("0").box.get_center())
	bearing.update(mode)
	check(bearing.id=="0" and bearing.hunt.area==2,"Temporary courses take priority without replacing a hunt")
	mode.stop()
	bearing.update(mode)
	check(bearing.title=="Cinder Maru","Hunt resumes after the detour")

func follow_hunt():
	var record = run.record
	mode.arrive(Sector.MERCY)
	record.taken["2/boss"] = true
	record.taken["3/boss"] = true
	mode.arrive(Sector.REACH)
	record.taken["4/officer"] = true
	mode.arrive(Sector.COURT)
	mode.arrive(Sector.CINDER)
	tap(KEY_TAB)
	# From the Maru all other destinations share the same exit marker.
	for zone in [3,4,5]:
		click(Wanted.badge_pos(zone))
		tap(KEY_Q)
		check(bearing.hunt.area==zone and bearing.hunt.target(mode).to==Sector.DRIFT,"Disambiguate the common exit for "+Sector.NAMES[zone])
	tap(KEY_ESCAPE)
	for area in [Sector.DRIFT,Sector.REACH,Sector.COURT]:
		var gate = bearing.hunt.target(mode)
		check(gate.to==area,"Correct next hop to "+Sector.NAMES[area])
		run.pos = gate.pos
		mode.interact(gate)
		check(run.map.area==area and bearing.hunt.area==5,"Bounty survives transfer")
	bearing.update(mode)
	check(bearing.id==run.map.officer(),"Pryce takes priority behind a sealed bridge")
	tap(KEY_TAB)
	chart.preview_course(panel,chart.pins[chart.index])
	check(chart.contact()==5 and chart.preview.id==run.map.officer(),"Judge Tern's card remains visible while routing to the key")
	tap(KEY_ENTER)
	check(clear_route() and run.path.back()==Sector.LOCKS[5] and not bearing.tracked,"No accidental local pin on a locked route")
	mode.stop()
	record.taken["5/officer"] = true
	run.map.layout()
	bearing.update(mode)
	check(bearing.id==Pursuit.id(5),"Opening the bridge restores the hunt")
	mode.arrive(Sector.PORT)
	mode.anchor = {"area":Sector.CINDER,"pos":Sector.START[2]}
	tap(KEY_TAB)
	check(chart.contact()==5 and chart.pins[chart.index].title=="Waypoints","A hunt in port highlights Waypoints")
	tap(KEY_ENTER)
	check(panel.panel=="jumps" and panel.selected==4 and bearing.waypoint(mode)==5,"Recommend High Court over an older beacon")
	tap(KEY_ENTER)
	check(run.map.area==5 and bearing.hunt.target(mode)==run.pursuit.leader,"Waypoint arrival picks up the current patrol")
	bearing.hunt.clear()

func sector_routes():
	var record = run.record
	var all = {}
	for site in record.gates.catalog():
		all[site.id] = false
	record.gates.decode(all)
	for zone in [1,2,3]:
		record.lantern.open(zone)
	for zone in Intel.AREAS:
		for text in [Wanted.TACTICS[zone],Wanted.LOGS[zone]]:
			check(mode.radio.wrap_lines(panel,text,376,18).size()<=2,"Dossier text fits "+Pursuit.NAMES[zone])
		for cycle in [0,1,2,3,4,37]:
			record.cycle = cycle
			mode.arrive(zone)
			var leader = run.pursuit.leader
			check(bearing.hunt.start(mode,zone),"Select "+leader.title)
			tap(KEY_TAB)
			var captain = marker(leader.id)
			check(chart.contact()==zone and captain.box.has_area() and chart.at(captain.box.get_center())==chart.index,"Chart label selects "+leader.title)
			chart.preview_course(panel,captain)
			check(chart.preview==leader and chart.route and chart.route.back()==leader.pos,"Tracked route ends at "+leader.title)
			tap(KEY_ENTER)
			var stop = run.path.back()
			var distance = stop.distance_to(leader.home)
			var reach = Pursuit.HOLD_RANGE if run.map.inside() else Pursuit.RANGE
			check(clear_route() and not mode.waypoint and run.map.clear_ray(stop,leader.pos),"Reach the pilot through the current bulkhead layout")
			check(distance<=reach and distance>leader.radius+70,"Avoid ramming the captain at the end of a course")
			mode.stop()
			bearing.hunt.clear()
	record.cycle = 0

func gauntlet_history():
	# PT69 and PT70 stored a sighting or a flight, never a world position.
	# Both map to the new berth. Approaching it must not wake Judge Tern.
	for cycle in 130:
		var flown = cycle%2==1
		var record = Record.decode({"cycle":cycle,"visited":63,"gates":{"gauntlet":flown}})
		var map = Sector.new()
		map.build(Sector.COURT,record)
		var pos = Sector.START[Sector.COURT]
		var fresh = record.gates.scan(map,pos)
		var gates = map.sites.filter(func(site): return site.id=="gauntlet")
		check(not fresh and gates.size()==1 and record.gates.encode().gauntlet==flown,"Retain Gauntlet history on warrant "+str(cycle))
		var dest = gates[0].pos
		check(map.route(pos,dest).is_empty(),"The bridge key still gates Gauntlet")
		record.taken[map.officer()] = true
		map.layout()
		var clear = map.passable(dest,Sector.RADIUS)
		var home = Pursuit.POINTS[Sector.COURT]
		for point in map.route(pos,dest):
			var closest = Geometry2D.get_closest_point_to_segment(home,pos,point)
			clear = clear and map.clear_ray(pos,point,20) and closest.distance_to(home)>Pursuit.HOLD_RANGE
			pos = point
		check(clear and pos==dest and map.closest(pos)==gates[0],"Safe approach on warrant "+str(cycle))

func claim_bounties():
	var record = run.record
	for zone in Intel.AREAS:
		mode.arrive(zone)
		var key = Pursuit.id(zone)
		var part = Rewards.preview(zone,record.cycle,mode.gear)
		var earnings = mode.gear.scrap
		var leader = run.pursuit.leader
		bearing.hunt.start(mode,zone)
		run.pursuit.engage(run)
		run.hit(leader,999999)
		tick(1)
		bearing.update(mode)
		check(record.taken.has(key) and not bearing.hunt.area and bearing.id!=key,"Defeat clears the hunt and restores guidance")
		check(mode.gear.scrap-earnings==Rewards.pay(zone) and Rewards.recovered(mode.gear,zone),"Payout equals the preview")
		var got = mode.gear.cargo.filter(func(it): return it and it.get("bounty")==zone)
		check(got.size()==1 and got[0].level==part.level and got[0].affix==part.affix,"Awarded item matches the dossier")
		mode.arrive(zone)
		check(not run.pursuit.leader and not bearing.hunt.start(mode,zone),"No repeat encounter for "+key)
		tap(KEY_TAB)
		click(Wanted.badge_pos(zone))
		check(chart.contact()==zone and chart.index<0 and not chart.pins.any(func(p): return p.id==key),"Completed dossier has no flight target")
		tap(KEY_Q)
		check(not chart.contact() and not bearing.hunt.area,"Paid cards return to evidence without pinning")
		tap(KEY_ESCAPE)
	var restored = Gear.new()
	check(restored.restore(path) and Intel.count(restored.arcade)==5,"All five payouts survive a real save and restore")
	record.taken["5/boss"] = true
	mode.arrive(Sector.PORT)
	panel.open("reset")
	tap(KEY_ENTER)
	check(Intel.count(record)==0 and not bearing.hunt.area and not Intel.roster(mode),"New warrant clears the roster")
	mode.arrive(Sector.DRIFT)
	check(run.pursuit.leader and run.pursuit.leader.dormant,"Fresh patrol waits on the next warrant")
