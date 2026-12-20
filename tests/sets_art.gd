extends "res://tests/cells.gd"

func test_all():
	seed(9191)
	game = Game.new()
	game.save_path = "user://sets-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	game.front.hide()
	game.selected = 32
	press(KEY_O)
	for n in 4:
		press(KEY_1+n)
		await capture("set42-"+str(n))
		press(KEY_I)
		await capture("rig42-"+str(n))
		press(KEY_I)
		press(KEY_R)
		await capture("ready42-"+str(n))
		for e in game.enemies:
			e.hp = 4000
			e.max = 4000
		for tick in 60:
			if tick==4:
				game.charged.requested = true
			game.step(1.0/60)
			if tick in [25,55]:
				await capture("power42-%d-%d"%[n,tick])
		print("Set ",n," triggers ",game.set_power.calls)
		press(KEY_ESCAPE)
	game.stop_audio()
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	quit()
