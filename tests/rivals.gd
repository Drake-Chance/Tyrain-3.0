extends "res://tests/run.gd"

func capture(name):
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://"+name+".png")

func test_all():
	seed(121)
	game = Game.new()
	game.save_path = "user://rivals-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	game.front.hide()
	game.open_builds(3)
	for i in 6:
		press(KEY_1+i)
		await capture("rival%d"%i)
		press(KEY_R)
		for j in (82 if i==1 else 135):
			game.step(1.0/60)
		await capture("duel%d"%i)
		press(KEY_ESCAPE)
		game.gear.cores[i] = true
		press(KEY_ENTER)
	await capture("core")
	press(KEY_ESCAPE)
	await capture("canopy")
	press(KEY_ENTER)
	game.start_wave(2)
	game.leg_time = 4
	game.dispatch()
	game.dispatch()
	for i in 140:
		game.step(1.0/60)
	await capture("encounter")
	game.stop_audio()
	DirAccess.remove_absolute(game.save_path)
	quit()
