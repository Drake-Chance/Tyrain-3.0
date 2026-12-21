extends "res://tests/arcade.gd"

# Use the live map and input handlers, counting requests for flight paths.
class MeteredMap extends Sector:
	var requests = 0
	func route(a,b):
		requests += 1
		return super.route(a,b)

var chart
var bearing

func tap(code):
	press(code)
	press(code,false)

func pad(id):
	var event = InputEventJoypadButton.new()
	event.button_index = id
	for down in [true,false]:
		event.pressed = down
		game._input(event)

func right_click(p):
	var event = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.position = p
	event.pressed = true
	game._input(event)

func marker(key):
	return chart.pins[chart.pins.find_custom(func(pin): return pin.id==key)]

func edge_click():
	bearing.locate(panel)
	check(bearing.marker.has_area() and bearing.safe(bearing.marker,bearing.exclusions(panel)),"Clickable clear bearing for "+bearing.title)
	click(bearing.marker.get_center())

func clear_route():
	var start = run.pos
	for p in run.path:
		if not run.map.clear_ray(start,p,20):
			return false
		start = p
	return not run.path.is_empty()

func controls():
	tap(KEY_ENTER)
	tap(KEY_ENTER)
	check(run.map.area==Sector.PORT and panel.panel=="","Fresh case opens in Breakwater")
	tap(KEY_TAB)
	check(chart.pins[0].goal.to==4,"First port suggestion is Waypoints")
	click(chart.pins[0].box.get_center())
	check(panel.panel=="jumps","Clicking a port service label opens it")
	tap(KEY_ENTER)
	bearing.update(mode)
	check(run.map.area==Sector.DRIFT and bearing.title=="Cinder Maru","First objective is a freighter")
	check(mode.radio.left>0 and mode.radio.text.contains("Rift"),"First solo jump introduces the gate on the radio")
	check(run.notice_time>0 and run.noticed.contains("The Rift") and run.record.gates.found().size()==1,"Only The Rift has a discovery prompt")
	var blocked = bearing.exclusions(panel)
	var entry = bearing.place(mode.CENTER,bearing.direction,Vector2(225,40),blocked)
	check(entry.has_area() and bearing.safe(entry,blocked),"First objective stays clear of both jump hints and the mini-map")
	check(is_equal_approx(bearing.distance,run.pos.distance_to(Vector2(-1500,-485))),"Open space distance is direct")
	pad(JOY_BUTTON_BACK)
	check(panel.panel=="map" and chart.index<0,"Unfocused map opens on current objective")
	pad(JOY_BUTTON_DPAD_RIGHT)
	check(chart.index==0 and chart.pins[0].id==bearing.id,"First D-pad press selects objective")
	pad(JOY_BUTTON_X)
	var old = bearing.id
	check(bearing.tracked==old and panel.panel=="map","Pad pins a destination without leaving the chart")
	pad(JOY_BUTTON_X)
	check(bearing.tracked=="","Pad can release a pin")
	var gate = marker("0")
	right_click(gate.box.get_center())
	check(chart.pins[chart.index].id==gate.id and bearing.tracked==gate.id and not mode.focus,"Right click pins the displayed gate, without aiming")
	tap(KEY_ESCAPE)
	bearing.update(mode)
	check(bearing.id==gate.id and bearing.distance==267.0,"The selected gate overrides the suggested destination")
	pad(JOY_BUTTON_BACK)
	check(chart.pins[chart.index].id==gate.id,"Active pin keeps focus across map visits")
	click(chart.PIN.get_center())
	check(bearing.tracked=="","Click releases the pin")
	var motion = InputEventMouseMotion.new()
	motion.relative = Vector2.ONE
	motion.position = gate.point
	game._input(motion)
	check(chart.pins[chart.index].id==gate.id,"Mouse hover focuses a chart symbol")
	tap(KEY_Q)
	check(bearing.tracked==gate.id and run.charge==0,"Pin shortcut does not fire a pulse")
	pad(JOY_BUTTON_A)
	bearing.update(mode)
	check(panel.panel=="" and mode.waypoint.id==gate.id and run.path.back()==gate.world,"Pad flies to the named location")
	tap(KEY_TAB)
	var officer = marker(run.map.officer())
	click(officer.box.get_center())
	bearing.update(mode)
	check(bearing.id==officer.id and bearing.tracked==gate.id,"An explicit course takes priority while preserving the pin")
	mode.navigate(Vector2(375,100))
	bearing.update(mode)
	check(bearing.course=="" and bearing.id==gate.id,"A fresh free-space click leaves the original pin intact")
	tap(KEY_TAB)
	right_click(panel.CHART.position+Vector2(3,3))
	check(bearing.tracked=="","Right click empty space releases a pin")
	click(panel.CHART.get_center())
	check(panel.panel=="" and run.path.back()==Vector2.ZERO,"Clicking free space plots exact coordinates")
	bearing.tracked = gate.id
	mode.arrive(Sector.CINDER)
	check(bearing.tracked=="" and chart.pins.is_empty(),"Leaving a sector drops its pins")

