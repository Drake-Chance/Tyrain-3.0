extends "res://tests/expedition.gd"

func analog(axis,value,id=0):
	var event = InputEventJoypadMotion.new()
	event.device = id
	event.axis = axis
	event.axis_value = value
	game._input(event)

func right_mouse(p,down):
	var event = InputEventMouseButton.new()
	event.position = p
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = down
	game._input(event)

func fire_controls():
	var initial = run.salvos
	run.safe_entry = false
	run.charge = 0
	run.cooldown.fill(0)
	for bad in run.enemies:
		bad.engaged = false
	run.enemies[0].pos = run.pos+Vector2(180,0)
	game.options.values.auto_fire = false
	analog(JOY_AXIS_LEFT_X,.55)
	tick(5)
	check(run.salvos==initial,"Auto off stays off with a controller")
	analog(JOY_AXIS_LEFT_X,0.0)
	analog(JOY_AXIS_TRIGGER_RIGHT,.77)
	tick(4)
	check(mode.trigger and run.salvos>initial,"Right trigger fires on a visible target")
	analog(JOY_AXIS_TRIGGER_RIGHT,.4)
	check(mode.trigger,"Pressure wobble does not chatter")
	analog(JOY_AXIS_TRIGGER_RIGHT,.05)
	check(not mode.trigger,"Release trigger to stop")
	analog(JOY_AXIS_RIGHT_Y,-1.0)
	tick(16)
	check(mode.focus and run.face.y<-.999 and mode.aim_at().y<0,"Right stick redirects shots independently of travel")
	analog(JOY_AXIS_RIGHT_X,.93)
	tick(1)
	var aim = mode.aim_at()
	check(aim.x>0 and aim.y<0 and mode.mouse.y>80 and mode.mouse.x<1440,"Diagonal sight stays inside the view")
	analog(JOY_AXIS_RIGHT_Y,.03)
	analog(JOY_AXIS_RIGHT_X,.02)
	tick(1)
	check(not mode.focus and mode.aim_at()==Vector2.ZERO,"Resting stick releases manual aim")
	right_mouse(Vector2(996,423),true)
	check(mode.focus and not mode.controller and mode.aim_at().x>0,"Mouse takes over and changes button hints")
	right_mouse(Vector2(996,423),false)
	check(not mode.focus,"Right mouse releases focus")
	tap(KEY_F)
	check(game.options.values.auto_fire,"F enables automatic fire")
	tap(KEY_F)
	check(not game.options.values.auto_fire,"F disables automatic fire")
	analog(JOY_AXIS_RIGHT_X,-1)
	analog(JOY_AXIS_TRIGGER_RIGHT,.98)
	game.controls.connection(0,false)
	check(panel.panel=="pause" and not mode.focus and not mode.trigger and not mode.controller,"Disconnect pauses and releases fire")

func settings():
	var position = run.pos
	var lives = run.hull
	var zone = run.map.area
	var markers = run.map.sites.duplicate(true)
	var fleet = run.enemies.duplicate(true)
	var time = mode.radio.left
	tap(KEY_S)
	check(game.trip.state==game.trip.State.OPTIONS and game.front.page==game.Frontend.Page.OPTIONS and game.front.visible,"Open settings from pause")
	tick(45)
	check(run.pos==position and run.hull==lives and run.map.area==zone and run.map.sites==markers and run.enemies==fleet and mode.radio.left==time,"Settings freeze live flight and radio")
	tap(KEY_F)
	tap(KEY_ESCAPE)
	check(not game.trip.active() and mode.visible and panel.panel=="pause" and not game.front.visible,"Back returns to Explore pause")
	check(game.options.values.auto_fire,"Setting applied")
	pad(JOY_BUTTON_X)
	check(game.front.visible and game.trip.active(),"Pad X opens settings")
	pad(JOY_BUTTON_B)
	check(mode.visible and panel.panel=="pause","Pad B returns to pause")
	click(panel.OPTIONS.get_center())
	check(game.front.visible and game.trip.active(),"Pointer opens settings")
	click(game.front.BACK.get_center())
	check(mode.visible and panel.panel=="pause" and run.map.area==zone,"Pointer returns to same area")
	tap(KEY_ESCAPE)
	check(panel.panel=="" and mode.radio.left==time,"Resume from original spot")

func test():
	seed(1020)
	path = "user://piloting-%d.json"%Time.get_ticks_usec()
	boot()
	tap(KEY_ENTER)
	tap(KEY_ENTER)
	check(not mode.transit.active(mode),"No arrival curtain at first boot")
	pad(JOY_BUTTON_START)
	var level = game.difficulty
	pad(JOY_BUTTON_Y)
	check(game.difficulty==(level+1)%4 and panel.panel=="pause","Port difficulty on pad")
	game.set_option("difficulty",level)
	pad(JOY_BUTTON_A)
	mode.jump(1)
	check(mode.transit.active(mode) and mode.transit.scale_for(mode)<1.0,"Launch with a short acceleration")
	var origin = run.pos
	press(KEY_D)
	tick(1)
	press(KEY_D,false)
	check(run.pos.x>origin.x and mode.transit.active(mode),"Immediate steering during launch")
	var reading = mode.radio.left
	check(reading>0,"First approach radio")
	tap(KEY_TAB)
	tick(80)
	check(not mode.transit.active(mode) and mode.radio.left==reading,"Map interrupts animation and keeps reading time")
	tap(KEY_TAB)
	tick(1)
	check(mode.radio.left<reading,"Resume transmission")
	mode.arrive(2)
	check(mode.transit.collar and mode.transit.active(mode),"Boarding through airlock")
	game.options.values.reduced_motion = true
	check(mode.transit.scale_for(mode)==1.0,"Reduced motion preserves ship scale")
	game.options.values.reduced_motion = false
	tick(40)
	check(not mode.transit.active(mode) and mode.transit.scale_for(mode)==1.0,"No residual scaling")
	mode.arrive(1)
	check(mode.radio.left==0,"No repeated introductions")
	game.options.values.stick_deadzone = 10
	analog(JOY_AXIS_LEFT_X,.62)
	analog(JOY_AXIS_LEFT_X,.32)
	check(mode.direction()==Vector2.ZERO,"Respect wide dead zone")
	game.options.values.stick_deadzone = 0
	check(mode.direction().x>.23 and mode.direction().x<.25,"Respect narrow dead zone and remap the range")
	analog(JOY_AXIS_LEFT_X,1.0)
	analog(JOY_AXIS_LEFT_Y,-1.0)
	check(is_equal_approx(mode.direction().length(),1.0),"Clamp diagonal speeds")
	analog(JOY_AXIS_LEFT_X,0.0)
	analog(JOY_AXIS_LEFT_Y,0.0)
	analog(JOY_AXIS_LEFT_X,.3,1)
	check(mode.direction()==Vector2.ZERO and game.controls.device==0,"Ignore idle second stick jitter")
	mode.radio.call_in(mode,mode.lantern.CALLS[1])
	fire_controls()
	settings()
	game.free()
	print("%d of %d free flight control checks passed"%[checks-failures,checks])
	quit(1 if failures else 0)
