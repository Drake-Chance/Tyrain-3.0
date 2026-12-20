extends "res://tests/run.gd"

# Capture the opening of one unmodified Pilot run. The mouse flies a
# normal starter ship. All enemies, damage, gear and warnings are live.
func navigate():
	var g = game
	var tide = g.tide
	var cutters = g.cutters
	var t = g.elapsed
	if tide.active:
		g.point_ship(Vector2(tide.walls.center(tide.t),646+sin(2.4*t)*92))
	elif cutters.active:
		if cutters.age>=-.73:
			var dir = cutters.axis.orthogonal()
			g.point_ship(cutters.origin+dir*(-195 if dir.y>0 else 195))
	elif tide.evaded and not cutters.bursts:
		# Drawing fire without moving for a few seconds attracts a patrol.
		g.point_ship(Vector2(749,628))
	elif cutters.bursts or t<12.1:
		var enemy = g.nearest(Vector2(g.pilot.x,485))
		var x = enemy.pos.x if enemy else 720
		g.point_ship(Vector2(x,637+sin(t*2.2)*68))
	else:
		g.point_ship(Vector2(624,672))
	if t>24 and g.shield<21 and not cutters.active and not cutters.bursts:
		g.pulse()

func test_all():
	seed(185)
	game = Game.new()
	game.save_path = "user://feedback-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.options.values.difficulty = 1
	game.options.values.mouse = true
	game.options.values.auto_fire = true
	game.controls.keyboard_focus = true
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	var quick = DisplayServer.get_name()=="headless"
	for frame in 1280:
		match frame:
			38: press(KEY_DOWN)
			54: press(KEY_ENTER)
			87: click_part(game.refit.anchor(game,game.picker.origin(game),0,-1))
			115:
				check(game.picker.port>=0,"Selected main gun from the airframe")
				click_part(game.picker.NEXT.get_center())
			165: press(KEY_E)
			195:
				check(game.gear.equipped[0].model==1,"Mounted Twin Lance")
				press(KEY_ESCAPE)
			208: press(KEY_UP)
			223: press(KEY_ENTER)
			263: press(KEY_ENTER)
		for step in 2:
			if game.flying and not game.dock:
				navigate()
				game.step(1./60)
		if frame%80==0:
			print(frame,"  page ",game.front.page,"  elapsed ",game.elapsed,"  hull ",game.hull,"  shield ",game.shield,"  tide ",game.tide.evaded,"  cutter ",game.cutters.bursts,"  gear ",game.selected)
		if not quick:
			await process_frame
	check(game.flying and game.elapsed>33,"Continuous sector flight")
	check(game.tide.evaded==1 and not game.tide.hits,"Follow opening tide")
	check(game.cutters.bursts>=1 and game.cutters.hits==0,"Draw and escape the cutters")
	game.stop_audio()
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	print(checks-failures," of ",checks," flight reel checks passed")
	quit(1 if failures else 0)