func click_arrivals():
	mode.arrive(Sector.DRIFT)
	bearing.tracked = "0"
	edge_click()
	check(mode.waypoint and mode.waypoint.id=="0" and clear_route(),"Edge click approaches the gate")
	tick(100)
	check(panel.panel=="gate" and game.trip.site.id=="0","Arrival opens the gate briefing")
	tap(KEY_ESCAPE)
	edge_click()
	check(panel.panel=="gate","A nearby bearing interacts immediately")
	tap(KEY_ESCAPE)
	run.record.taken["2/officer"] = true
	run.record.taken["2/boss"] = true
	mode.arrive(Sector.CINDER)
	edge_click()
	check(mode.waypoint and mode.waypoint.kind=="exit" and clear_route(),"A completed deck offers a route to its exit")
	tick(100)
	check(run.map.area==Sector.DRIFT and not mode.waypoint and bearing.tracked=="","Arrival lands in Drift and resets local navigation")

func bends():
	run.record.taken.clear()
	mode.arrive(Sector.CINDER)
	run.pos = Vector2(-1285,0)
	bearing.locate(panel)
	check(bearing.turn.size()>2 and bearing.turn[1]==bearing.route.front()+mode.offset(),"A clear bend marks its exact turning point")
	edge_click()
	bearing.locate(panel)
	check(clear_route() and bearing.turn.is_empty(),"Autopilot draws its own route without duplicate arrows")
	mode.stop()
	run.record.taken[run.map.officer()] = true
	run.map.layout()
	click(bearing.marker.get_center())
	check(run.path.is_empty(),"An officer defeated between paint and input cannot send the pilot to the old screen coordinates")

func navigation():
	for area in [Sector.CINDER,Sector.MERCY,Sector.COURT]:
		for cycle in [0,1,2,37]:
			run.record.cycle = cycle
			run.record.taken.clear()
			mode.arrive(area)
			var map = run.map
			var deck = Sector.NAMES[area]+" / "+str(cycle)
			map.requests = 0
			for i in 120:
				bearing.update(mode)
			check(map.requests<=1 and bearing.id==map.officer(),"Static objective reuses the flight graph on "+deck)
			pad(JOY_BUTTON_BACK)
			var flagship = marker(map.boss())
			right_click(flagship.point)
			var requests = map.requests
			for frame in 60:
				chart.preview_course(panel,flagship)
			check(map.requests-requests==1,"Chart reuses the selected preview on "+deck)
			check(chart.preview.id==map.officer() and chart.route.back()==Sector.LOCKS[area],"Sealed preview ends at the key holder on "+deck)
			pad(JOY_BUTTON_A)
			check(run.path.back()==Sector.LOCKS[area] and bearing.tracked==map.boss(),"Confirm routes to the key holder on "+deck)
			mode.stop()
			bearing.update(mode)
			check(bearing.id==map.officer() and bearing.tracked==map.boss(),"Key overrides the destination without losing the pin on "+deck)
			edge_click()
			check(clear_route() and run.path.back()==Sector.LOCKS[area],"Edge click on a sealed bridge goes through the open hatches on "+deck)
			mode.stop()
			run.path = [Vector2(1600,0)]
			bearing.hold_course(mode,map.boss())
			check(run.path.is_empty(),"Reject a stale direct course through the bridge on "+deck)
			for sealed in [true,false]:
				if not sealed:
					run.record.taken[map.officer()] = true
					map.layout()
					run.pos = Sector.START[area]
					edge_click()
					check(clear_route() and run.path.back()==Vector2(1600,0),"The unlocked edge route ends on the bridge on "+deck)
					mode.stop()
				for k in 15:
					if sealed and k%5==4:
						continue
					run.pos = map.paths.get_point_position(k)
					bearing.update(mode)
					var target = Sector.LOCKS[area] if sealed else Vector2(1600,0)
					var start = run.pos
					var distance = 0.0
					var clear = true
					for p in bearing.route:
						clear = clear and map.clear_ray(start,p,20)
						distance += start.distance_to(p)
						start = p
					var note = "%s room %d"%[deck,k]
					check(clear and start==target and is_equal_approx(bearing.distance,distance),"Wall-safe distance for "+note)
					check(bearing.direction==run.pos.direction_to(bearing.route.front()),"Arrow points at the next turn for "+note)
			run.record.taken[map.boss()] = true
			bearing.update(mode)
			check(bearing.tracked=="" and bearing.title==Sector.NAMES[Sector.REACH if area==5 else Sector.DRIFT],"Defeating the pinned boss restores exit guidance on "+deck)

