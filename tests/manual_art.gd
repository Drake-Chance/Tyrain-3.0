extends "res://tests/cells.gd"

func test_all():
	seed(477)
	game = Game.new()
	game.save_path = "user://synergies-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	game.front.hide()
	var view = game.loadout.synergies
	await capture("outfit47")
	press(KEY_S)
	await capture("sets47")
	press(KEY_ESCAPE)
	for i in 11:
		var part = game.gear.graft(game.gear.mount_type(Gear.Loadouts.MOUNTS[i]))
		part.level = 7
		part.chip = i%4
		game.gear.put(Gear.Loadouts.MOUNTS[i],part)
	game.refresh()
	press(KEY_K)
	await capture("builds47")
	press(KEY_INSERT)
	await capture("brood47")
	press(KEY_2)
	press(KEY_UP)
	await capture("chips47")
	press(KEY_R)
	await capture("chips47-flight")
	mouse(view.SKILL.get_center(),true)
	game.step(.1)
	await capture("chips47-use")
	press(KEY_ESCAPE)
	press(KEY_3)
	press(KEY_DOWN)
	await capture("links47")
	game.stop_audio()
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	quit()
