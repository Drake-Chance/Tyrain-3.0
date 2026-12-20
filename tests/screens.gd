extends SceneTree

func _initialize():
	run.call_deferred()

func capture(path):
	await process_frame
	await RenderingServer.frame_post_draw
	var image = root.get_texture().get_image()
	image.save_png(path)

func run():
	seed(532)
	var game = preload("res://main.gd").new()
	game.save_path = "user://preview-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	for view in ["title","missions","manual","settings","quit"]:
		game.front.open(["title","missions","manual","settings","quit"].find(view))
		game.front.entered = 1
		await capture("user://"+view+".png")
	game.front.hide()
	await capture("user://hangar.png")
	for i in 3:
		game.sector = i
		game.launch()
		for tick in 350:
			game._process(1.0/60)
			game.step(1.0/60)
		await capture("user://sortie%d.png"%i)
		for tick in 930:
			game._process(1.0/60)
			game.step(1.0/60)
		await capture("user://ground%d.png"%i)
		game.launch()
		game.start_wave(7)
		for tick in 390:
			game._process(1.0/60)
			game.step(1.0/60)
		await capture("user://boss%d.png"%i)
	game.finish(true)
	await capture("user://results.png")
	game.gear.maps = [true,true,false]
	game.open_secrets()
	game.front.entered = 1
	await capture("user://secrets.png")
	game.front.confirm_choice()
	for tick in 475:
		game._process(1.0/60)
		game.step(1.0/60)
	await capture("user://covert.png")
	DirAccess.remove_absolute(game.save_path)
	game.music.stop()
	await create_timer(.35).timeout
	quit()