func objectives():
	run.record.taken.clear()
	mode.arrive(Sector.DRIFT)
	for x in [500,1,-10,-75]:
		run.pos.x = x
		bearing.update(mode)
		check(bearing.title=="Blue Mercy","Crossing the center line does not thrash the suggestion")
	run.pos.x = -1550
	bearing.update(mode)
	check(bearing.title=="Cinder Maru","Approaching either freighter locks its approach")
	run.record.taken["2/boss"] = true
	bearing.update(mode)
	check(bearing.title=="Blue Mercy","One recovered log always directs to the missing log")
	run.record.taken["3/boss"] = true
	bearing.update(mode)
	check(bearing.title=="Crown Reach","Both logs unlock northward guidance")
	mode.arrive(Sector.REACH)
	bearing.update(mode)
	check(bearing.id==run.map.officer(),"Marshal Pell is the last gatekeeper")
	run.record.taken[run.map.officer()] = true
	bearing.update(mode)
	check(bearing.title=="High Court","After the Marshal, steer to the Court")
	run.record.taken["5/boss"] = true
	bearing.update(mode)
	check(bearing.title=="Picket Drift","After the broadcast, point home")
	for area in [2,3,5]:
		run.record.taken["%d/officer"%area] = true
	var home = ["Case file","Breakwater","Picket Drift","Picket Drift","Picket Drift","Crown Reach"]
	for area in home.size():
		mode.arrive(area)
		bearing.update(mode)
		var note = " after the broadcast in "+Sector.NAMES[area]
		check(bearing.title==home[area] and bearing.route,"Guide to "+home[area]+note)
		tap(KEY_TAB)
		check(chart.pins.front().id==bearing.id,"First chart target matches flight"+note)
		tap(KEY_ESCAPE)

func gate_leads():
	run.record.taken.clear()
	var gates = run.record.gates
	gates.decode({"story-1":false})
	var lock = gates.get_site("story-1")
	var next = gates.get_site("story-0")
	mode.arrive(Sector.CINDER)
	check(bearing.lead.start(mode,lock),"Known locked gate offers a lead")
	edge_click()
	check(mode.waypoint and mode.waypoint.to==Sector.DRIFT and clear_route(),"Cross-sector lead steers to the west exit")
	tick(100)
	bearing.update(mode)
	check(run.map.area==Sector.DRIFT and bearing.lead.active(),"A lead survives the physical sector transition")
	check(bearing.id=="gate-lead" and not gates.known(next.id),"A signal does not chart a gate on the pilot's behalf")
	pad(JOY_BUTTON_BACK)
	var lead_pin = chart.pins[chart.index]
	check(lead_pin.id==chart.marked and lead_pin.goal==null and lead_pin.world==next.pos,"Map focuses an uninteractable signal at its true coordinates")
	pad(JOY_BUTTON_X)
	check(not bearing.lead.active() and not chart.pins.any(func(p):return p.id=="gate-lead"),"Pad unpin removes a synthetic signal immediately")
	tap(KEY_ESCAPE)
	bearing.lead.start(mode,lock)
	edge_click()
	check(not mode.waypoint and clear_route() and run.path.back()==next.pos,"Bearing click on a signal only plots flight")
	mode.stop()
	tap(KEY_TAB)
	pad(JOY_BUTTON_A)
	check(not mode.waypoint and clear_route() and run.path.back()==next.pos,"Chart confirmation also leaves discovery to the pilot")
	mode.stop()
	run.pos = next.pos+Vector2.UP*150
	mode.scan()
	bearing.update(mode)
	check(bearing.id==next.id and gates.known(next.id),"Line of sight replaces an unknown signal with the actual gate")
	tap(KEY_TAB)
	check(chart.marked==next.id and chart.pins[chart.index].goal.id==next.id and not chart.pins.any(func(p):return p.id=="gate-lead"),"Revealed gate has a single active pin")
	var other = chart.pins.front()
	right_click(other.box.get_center())
	check(not bearing.lead.active() and bearing.tracked==other.id and chart.marked==other.id,"A different local pin replaces a cross-sector lead")
	tap(KEY_ESCAPE)
	mode.arrive(Sector.PORT)
	bearing.lead.start(mode,lock)
	mode.anchor = {"area":Sector.CINDER,"pos":Sector.START[2]}
	tap(KEY_TAB)
	check(chart.pins[chart.index].title=="Waypoints" and chart.pins[chart.index].id==chart.marked,"The lead highlights Waypoints in port")
	pad(JOY_BUTTON_A)
	check(panel.panel=="jumps" and panel.selected==0,"A tracked lead opens the correct departure rather than a prior beacon")
	tap(KEY_ESCAPE)
	tap(KEY_TAB)
	click(chart.PIN.get_center())
	check(not bearing.lead.active() and chart.marked=="","Unpin button clears a lead on an ordinary service")
	tap(KEY_ESCAPE)

