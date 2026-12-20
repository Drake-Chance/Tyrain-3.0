extends "res://tests/showcase.gd"

# An input sequence for the equipment and combat reel. Each jump sets the
# loadout and encounter. All movement, reactions and attacks run in flight.
func select_scene(frame):
	match frame:
		44:
			game.front.hide()
			game.controls.keyboard_focus = true
			game.dock = true
			game.selected = 0
		89:
			game.toggle_item(0)
		156:
			prepare(game,2)
			game.selected = 32
			game.update_gear()
		244:
			outfitting()
		288:
			game.yard.inspection.expanded = true
		358:
			game.yard.inspection.expanded = false
		400:
			flight(0,2)
			game.elapsed = 24
			game.start_wave(2)
			game.pilot = Vector2(750,570)
			game.cutters.target(game)
		578:
			flight(1,1)
			game.elapsed = 164
			game.start_wave(6)
			game.leg_time = 3.
			game.pilot = Vector2(417,663)
		756:
			flight(2,3)
			game.elapsed = 160
			game.start_wave(5)
			game.leg_time = game.duration()
			game.beat = 8
			game.enemies.clear()
		1022:
			game.hive.pending = true
			flight(0,1)
			game.hive.enter(game,4)
			game.charged.reserve = 3

func pilot_input(frame):
	if frame<578:
		game.point_ship(Vector2(744+366*sin((frame-400)*.048),612+76*sin(frame*.06)))
		if frame==481:
			game.support.command(game,0)
	elif frame<756:
		for rock in game.meteor.bodies:
			if rock.core and rock.pos.y>132:
				game.point_ship(Vector2(rock.pos.x,676))
				break
	elif frame<1022:
		for organ in game.wyrm.organs:
			if organ.node and organ.hp>0:
				game.point_ship(Vector2(organ.pos.x,711))
				break
		if game.charged.reserve==3:
			game.charged.requested = true
		if frame==927:
			game.pulse()
	else:
		if game.hive.pincers.arms:
			var claw = game.hive.pincers.arms[0]
			var x = claw.pos.x
			if claw.t>0 and claw.t<1.82:
				x = claw.target.x+237
			game.point_ship(Vector2(x,715))
			if game.hive.pincers.vulnerable(claw):
				game.charged.requested = true
		else:
			game.point_ship(game.hive.heart.pos+Vector2(0,407))
		if frame==1283:
			game.pulse()

func run():
	seed(173)
	game = Pilot.new()
	game.save_path = "user://living-flight-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.music.preview = 15
	game.set_music()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	for frame in 1378:
		select_scene(frame)
		if game.yard.visible:
			game.yard.inspection.orbit(Vector2(-2.46,.52*sin(frame*.049)))
		for subframe in 2:
			if not game.flying:
				break
			pilot_input(frame)
			game.step(1.0/60)
		if frame%45==0:
			print(frame," / ",game.wave," / ",game.hits," hits / ",game.meteor.ore," ore / ",game.wyrm.broken," hearts / ",game.hive.pincers.severed," claws / ",game.outcome)
		await process_frame
	game.stop_audio()
	DirAccess.remove_absolute(game.options.path)
	quit()
