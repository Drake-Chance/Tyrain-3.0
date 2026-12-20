extends "res://tests/run.gd"

func capture(name):
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://"+name+".png")

func test_all():
	seed(185)
	game = Game.new()
	game.save_path = "user://log-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	game.front.hide()
	game.sector = 1
	game.gear.core = 4
	game.gear.cores[4] = true
	game.gear.equipped[1] = game.gear.hybrid(1)
	for run in 2:
		game.launch()
		if run==0:
			press(KEY_I)
			press(KEY_D)
			await capture("empty-log")
			press(KEY_ESCAPE)
			press(KEY_I)
		for tick in 4500:
			if not game.flying:
				break
			if tick%6==0:
				var mark = game.nearest(Vector2(game.pilot.x,504))
				if mark:
					game.point_ship(Vector2(mark.pos.x,647+sin(tick*.045)*82))
			if game.shots.filter(func(b):return b.bad).size()>10:
				game.pulse()
			game.step(1.0/60)
		if run==1:
			for i in 26:
				game.take_drop({"pos":game.pilot,"item":game.gear.roll()})
		game.finish(true)
		print(game.recorder.session)
		if run==0:
			press(KEY_ENTER)
			game.gear.equipped[0] = game.gear.graft(0)
	await capture("report-log")
	press(KEY_D)
	await capture("log")
	press(KEY_TAB)
	press(KEY_RIGHT)
	await capture("log-compare")
	press(KEY_PAGEDOWN)
	await capture("log-loot")
	press(KEY_ENTER)
	await capture("in-bay")
	DirAccess.remove_absolute(game.save_path)
	game.stop_audio()
	quit()
