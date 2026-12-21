extends "res://tests/explore_piloting.gd"

const Helm = preload("res://ui/mouse_helm.gd")
const CENTER = Vector2(720,454)

func mouse(p,down):
	var ev = InputEventMouseButton.new()
	ev.position = p
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = down
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	game._input(ev)

func drag(p):
	var ev = InputEventMouseMotion.new()
	ev.position = p
	ev.relative = p-mode.mouse
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT
	game._input(ev)

func clear_lane():
	mode.arrive(Sector.DRIFT,Vector2.ZERO)
	run.enemies.clear()
	mode.transit.finish()

func taps():
	clear_lane()
	var goal = CENTER+Vector2(245,-125)
	mouse(goal,true)
	tick(7)
	var at = run.pos
	mouse(goal,false)
	check(at.x>0 and run.path==[goal-CENTER],"A quick click keeps the original world target")
	tick(50)
	check(run.pos.distance_to(goal-CENTER)<.1,"Camera movement does not move a tapped goal")
	mode.arrive(Sector.DRIFT)
	var site = run.map.sites.filter(func(s):return s.kind=="stargate").front()
	# Approach from the original starting side, clear of the footer.
	var gate = site.pos+mode.offset()
	mouse(gate,true)
	tick(15)
	check(not mode.helm.steering and mode.waypoint==site,"Holding a landmark preserves the approach")
	drag(gate+Vector2(70,0))
	tick(1)
	check(mode.helm.steering and not mode.waypoint and run.path.is_empty(),"Deliberately dragging off a gate breaks the approach")
	mouse(mode.mouse,false)
	mode.arrive(Sector.DRIFT)
	gate = site.pos+mode.offset()
	mouse(gate,true)
	tick(80)
	check(panel.panel=="gate" and not mode.helm.pressed,"Holding over the gate only opens its briefing")
	mouse(gate,false)
	tap(KEY_ESCAPE)
	mode.arrive(Sector.DRIFT,site.pos)
	mouse(CENTER,true)
	tick(17)
	check(panel.panel=="" and mode.helm.nearby,"No instant re-entry from a press over the ship")
	drag(CENTER+Vector2(197,0))
	tick(30)
	mouse(mode.mouse,false)
	check(panel.panel=="" and run.pos.x>150 and not mode.helm.pressed,"Drag off a gate to depart")
	mode.arrive(Sector.DRIFT,site.pos)
	mouse(CENTER,true)
	mouse(CENTER,false)
	check(panel.panel=="gate","Click and release still opens the nearby gate")
	tap(KEY_ESCAPE)

func steer(hz,quiet):
	clear_lane()
	mode.options.values.reduced_motion = quiet
	var dt = 1.0/hz
	mouse(CENTER+Vector2(218,0),true)
	for i in hz*2:
		game._physics_process(dt)
	var distance = run.stats[6]*2
	check(mode.helm.steering and absf(run.pos.x-distance)<1,"Two seconds of sustained thrust at %d Hz"%hz)
	check(run.path.is_empty() and run.speed.x>0,"Steering is independent of pathfinding")
	drag(run.pos+mode.offset())
	var before = run.pos
	for i in hz:
		game._physics_process(dt)
	check(run.pos==before and mode.direction()==Vector2.ZERO,"Holding over the ship brakes during camera recovery")
	drag(CENTER+Vector2(-246,0))
	game._physics_process(dt)
	check(run.pos.x<before.x and run.speed.x<0,"Reversals respond immediately")
	drag(CENTER+Vector2(0,-87))
	game._physics_process(dt)
	check(absf(run.speed.y+run.stats[6]*.5)<1,"Half throttle at the middle of the active range")
	drag(CENTER)
	before = run.pos
	for i in hz:
		game._physics_process(dt)
	check(run.pos==before and run.speed==Vector2.ZERO,"No drift at screen center")
	mouse(CENTER,false)
	check(not mode.helm.steering and mode.direction()==Vector2.ZERO,"Release ends mouse control")
	for i in hz:
		game._physics_process(dt)
	check(run.pos==before and not run.path,"Release never restores an old destination")

