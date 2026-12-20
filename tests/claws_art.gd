extends "res://tests/cells.gd"

func test_all():
	seed(151)
	game = Game.new()
	game.save_path = "user://claws-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	game.front.hide()
	game.hive.pending = true
	game.launch()
	game.hive.enter(game,4)
	for tick in 525:
		game.hull = game.stats[5]
		if tick==282:
			game.point_ship(Vector2(265,719))
		game.step(1.0/60)
		if tick in [194,270,351,504]:
			await capture("claw46-"+str(tick))
	game.stop_audio()
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	quit()
