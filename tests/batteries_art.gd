extends "res://tests/cells.gd"

func test_all():
	seed(235)
	game = Game.new()
	game.save_path = "user://flak-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	game.front.hide()
	game.options.values.difficulty = 3
	game.launch()
	game.elapsed = 25.15
	game.pilot = Vector2(512,621)
	var artillery = game.field.battery
	for n in 184:
		game.step(1.0/60)
		if n in [92,132,151,177]:
			await capture("flak41-"+str(n))
	print("Salvo ",artillery.launched," / Hits ",artillery.hits)
	game.stop_audio()
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	quit()
