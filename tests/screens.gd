extends SceneTree

func _initialize():
	run.call_deferred()

func capture(path):
	await process_frame
	await RenderingServer.frame_post_draw
	var image = root.get_texture().get_image()
	image.save_png(path)

func run():
	var game = preload("res://main.gd").new()
	game.save_path = "user://preview.json"
	root.add_child(game)
	game.set_physics_process(false)
	await capture("user://hangar.png")
	game.launch()
	for tick in 297:
		game._process(1.0/60)
		game.step(1.0/60)
	await capture("user://sortie.png")
	quit()
