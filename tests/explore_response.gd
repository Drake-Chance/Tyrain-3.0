extends "res://tests/explore_piloting.gd"

const Lens = preload("res://ui/flight_camera.gd")
const Haptics = preload("res://ui/flight_feedback.gd")

func controls():
	for event in Haptics.EVENTS:
		var silent = Haptics.envelope(event,0)
		check(silent.x==0 and silent.y==0,"Zero fully silences both motors")
		var high = Haptics.envelope(event,10)
		check(high.z>0 and high.z<.25 and maxf(high.x,high.y)<=1,"Finite, bounded vibration")
		for strength in 11:
			var impulse = Haptics.envelope(event,strength)
			check(is_equal_approx(impulse.x,high.x*strength*.1) and is_equal_approx(impulse.y,high.y*strength*.1),"Linear intensity")
	var prefs = game.options
	game.controls.device = 9876
	game.controls.pad = true
	game.feedback.play(game,"shield")
	check(game.feedback.device==-1,"No action for a virtual or removed device")
	game.set_option("vibration",400)
	check(prefs.values.vibration==10,"Settings slider clamp")
	game.set_option("vibration",0)
	game.set_option("sound",false)
	var next = preload("res://ui/options.gd").new()
	next.load_settings(prefs.path)
	check(next.values.vibration==0 and not next.values.sound,"Vibration and sound controls persist independently")
	game.set_option("sound",true)
	check(prefs.values.vibration==0,"Enabling audio does not enable motors")

func response():
	var f = Lens.new()
	var previous = null
	for hz in [30,60,120,144]:
		f.clear()
		for i in hz:
			f.step(1./hz,Vector2(1200,0),450,false)
		check(f.shift.x<-40 and f.shift.x>=-42 and f.shift.y==0,"Bounded look ahead under boost")
		if previous:
			check(f.shift.distance_to(previous)<.001,"Frame independent camera")
		previous = f.shift
	f.clear()
	f.recent_hit(Vector2.DOWN*20,true)
	f.step(.033,Vector2.ZERO,450,false)
	check(f.impact==Vector2.DOWN and f.shift.y>6 and f.shift.y<9,"Short directional hull impact")
	f.step(.39,Vector2.ZERO,450,false)
	check(f.shift==Vector2.ZERO and f.left==0,"Camera settles at rest")
	f.recent_hit(Vector2.UP,false)
	f.step(.03,Vector2(50,150),300,true)
	check(f.shift==Vector2.ZERO and f.left>0,"Reduced motion retains direction with no camera change")
	f.clear()
	f.recoil(Vector2.ZERO,Vector2(220,0),true)
	f.step(.038,Vector2.ZERO,450,false)
	check(f.shift.x< -5 and f.left==0 and f.impact==Vector2.ZERO,"A wreck pushes away without a hit indicator")
	f.step(.04,Vector2.ZERO,450,true)
	check(f.shift==Vector2.ZERO,"Reduced motion suppresses the wreck pressure")
	f.step(.4,Vector2.ZERO,450,false)
	check(f.shift==Vector2.ZERO,"Breakup settles cleanly")
	f.recoil(Vector2.ZERO,Vector2(220,0),false)
	f.recent_hit(Vector2.DOWN,true)
	f.step(.033,Vector2.ZERO,450,false)
	check(f.shift.x==0 and f.shift.y>0,"A simultaneous hit has priority")

func live():
	mode.jump(1)
	run.invincible = 0
	run.safe_entry = false
	var starting = run.pos
	run.fire(run.pos+Vector2(3,0),Vector2.LEFT,180,5,"dart",true)
	tick(1)
	check(run.shield<run.stats[4] and run.impact_axis==Vector2.LEFT,"Incoming shell direction")
	check(mode.camera.left>0 and mode.camera.shift.x<0 and not mode.camera.hull,"Shield tap in direction of travel")
	check(run.pos==starting,"Presentation never pushes the physics body")
	tick(33)
	run.invincible = 0
	run.fire(run.pos+Vector2(0,-3),Vector2.DOWN,180,run.shield+1,"dart",true)
	tick(1)
	check(mode.camera.hull and mode.camera.shift.y>0,"Shield break has its own response")
	game.set_option("reduced_motion",true)
	press(KEY_D)
	tick(10)
	check(mode.offset()+run.pos==mode.CENTER,"Central camera when motion reduced")
	game.set_option("reduced_motion",false)
	tick(10)
	press(KEY_D,false)
	check(mode.camera.shift.x<0,"More view ahead of the ship")
	var cursor = Vector2(440,250)
	right_mouse(cursor,true)
	var world = mode.aim_point(cursor)
	check(mode.aim_at().distance_to(world-run.pos)<.001,"Mouse focus and visible point share a transform")
	right_mouse(cursor,false)
	var click_at = mode.offset()+run.pos+Vector2(-87,-62)
	mode.point(click_at)
	check(run.path and run.path.back().distance_to(mode.aim_point(click_at))<.01,"Click navigation lands under the pointer")
	analog(JOY_AXIS_RIGHT_X,-1)
	tick(4)
	mode.sync()
	check(mode.hero.position.distance_to(mode.mouse-Vector2.LEFT*658)<.01,"Stick reticle follows the ship")
	mode.arrive(0)
	check(mode.camera.shift==Vector2.ZERO and mode.camera.left==0 and mode.offset()==mode.CENTER,"No movement leaks into Breakwater")

func test():
	seed(727)
	path = "user://response-%d.json"%Time.get_ticks_usec()
	boot()
	controls()
	response()
	tap(KEY_ENTER)
	tap(KEY_ENTER)
	live()
	game.free()
	print("%d of %d flight response checks passed"%[checks-failures,checks])
	quit(1 if failures else 0)
