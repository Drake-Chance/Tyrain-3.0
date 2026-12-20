extends "res://tests/cells.gd"

func test_all():
	seed(193)
	game = Game.new()
	game.save_path = "user://defense-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	game.front.hide()
	for run in 2:
		game.gear = Gear.new()
		game.gear.initial()
		if run==1:
			for slot in 8:
				game.gear.equipped[slot] = game.gear.graft(slot)
				game.gear.equipped[slot].level = 7
		game.launch()
		if run==0:
			press(KEY_I)
			press(KEY_D)
			press(KEY_V)
			await capture("defense49-empty")
			press(KEY_D)
			press(KEY_I)
		for tick in 3600:
			if not game.flying:
				break
			if tick%12==0:
				game.point_ship(Vector2(662+108*cos(tick*.008),686+sin(.038*tick)*71))
			if game.shield<30:
				game.support.command(game,1)
			if game.charged.reserve>=3:
				game.charged.requested = true
			if game.shots.filter(func(b):return b.bad).size()>=11:
				game.pulse()
			game.step(1./60)
		game.finish(false)
		press(KEY_D)
		press(KEY_V)
		await capture("defense49-%d"%run)
		press(KEY_TAB)
		await capture("defense49-rate%d"%run)
		press(KEY_D)
		press(KEY_ENTER)
	game.stop_audio()
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	quit()
