extends "res://tests/cells.gd"

func test_all():
	seed(185)
	game = Game.new()
	game.save_path = "user://tide-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	press(KEY_F2)
	press(KEY_8)
	await capture("tide-lesson")
	press(KEY_H)
	press(KEY_R)
	await capture("tide-personal")
	press(KEY_ENTER)
	var ex = game.front.exercise
	for i in 270:
		ex.advance(1./60)
	await capture("tide-miss")
	press(KEY_ESCAPE)
	press(KEY_ESCAPE)
	game.front.hide()
	for zone in 3:
		game.sector = zone
		game.options.values.difficulty = 1+zone
		game.options.values.reduced_motion = zone==2
		game.options.values.low_flash = zone>0
		game.launch()
		var tide = game.tide
		var frame = 0
		for tick in 1500:
			if tide.active:
				if frame in [36,174,241]:
					await capture("tide-%d-%d"%[zone,frame])
				game.point_ship(Vector2(tide.walls.center(tide.t),660+sin(game.elapsed*2)*87))
				frame += 1
			else:
				var target = game.nearest(Vector2(720,566))
				if target:
					game.point_ship(Vector2(target.pos.x,674))
			game.step(1./60)
			if tide.evaded:
				game.queue_redraw()
				await capture("tide-reward-%d"%zone)
				break
			if frame in [36,174,241]:
				game.queue_redraw()
		game.finish(false)
	game.stop_audio()
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	quit()
