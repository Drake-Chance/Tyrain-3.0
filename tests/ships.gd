extends "res://tests/run.gd"

func capture(name):
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://"+name+".png")

func test_all():
	seed(823)
	game = Game.new()
	game.save_path = "user://frames-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.front.hide()
	game.open_builds(2)
	press(KEY_3)
	await capture("lockedframe")
	game.gear.records = {"0":{"score":1000,"wins":1},"story-0":{"score":1000,"wins":1},"frontier-3":{"score":1000,"wins":1}}
	for i in 4:
		press(KEY_1+i)
		await capture("frame%d"%i)
		press(KEY_R)
		game.point_ship(Vector2(1290,650))
		for tick in 11:
			game.step(1.0/60)
		await capture("testframe%d"%i)
		press(KEY_ESCAPE)
		press(KEY_ENTER)
		press(KEY_ESCAPE)
		await capture("hangarframe%d"%i)
		game.open_builds(2)
	DirAccess.remove_absolute(game.save_path)
	game.stop_audio()
	await create_timer(.2).timeout
	quit()
