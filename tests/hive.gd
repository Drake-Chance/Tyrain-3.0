extends "res://tests/run.gd"

func capture(name):
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://"+name+".png")


func test_all():
	seed(185)
	game = Game.new()
	game.save_path = "user://hive-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	await capture("hive-home")
	game.front.open(game.Frontend.Page.HIVE)
	game.front.entered = 1
	press(KEY_6)
	await capture("hive-select")
	press(KEY_I)
	await capture("hive-outfit")
	press(KEY_ENTER)
	var hive = game.hive
	for chamber in 5:
		for i in 226:
			game.hull = game.stats[5]
			game.step(1.0/60)
		await capture("hive-%d"%chamber)
		if chamber<4:
			hive.checkpoint(game)
			if chamber==0:
				await capture("hive-mutate")
			press(KEY_ENTER)
			if chamber==3:
				await capture("hive-accept")
			press(KEY_ENTER)
	hive.warn(game)
	for i in 57:
		game.step(1.0/60)
	await capture("hive-queen")
	for eye in hive.eyes.duplicate():
		game.strike(eye,900000)
	await capture("hive-open")
	game.strike(hive.heart,900000)
	for i in 160:
		if game.flying:
			game.step(1.0/60)
	await capture("hive-win")
	DirAccess.remove_absolute(game.save_path)
	game.stop_audio()
	quit()
