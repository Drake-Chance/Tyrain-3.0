extends "res://tests/cells.gd"
func test_all():
	game = Game.new()
	game.save_path = "user://manual-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	game.front.open(game.Frontend.Page.GUIDEBOOK)
	for i in [5,6,4]:
		game.front.selection = i
		game.front.queue_redraw()
		await capture("manual%d"%i)
	game.stop_audio()
	DirAccess.remove_absolute(game.save_path)
	quit()
