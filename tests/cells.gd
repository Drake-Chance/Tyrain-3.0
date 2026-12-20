extends "res://tests/run.gd"

func capture(name):
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://"+name+".png")

func test_all():
	seed(880)
	game = Game.new()
	game.save_path = "user://cells-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	game.front.hide()
	var charge = game.charged
	for mode in 6:
		game.gear.equipped[0] = game.gear.roll(0,2,mode)
		game.launch()
		game.elapsed = 3
		for i in 15:
			var unit = game.spawn_enemy("heavy")
			unit.pos = Vector2(385+(i%5)*171+34*sin(i*3.1),167+i/5*128)
			unit.hp = 4200
			unit.max = unit.hp
		charge.tick(game,9)
		if mode==0:
			await capture("primed27")
		press(KEY_SPACE)
		charge.tick(game,.01)
		for i in 11:
			game.update_shots(1.0/60)
		game.queue_redraw()
		await capture("cell-%d"%mode)
		game.finish(false)
	game.front.open(game.Frontend.Page.JUKEBOX)
	press(KEY_TAB)
	game.front.entered = 1
	await capture("sounds27")
	DirAccess.remove_absolute(game.save_path)
	DirAccess.remove_absolute(game.options.path)
	game.stop_audio()
	quit()
