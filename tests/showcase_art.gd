extends "res://tests/cells.gd"

func test_all():
	seed(397)
	game = Game.new()
	game.save_path = "user://grow-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.front.hide()
	game.muted = true
	game.gear.spores = 8
	game.gear.scrap = 3210
	game.gear.equipped[0] = game.gear.graft(0)
	game.refresh()
	game.selected = 32
	press(KEY_O)
	await capture("strain-menu")
	press(KEY_G)
	press(KEY_DOWN)
	await capture("strain-single")
	press(KEY_ESCAPE)
	press(KEY_TAB)
	press(KEY_G)
	for i in 3:
		await capture("strain-model%d"%i)
		press(KEY_I)
		await capture("strain-hull%d"%i)
		press(KEY_SPACE)
		game.yard.inspection.step(game.yard,1)
		await capture("strain-spread%d"%i)
		press(KEY_I)
		press(KEY_DOWN)
	press(KEY_UP)
	press(KEY_R)
	for i in 210:
		game.step(1.0/60.0)
	game.charged.reserve = 3.0
	game.charged.requested = true
	game.step(1.0/60.0)
	await capture("strain-trial")
	press(KEY_ESCAPE)
	press(KEY_ESCAPE)
	press(KEY_ESCAPE)
	game.stop_audio()
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	quit()
