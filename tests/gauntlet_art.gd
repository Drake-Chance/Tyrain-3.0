extends "res://tests/cells.gd"

func test_all():
	seed(271)
	game = Game.new()
	game.save_path = "user://trial-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	game.front.open(game.Frontend.Page.ROUTES)
	await capture("routes38")
	press(KEY_Q)
	await capture("trial38")
	press(KEY_ENTER)
	for i in 7:
		if i>0:
			press(KEY_RIGHT)
			await capture("continue38-"+str(i))
			press(KEY_ENTER)
		for frame in 152:
			game.step(1.0/60)
		await capture("combat38-"+str(i))
		for e in game.enemies.duplicate():
			if e.boss:
				game.strike(e,9999999)
		for frame in 135:
			game.step(1.0/60)
	await capture("victory38")
	press(KEY_ENTER)
	press(KEY_I)
	for i in 11:
		game.gauntlet.sample = game.gear.mount_type(game.yard.PORTS[i])
		var item = game.gauntlet.prize(game)
		game.strains.change(item,i%3)
		game.gear.put(game.yard.PORTS[i],item)
	game.refresh()
	game.selected = 32
	await capture("crowned38")
	press(KEY_O)
	press(KEY_I)
	await capture("crown-hull38")
	press(KEY_SPACE)
	game.yard.inspection.step(game.yard,1)
	await capture("crown-spread38")
	press(KEY_ESCAPE)
	press(KEY_ESCAPE)
	game.stop_audio()
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	quit()
