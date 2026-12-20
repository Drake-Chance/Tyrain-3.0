extends "res://tests/cells.gd"
func test_all():
	seed(34)
	game = Game.new()
	game.save_path = "user://orders-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	game.front.hide()
	game.dock = true
	press(KEY_R)
	press(KEY_L)
	press(KEY_RIGHT)
	press(KEY_3)
	press(KEY_ENTER)
	await capture("orders34")
	press(KEY_ENTER)
	await capture("rule34")
	press(KEY_ESCAPE)
	game.launch()
	for i in 5:
		game.drops.append({"pos":Vector2(510+i*116,435),"item":game.gear.roll(i,i%4)})
	game.queue_redraw()
	await capture("flight34")
	game.stop_audio()
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	quit()
