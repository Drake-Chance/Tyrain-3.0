extends "res://tests/run.gd"

func capture(name):
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://"+name+".png")

func test_all():
	game = Game.new()
	game.save_path = "user://inspection-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	game.front.hide()
	var yard = game.yard
	var view = yard.inspection
	for id in 4:
		game.gear.airframe = id
		if id==2:
			game.gear.core = 4
			for n in 3:
				var part = game.gear.Signature.weapon(game.gear,n,5)
				game.gear.put(game.gear.destination(part),part)
		game.refresh()
		game.selected = 32
		yard.open()
		if id==0:
			await capture("yard25")
		var start = Time.get_ticks_msec()
		press(KEY_I)
		print("Assembled ",id," after ",Time.get_ticks_msec()-start," ms")
		if not view.room:
			quit(1)
			return
		await capture("assembly-%d"%id)
		press(KEY_SPACE)
		view.yaw += .79
		view.step(yard,1)
		await capture("separate-%d"%id)
		press(KEY_TAB)
		view.tilt = 1.02
		view.yaw = 2.58
		view.repaint = true
		view.step(yard,1)
		await capture("alien-%d"%id)
		view.zoom(1.5)
		press(KEY_SPACE)
		view.step(yard,1)
		await capture("macro-%d"%id)
		press(KEY_ESCAPE)
		press(KEY_ESCAPE)
	DirAccess.remove_absolute(game.save_path)
	DirAccess.remove_absolute(game.options.path)
	game.stop_audio()
	quit()
