extends "res://tests/cells.gd"

func test_all():
	seed(331)
	game = Game.new()
	game.save_path = "user://flagship-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	game.front.hide()
	for i in 3:
		game.gear = Gear.new()
		game.gear.initial()
		game.sector = i
		game.options.values.difficulty = 2
		game.launch()
		game.wave = 7
		game.enemies.clear()
		var e = game.spawn_enemy("boss",720)
		game.fleet.flagship(game,e)
		e.pos = Vector2([593,720,612][i],226)
		e.age = 3.1
		e.hp *= .48
		game.pilot = Vector2(828,604)
		game.toast_time = 0
		var a = game.fleet.counter
		a.begin(game)
		for step in 2:
			a.t = [-.88,[.89,.23,.92][i]][step]
			for target in game.enemies:
				game.move_enemy(target,1.0/60)
			game.queue_redraw()
			await capture("flag%d-%d"%[i,step])
		game.finish(false)
	game.stop_audio()
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	quit()
