extends "res://tests/cells.gd"

func test_all():
	seed(185)
	game = Game.new()
	game.save_path = "user://formation-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	game.front.hide()
	for z in 3:
		game.gear = Gear.new()
		game.gear.initial()
		game.options.values.difficulty = 1
		game.sector = z
		game.launch()
		for tick in 60*10:
			game.point_ship(Vector2(887,682))
			game.step(1.0/60)
			var t = game.squadrons.t
			for k in 3:
				if absf(t-[1.32,2.34,3.58][k])<.008 and game.squadrons.sent:
					game.queue_redraw()
					await capture("squad%d-%d"%[z,k])
		game.finish(false)
		game.flight_log.open()
		await capture("squad%d-log"%z)
		game.flight_log.hide()
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	game.stop_audio()
	quit()
