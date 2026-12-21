extends "res://tests/cells.gd"

func test_all():
	seed(939)
	game = Game.new()
	game.save_path = "user://plan-%d.json"%Time.get_ticks_usec()
	game.gear.initial()
	check(game.gear.save_game(game.save_path),"Issue training spares")
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	game.front.hide()
	game.selected = 32
	press(KEY_K)
	await capture("planner44-entry")
	press(KEY_Q)
	press(KEY_2)
	await capture("planner44-fresh")
	press(KEY_DOWN)
	press(KEY_DOWN)
	press(KEY_SPACE)
	press(KEY_ENTER)
	await capture("planner44-confirm")
	press(KEY_R)
	await capture("planner44-trial")
	press(KEY_ESCAPE)
	for i in 11:
		var part = game.gear.graft(game.gear.mount_type(game.gear.builds.MOUNTS[i]))
		part.level = 7
		game.gear.cargo[16+i] = part
	press(KEY_4)
	await capture("planner44-brood")
	game.stop_audio()
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	quit()