func chart_layout():
	run.record.taken.clear()
	var known = {}
	for gate in run.record.gates.catalog():
		known[gate.id] = false
	run.record.gates.decode(known)
	for area in Sector.NAMES.size():
		if area in [1,2,3]:
			run.record.lantern.open(area)
		mode.arrive(area)
		bearing.update(mode)
		check(bearing.id!="" and not bearing.id.begins_with("lantern-") and bearing.id not in known and not bearing.id.ends_with("witness"),"No optional automatic objectives in "+Sector.NAMES[area])
		tap(KEY_TAB)
		var boxes = []
		for i in chart.pins.size():
			var pin = chart.pins[i]
			if pin.box.has_area():
				check(panel.CHART.encloses(pin.box) and chart.at(pin.box.get_center())==i,"Clickable label for "+pin.title)
				check(bearing.safe(pin.box,boxes),"No label overlap at "+pin.title)
				boxes.append(pin.box)
			chart.preview_course(panel,pin)
			check(chart.preview and chart.route and chart.route.back()==chart.preview.pos,"Reachable chart preview for "+pin.title)
		if area in [1,2,3]:
			var key = "lantern-%d"%area
			right_click(marker(key).box.get_center())
			tap(KEY_ESCAPE)
			bearing.update(mode)
			check(bearing.id==key and bearing.route.back()==mode.lantern.target(mode),"Optional rescue can be tracked in "+Sector.NAMES[area])
			for n in 3:
				run.record.lantern.mark(area,n)
			bearing.update(mode)
			check(bearing.id!=key and bearing.tracked=="","Completing rescue clears its pin")
		elif area==5:
			right_click(marker("5/witness").box.get_center())
			tap(KEY_ESCAPE)
			bearing.update(mode)
			check(bearing.id=="5/witness","Pilot can opt into witness recovery")

func rails():
	mode.arrive(Sector.DRIFT)
	mode.controller = false
	bearing.locate(panel)
	var prev = bearing.marker
	mode.mouse = prev.get_center()
	run.pos.x -= 30
	bearing.locate(panel)
	check(bearing.marker==prev,"A mouse target stays still while the ship drifts")
	run.pos.x = 300
	bearing.locate(panel)
	check(bearing.marker!=prev and bearing.title=="Blue Mercy","Changing objective releases the old mouse target")
	mode.arrive(2)
	mode.radio.left = 1
	run.tell("Testing")
	mode.recall = 1
	var blocked = bearing.exclusions(panel)
	check(mode.radio.LINK.grow(8) in blocked,"Radio callouts reserve their area")
	for i in 72:
		var heading = Vector2.from_angle(TAU*i/72.0)
		var marker_rect = bearing.place(mode.CENTER,heading,Vector2(212,40),blocked)
		check(marker_rect.has_area() and bearing.EDGES.encloses(marker_rect) and bearing.safe(marker_rect,blocked),"Clear edge bearing at %d degrees"%(i*5))

func test():
	seed(725)
	path = "user://bearing-%d.json"%Time.get_ticks_usec()
	boot()
	run.map = MeteredMap.new()
	chart = panel.chart
	bearing = chart.bearing
	controls()
	click_arrivals()
	bends()
	navigation()
	objectives()
	gate_leads()
	chart_layout()
	rails()
	game.stop_audio()
	game.free()
	for file in [path,path+".bak",path+".tmp"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	print("%d of %d bearing checks passed"%[checks-failures,checks])
	quit(1 if failures else 0)
