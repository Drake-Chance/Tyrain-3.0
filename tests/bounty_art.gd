extends "res://tests/cells.gd"

func test_all():
	seed(370)
	game = Game.new()
	game.save_path = "user://bounty-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	game.front.open(game.Frontend.Page.GUIDEBOOK)
	game.front.entered = 1
	for i in 4:
		press(KEY_TAB)
		if i>=1:
			await capture("manual30-"+str(i+1))
	game.front.hide()
	for n in 6:
		game.sector = n/2
		game.launch()
		game.elapsed = 19
		game.field.position_planes(19)
		var e = game.specialists.spawn(game,n)
		for tick in 97:
			game.move_enemy(e,1.0/60)
		game.strike(e,74)
		game.queue_redraw()
		await capture("specialist%d"%n)
		for tick in 88:
			game.move_enemy(e,1.0/60)
			game.update_shots(1.0/60)
		game.queue_redraw()
		await capture("fired%d"%n)
		game.finish(false)
	DirAccess.remove_absolute(game.save_path)
	DirAccess.remove_absolute(game.options.path)
	game.stop_audio()
	quit()
