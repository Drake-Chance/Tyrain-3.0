extends "res://tests/cells.gd"

func test_all():
	seed(732)
	game = Game.new()
	game.save_path = "user://mastery-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	game.front.hide()
	game.dock = true
	game.gear.scrap = 520
	for item in game.gear.equipped+game.gear.supports:
		item.level = 10
	game.refresh()
	var menu = game.master_panel
	for i in 11:
		game.selected = game.gear.builds.MOUNTS[i]
		press(KEY_U)
		press(KEY_1+i%2)
		await capture("master%d"%i)
		if i==0:
			press(KEY_R)
			press(KEY_2)
			for tick in 135:
				game.step(1.0/60)
			game.queue_redraw()
			await capture("trial31")
			press(KEY_ESCAPE)
		press(KEY_ENTER)
	game.toast_time = 0
	game.queue_redraw()
	await capture("mastered31")
	press(KEY_U)
	press(KEY_2)
	press(KEY_ENTER)
	await capture("switch31")
	DirAccess.remove_absolute(game.save_path)
	DirAccess.remove_absolute(game.options.path)
	game.stop_audio()
	quit()
