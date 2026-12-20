extends "res://tests/run.gd"

func capture(name):
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://"+name+".png")

func test_all():
	seed(987)
	game = Game.new()
	game.save_path = "user://relic-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.front.hide()
	game.gear.scrap = 2700
	game.gear.records = {"0":{"wins":1,"score":21432},"secret-1":{"wins":1,"score":11234}}
	game.gear.collect(game.gear.relic(0))
	while game.gear.free_slot()>=0:
		game.gear.collect(game.gear.roll())
	press(KEY_R)
	await capture("storage-full")
	press(KEY_G)
	press(KEY_DELETE)
	await capture("storage-confirm")
	press(KEY_DELETE)
	await capture("storage-after")
	press(KEY_ESCAPE)
	press(KEY_J)
	await capture("relic-page")
	for i in range(1,10):
		press(KEY_DOWN)
		if i in [1,2,5,6,7,8,9]:
			await capture("relic%d"%i)
	press(KEY_DOWN)
	press(KEY_ENTER)
	press(KEY_ENTER)
	await capture("relic-part")
	press(KEY_E)
	await capture("relic-fitted")
	press(KEY_ENTER)
	game.finish(true)
	await capture("relic-win")
	DirAccess.remove_absolute(game.save_path)
	game.stop_audio()
	await create_timer(.2).timeout
	quit()
