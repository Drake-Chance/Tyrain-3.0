extends "res://tests/cells.gd"

func test_all():
	seed(185)
	game = Game.new()
	game.save_path = "user://aim-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.front.hide()
	game.muted = true
	for zone in 3:
		game.sector = zone
		game.options.values.difficulty = 1+zone
		game.options.values.reduced_motion = zone==2
		game.options.values.low_flash = zone>0
		game.launch()
		game.elapsed = 24.
		game.start_wave(2)
		for tick in 96:
			game.step(1./60)
		game.toast_time = 0
		game.pilot = [Vector2(750,570),Vector2(1340,698),Vector2(48,158)][zone]
		var fx = game.cutters
		fx.target(game)
		fx.lock_level = zone
		var target = game.spawn_enemy("heavy")
		target.pos = fx.origin-fx.axis*235 if zone!=2 else fx.origin+fx.axis*225
		target.hp = 420
		target.max = target.hp
		for phase in 3:
			fx.age = [-1.22,-.27,.67][phase]
			if phase==2:
				game.pilot = fx.origin+fx.axis.orthogonal()*132
				if zone==2:
					game.pilot = Vector2(369,192)
				fx.next_arc = .68
				fx.tick(game,.06)
				check(fx.volley_hits>0,"A real crossfire contact in zone %d"%zone)
			game.queue_redraw()
			await capture("crossfire-%d-%d"%[zone,phase])
		game.finish(false)
	game.stop_audio()
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	quit(1 if failures else 0)
