extends "res://tests/cells.gd"

func test_all():
	seed(379)
	game = Game.new()
	game.save_path = "user://rocks-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	game.front.hide()
	for zone in 3:
		game.sector = zone
		game.options.values.difficulty = 2
		game.launch()
		game.start_wave(6)
		game.elapsed = 183
		game.leg_time = 2
		game.auto_fire = false
		game.pilot = Vector2(557,765)
		for i in 380:
			game.step(1.0/60)
			if i in [160,286,354]:
				await capture("asteroid43-%d-%d"%[zone,i])
	game.stop_audio()
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	quit()