func takeover():
	clear_lane()
	mouse(CENTER+Vector2(-210,0),true)
	drag(CENTER+Vector2(150,-186))
	tick(1)
	check(run.speed.x>0 and run.speed.y<0,"Dragging before the timer redirects on the very next tick")
	tap(KEY_SHIFT)
	check(run.blink>0 and run.dashed.dot(mode.helm.command)>.99,"Dash follows the held pointer")
	tick(16)
	right_mouse(mode.mouse,true)
	check(mode.focus and mode.helm.steering,"Manual fire can join steering")
	press(KEY_D)
	tick(2)
	check(not mode.helm.pressed and mode.focus and run.speed.x>0 and run.speed.y==0,"Keyboard takes over motion without canceling mouse fire")
	press(KEY_D,false)
	right_mouse(mode.mouse,false)
	mouse(mode.mouse,false)
	mouse(CENTER+Vector2(220,0),true)
	tick(15)
	analog(JOY_AXIS_LEFT_Y,-1)
	tick(1)
	check(mode.controller and not mode.helm.pressed and run.speed.y<0,"Controller movement takes over")
	analog(JOY_AXIS_LEFT_Y,0)
	mouse(mode.mouse,false)
	mouse(CENTER+Vector2(-220,0),true)
	tick(14)
	game.pause_on_blur()
	tap(KEY_ESCAPE)
	var at = run.pos
	tick(15)
	check(run.pos==at and not mode.helm.pressed,"Losing focus cannot leave steering latched")
	mouse(mode.mouse,false)
	mouse(panel.MAP.get_center(),true)
	drag(panel.CHART.get_center())
	mouse(mode.mouse,false)
	check(panel.panel=="map" and not mode.helm.pressed,"Presses originating on the HUD never move the ship")
	tap(KEY_ESCAPE)

func deck():
	# On this deck the plotted route initially heads west. A held pointer
	# east of the ship must never let the plotter fly west for a few ticks.
	var start = Vector2(-1263.41,-78.90)
	var dest = Vector2(-797.36,-183.60)
	var p = CENTER+dest-start
	run.record.cycle = 3
	mode.arrive(Sector.MERCY,start)
	run.enemies.clear()
	run.scenery.clear()
	var plot = run.map.route(start,dest)
	check(plot.size()>1 and plot.front().x<start.x,"Repro detour starts in the opposite direction")
	mouse(p,true)
	tick(6)
	check(run.pos==start and not run.path,"No wrong-way thrust while waiting for a tap")
	mouse(p,false)
	check(run.path.size()==plot.size() and run.path.back().distance_to(dest)<.01,"Tap follows the detour on release")
	mouse(p,true)
	tick(15)
	check(mode.helm.steering and run.pos.x>start.x and not run.path,"Hold steers toward the pointer instead")
	mouse(p,false)
	check(not run.path,"Releasing a hold discards the detour")
	run.record.cycle = 0
	mode.arrive(Sector.CINDER,Vector2(980,0))
	run.enemies.clear()
	run.scenery.clear()
	mouse(CENTER+Vector2(310,0),true)
	tick(100)
	check(run.pos.x<1176 and run.map.passable(run.pos,20),"Held steering cannot bypass a sealed bridge")
	var before = run.pos
	drag(CENTER+Vector2(230,164))
	tick(10)
	check(run.pos.y>before.y and run.pos.x<1176,"A diagonal command slides along the wall")
	mode.arrive(Sector.PORT)
	check(not mode.helm.pressed and mode.direction()==Vector2.ZERO,"Changing zones cancels the hold")
	mouse(mode.mouse,false)

func test():
	seed(727)
	path = "user://mouse-%d.json"%Time.get_ticks_usec()
	boot()
	game.gear.arcade.enter(game.gear)
	mode.start()
	taps()
	for hz in [30,60,120]:
		for quiet in [false,true]:
			steer(hz,quiet)
	takeover()
	deck()
	game.stop_audio()
	game.free()
	for file in [path,path+".new"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	print("%d of %d mouse flight checks passed"%[checks-failures,checks])
	quit(int(failures>0))
