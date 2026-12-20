extends "res://tests/cells.gd"

func test_all():
	seed(172)
	game = Game.new()
	game.save_path = "user://earth-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.front.hide()
	game.muted = true
	var images = Node2D.new()
	root.add_child(images)
	images.draw.connect(func():
		for i in 3:
			images.draw_texture_rect(game.Textures.fetch(game.TERRAIN[i]),Rect2(i*480,0,480,853),false)
	)
	await capture("terrain45-maps")
	images.hide()
	for zone in 3:
		game.sector = zone
		game.launch()
		game.options.values.difficulty = 2
		for t in [14.,21.,27.,35.,43.,49.,56.]:
			game.elapsed = t
			for i in 21:
				game.step(1.0/60)
			await capture("terrain45-%d-%d"%[zone,t])
	game.stop_audio()
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	quit()
