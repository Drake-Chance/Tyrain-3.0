extends "res://tests/cells.gd"

func test_all():
	seed(714)
	game = Game.new()
	game.save_path = "user://arrival-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	game.front.hide()
	for i in [0,1,2,6]:
		game.gear = Gear.new()
		game.gear.initial()
		if i>=3:
			game.gear.records[game.Frontier.record(1)] = {"score":200,"wins":1}
			game.frontier.pending = i-3
		else:
			game.sector = i
		game.launch()
		game.enemies.clear()
		game.start_wave(7)
		var boss = game.enemies[0]
		game.pilot = Vector2(690,672)
		for n in 170:
			game.step(1.0/60)
			if n in [80,126,159]:
				game.queue_redraw()
				await capture("arrival%d-%d"%[i,n])
		game.strike(boss,999999)
		for n in 132:
			game.step(1.0/60)
			if n in [38,82,101,113,125]:
				game.queue_redraw()
				await capture("split%d-%d"%[i,n])
		game.finish(true)
	game.stop_audio()
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	quit()
