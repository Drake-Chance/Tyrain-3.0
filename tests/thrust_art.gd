extends "res://tests/cells.gd"

func test_all():
	seed(35)
	game = Game.new()
	game.save_path = "user://thrust-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.front.hide()
	game.muted = true
	for i in 4:
		game.gear = Gear.new()
		game.gear.initial()
		game.gear.airframe = i
		game.gear.equipped[0] = game.gear.roll(0,1,1)
		game.gear.equipped[1] = game.gear.roll(1,1,1)
		if i==2:
			for slot in 8:
				game.gear.equipped[slot] = game.gear.graft(slot)
		game.launch()
		game.options.values.auto_fire = false
		for tick in 140:
			if tick==112:
				game.point_ship(Vector2(1150,419))
			if tick==126:
				game.steer(.016,Vector2.LEFT,true)
			game.step(1.0/60)
		game.fire()
		game.arsenal.missiles(game,1)
		game.queue_redraw()
		await capture("thrust%d"%i)
		game.finish(false)
	game.stop_audio()
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	quit()
