extends "res://tests/run.gd"

func capture(name):
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://"+name+".png")

func test_all():
	seed(89)
	game = Game.new()
	game.save_path = "user://carrier-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.front.open(game.Frontend.Page.ROUTES)
	game.front.entered = 2
	await capture("h-menu")
	press(KEY_C)
	await capture("hunts")
	for i in 3:
		press(KEY_1+i)
		press(KEY_I)
		await capture("hunt-bay")
		press(KEY_ENTER)
		var h = game.siege
		for phase in 3:
			game.elapsed = 18+28*phase
			h.center.y = h.CENTER_Y[phase]
			game.field.position_planes(game.elapsed)
			h.placement(game,.1)
			h.barrage(game)
			for tick in 27:
				for b in game.shots:
					game.advance_round(b,1.0/60)
			await capture("hunt%d-%d"%[i,phase])
			if phase==2:
				h.sweep.arm(game)
				await capture("warn%d"%i)
				h.sweep.warning = 0
				h.sweep.y = 507
				await capture("hazard%d"%i)
			for part in h.parts.duplicate():
				game.strike(part,999999)
			for j in 97:
				game.step(1.0/60)
		await capture("sunk%d"%i)
		for n in 120:
			if game.flying:
				game.step(1.0/60)
		await capture("bounty%d"%i)
		press(KEY_ENTER)
		press(KEY_I)
		game.selected = game.gear.locate(game.prize)
		await capture("hybrid%d"%i)
		press(KEY_J)
		await capture("hybrid-info%d"%i)
		press(KEY_ESCAPE)
		game.front.open(game.Frontend.Page.ROUTES)
		game.front.toggle_hunts()
	DirAccess.remove_absolute(game.save_path)
	game.stop_audio()
	await create_timer(.2).timeout
	quit()
