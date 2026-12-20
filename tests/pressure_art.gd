extends "res://tests/cells.gd"

func test_all():
	seed(477)
	game = Game.new()
	game.save_path = "user://pressure-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	game.front.hide()
	game.launch()
	for i in 435:
		game.step(1.0/60.0)
	game.fractures.begin(game)
	game.immune = 0
	game.shield = game.stats[4]
	game.damage(20)
	game.fractures.tick(game,.57)
	await capture("shard40")
	game.immune = 0
	game.damage(14)
	game.fractures.tick(game,.8)
	await capture("pair40")
	game.pilot = game.fractures.pieces[0].pos
	game.fractures.tick(game,.01)
	await capture("catch40")
	game.finish(false)
	press(KEY_D)
	await capture("recorder40")
	game.stop_audio()
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	quit()
