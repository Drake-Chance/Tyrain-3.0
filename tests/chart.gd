extends SceneTree
func _initialize():
	run.call_deferred()
func capture(name):
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://"+name+".png")
func run():
	seed(812)
	var game = preload("res://main.gd").new()
	game.save_path = "user://sectors-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.front.entered = 1
	await capture("title11")
	game.front.open(game.Frontend.Page.CHART)
	game.front.entered = 1
	await capture("chart11")
	game.front.choose(3)
	await capture("future11")
	for n in 4:
		game.front.open(game.Frontend.Page.CHART)
		game.front.entered = 1
		game.front.choose(n)
		game.front.open_hangar()
		if n==2:
			await capture("hangar11")
		game.launch()
		if n==1:
			game.point_ship(Vector2(280,624))
		for tick in 520:
			game._process(1.0/60)
			game.step(1.0/60)
		await capture("world%d"%n)
		game.frontier.pending = n
		game.launch()
		game.start_wave(7)
		for tick in 167:
			game._process(1.0/60)
			game.step(1.0/60)
		await capture("duel%d"%n)
		game.finish(true)
	game.front.open(game.Frontend.Page.CHART)
	game.front.entered = 1
	await capture("charted11")
	DirAccess.remove_absolute(game.save_path)
	game.stop_audio()
	await create_timer(.35).timeout
	quit()
