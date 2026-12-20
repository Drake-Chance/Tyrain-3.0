extends "res://tests/cells.gd"

func test_all():
	seed(920)
	game = Game.new()
	game.save_path = "user://wyrm-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	game.front.hide()
	game.options.values.difficulty = 2
	game.difficulty = 2
	game.front.open(game.Frontend.Page.ROUTES)
	game.front.entered = 1
	await capture("wyrm48-entry")
	game.front.hide()
	for zone in 3:
		game.sector = zone
		game.command.pending = zone*2
		game.launch()
		game.elapsed = 160
		game.start_wave(5)
		game.leg_time = game.duration()
		game.beat = 8
		game.enemies.clear()
		game.step(1.0/60)
		var serpent = game.wyrm
		for t in [2.49,2.70,7.64,14.36]:
			serpent.timer = t
			serpent.tick(game,.001)
			game.queue_redraw()
			await process_frame
			await process_frame
			await capture("wyrm48-%d-%d"%[zone,roundi(t*100)])
		game.finish(false)
	game.stop_audio()
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	quit()
