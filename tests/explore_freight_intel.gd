extends "res://tests/explore_bearing.gd"

const Card = preload("res://ui/freight_intel.gd")
const Freight = preload("res://world/freight.gd")

func test():
	seed(773)
	path = "user://freight-intel-%d.json"%Time.get_ticks_usec()
	boot()
	game.gear.arcade.enter(game.gear)
	mode.start()
	chart = panel.chart
	bearing = chart.bearing
	mode.options.values.auto_fire = false
	discover()
	controls_and_priority()
	for zone in [Sector.DRIFT,Sector.REACH]:
		intercept(zone)
	game.stop_audio()
	game.free()
	for file in [path,path+".bak",path+".new"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	print("%d of %d freight intel checks passed"%[checks-failures,checks])
	quit(int(failures>0))

func discover():
	mode.jump(Sector.DRIFT)
	tap(KEY_TAB)
	check(not run.convoy.hauler and not chart.pins.any(func(item): return item.entity.get("freight",false)),"Fresh Drift has no convoy")
	check(chart.index<0 and chart.pins[0].title=="Cinder Maru","First objective remains a freighter")
	tap(KEY_ESCAPE)
	mode.arrive(Sector.CINDER)
	run.record.taken["2/boss"] = true
	mode.arrive(Sector.DRIFT)
	var c = run.convoy
	var e = c.hauler
	tap(KEY_TAB)
	check(chart.index<0 and not chart.freight_target() and chart.pins[0].title=="Blue Mercy","Case still comes first with cargo in range")
	var item = marker(Freight.id(Sector.DRIFT))
	check(item.title==Freight.name_of(Sector.DRIFT) and not item.goal and item.entity==e,"Cargo is an enemy course without an automatic interaction")
	check(chart.pins.filter(func(p): return p.entity.get("freight",false) or p.entity.get("guard_ship",false)).size()==1,"One label per convoy")
	chart.hover(item.box.get_center())
	check(chart.freight_target()==e and not chart.contact() and not chart.bridge_target(),"Hover inspects cargo without opening a bounty")
	chart.preview_course(panel,item)
	check(chart.route.back()==e.pos,"Preview to the actual hull")
	right_click(item.point)
	check(bearing.tracked==e.id and not c.tracked and not mode.focus,"Right click pins a passive signal")
	tap(KEY_ESCAPE)
	var start = run.pos
	tick(40)
	bearing.update(mode)
	check(bearing.id==e.id and bearing.route.back()==e.pos and item.world!=e.pos,"Pin follows the moving target")
	check(run.pos==start and not c.tracked and not c.active,"Inspecting a convoy never steers or activates it")
	edge_click()
	check(c.tracked and bearing.intercepting and run.path and not mode.waypoint,"A bearing click begins trailing the hull")
	var old = bearing.course_end
	tick(8)
	check(old!=bearing.course_end and clear_route(),"Moving course updates its destination")
	press(KEY_A)
	tick(1)
	press(KEY_A,false)
	check(not bearing.intercepting and not c.tracked and not run.path and bearing.tracked==e.id,"Manual steering cancels the course but keeps its pin")
	tap(KEY_TAB)
	check(chart.freight_target()==e,"Pinned cargo stays focused on a new map visit")
	click(chart.PIN.get_center())
	check(not bearing.tracked and chart.freight_target()==e,"Pin toggle closes tracking without closing intel")
	tap(KEY_ESCAPE)

func controls_and_priority():
	var c = run.convoy
	var e = c.hauler
	pad(JOY_BUTTON_BACK)
	for i in chart.pins.size():
		pad(JOY_BUTTON_DPAD_RIGHT)
		if chart.freight_target():
			break
	check(chart.freight_target()==e,"Controller can select the convoy")
	pad(JOY_BUTTON_X)
	check(bearing.tracked==e.id and not c.tracked,"Pad pin does not auto-pursue")
	pad(JOY_BUTTON_A)
	check(not panel.panel and c.tracked,"Pad confirmation plots the intercept")
	var stick = InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_Y
	stick.axis_value = -.85
	game._input(stick)
	tick(1)
	check(not c.tracked and not run.path and run.speed.y<0,"Left stick immediately takes the controls")
	stick.axis_value = 0
	game._input(stick)
	pad(JOY_BUTTON_BACK)
	pad(JOY_BUTTON_A)
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	tick(1)
	check(run.blink>0 and not c.tracked and not run.path,"Dash takes the pilot out of autopilot")
	tick(20)
	tap(KEY_TAB)
	right_click(marker(run.pursuit.leader.id).point)
	click(marker(e.id).box.get_center())
	bearing.update(mode)
	check(bearing.id==e.id and bearing.hunt.area==Sector.DRIFT and c.tracked,"A temporary detour preserves an existing bounty")
	mode.navigate(Vector2(109,150))
	bearing.update(mode)
	check(not c.tracked and run.path.back()==Vector2(109,150) and bearing.id==run.pursuit.leader.id,"Pointing elsewhere releases the moving course and restores bounty guidance")
	tap(KEY_TAB)
	right_click(marker(e.id).box.get_center())
	check(not bearing.hunt.area and bearing.tracked==e.id,"A deliberate new pin replaces the bounty")
	tap(KEY_ENTER)
	mode.arrive(Sector.MERCY)
	check(not c.tracked and not bearing.intercepting and not bearing.tracked and not run.path,"Leaving a sector clears local steering and pin")
	var lock = run.record.gates.get_site("story-1")
	mode.arrive(lock.area,lock.pos)
	mode.interact(run.map.closest(run.pos))
	tap(KEY_L)
	mode.arrive(Sector.DRIFT)
	tap(KEY_TAB)
	check(chart.marked=="gate-lead" and bearing.lead.active(),"Lead survives the jump into convoy space")
	right_click(marker(e.id).box.get_center())
	check(not bearing.lead.active() and chart.marked==e.id and chart.freight_target(),"Pinning cargo removes the synthetic gate signal")
	tap(KEY_ESCAPE)
	run.record.taken["3/boss"] = true
	game.options.values.difficulty = 2
	mode.arrive(Sector.DRIFT)
	check(Card.tactics(run.convoy).contains("wake"),"Veteran Drift warns about its armed convoy")
	game.options.values.difficulty = 1
	var all = {}
	for site in run.record.gates.catalog():
		all[site.id] = false
	run.record.gates.decode(all)

func patrol_layout(c):
	var original = c.travel
	for phase in 12:
		c.travel = phase*c.lap/12.0
		c.navigate(.01)
		chart.build(panel)
		var pin = marker(c.hauler.id)
		var i = chart.pins.find(pin)
		check(chart.at(pin.point)==i and chart.at(pin.box.get_center())==i,"Map icon and label stay actionable with every gate visible")
		check(not chart.pins.any(func(other):return other.id!=pin.id and other.box.has_area() and other.box.intersects(pin.box)),"Cargo label does not obscure a neighbouring gate")
	c.travel = original
	c.navigate(.01)

func intercept(zone):
	if zone==Sector.REACH:
		game.gear.equipped[3].level = 8
	mode.arrive(zone)
	var c = run.convoy
	var e = c.hauler
	run.enemies = [e]
	check(Card.tactics(c).contains("wake")==(zone==Sector.REACH),"Pilot encounters wake attacks in Reach")
	c.escorts.clear()
	run.scenery.clear()
	run.invincible = 90
	patrol_layout(c)
	tap(KEY_TAB)
	var item = marker(e.id)
	chart.hover(item.point)
	tap(KEY_Q)
	tap(KEY_ENTER)
	var valid = true
	var close = INF
	var cone = 0
	var last = 0
	for i in 660:
		tick(1)
		bearing.locate(panel)
		close = minf(close,run.pos.distance_to(e.pos))
		valid = valid and run.map.bounds.grow(-26).has_point(bearing.course_end) and bearing.id==e.id and c.tracked
		if c.active and Card.Art.PLAYFIELD.has_point(e.pos+mode.offset()) and bearing.marker.has_area():
			valid = false
		if c.exposed:
			cone += 1
			last = i
	check(c.active and valid,"Course follows the convoy through turns without redundant HUD arrows")
	check(close>e.radius+20 and cone>275 and last>=655,"Pilot trails the drives in firing range without ramming")
	var nearby = run.pos
	run.pos = e.pos+Vector2.UP*530 if zone==Sector.DRIFT else e.pos+Vector2.DOWN*530
	bearing.locate(panel)
	check(bearing.marker.has_area() and bearing.id==e.id,"Find a selected convoy after dodging off-screen")
	run.pos = nearby
	var quote = Freight.preview(game.gear,zone)
	check(quote.level==(7 if zone==Sector.REACH else 4),"Cargo card accounts for the level of the fitted part")
	for i in 3:
		if i:
			run.hit(e,999999)
		check(c.disabled==i and mode.radio.wrap_lines(panel,Card.tactics(c),376,18).size()<=2,"Drive phase and tactics fit the panel")
		tap(KEY_TAB)
		check(chart.freight_target()==e and marker(e.id).color==Card.tint(c),"Live cargo remains identifiable through boarding")
		var old = e.pos
		var progress = c.progress
		tick(20)
		check(e.pos==old and c.progress==progress,"Inspecting cargo pauses the chase and the transfer")
		tap(KEY_ENTER)
		tick(20)
	check(c.stage==c.BOARD and c.progress>0 and run.pos.distance_to(e.pos)<=c.tether,"Disabled ship prompts a close approach")
	tick(120)
	bearing.update(mode)
	check(c.claimed and not bearing.intercepting and not c.tracked and not bearing.tracked and bearing.id!=e.id,"Payment ends pursuit and restores case guidance")
	var item_won = game.gear.recent.front()
	check(item_won.slot==quote.slot and item_won.level==quote.level and item_won.freight==zone,"Card predicted the actual cargo")
	mode.arrive(zone)
	tap(KEY_TAB)
	check(not run.convoy.hauler and not chart.pins.any(func(p): return p.id==e.id),"Claimed cargo stays off the map")
	tap(KEY_ESCAPE)
