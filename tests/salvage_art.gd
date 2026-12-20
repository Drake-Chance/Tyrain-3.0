extends "res://tests/cells.gd"

func test_all():
	seed(663)
	game = Game.new()
	game.save_path = "user://salvage-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	game.front.hide()
	game.launch()
	for i in 700:
		game.step(1.0/60.0)
	for i in 8:
		game.take_drop({"item":game.field_part()})
	var gear = game.gear
	var ammo = gear.roll(1,2,1)
	ammo.affix = 2
	game.take_drop({"item":ammo})
	await capture("gear39")
	press(KEY_TAB)
	await capture("new39")
	press(KEY_E)
	game.refit.timer = 2.0
	await capture("dock39")
	for id in 4:
		gear.airframe = id
		game.refit.begin(game)
		for i in [0,4,8,9,10]:
			var mount = gear.builds.MOUNTS[i]
			var kind = gear.mount_type(mount)
			gear.put(mount,gear.graft(kind))
		game.selected = 32
		game.update_gear()
		game.refit.timer = 1.5
		await capture("mount39-"+str(id))
	press(KEY_I)
	var graft = gear.graft(0)
	game.take_drop({"item":graft})
	await capture("bio39")
	game.stop_audio()
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	quit()
