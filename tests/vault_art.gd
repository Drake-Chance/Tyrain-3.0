extends "res://tests/cells.gd"

func test_all():
	seed(880)
	game = Game.new()
	game.save_path = "user://vault-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	game.gear.maps = [true,true,true]
	game.gear.vaults = [true,true,true]
	game.front.open(game.Frontend.Page.ROUTES)
	game.front.toggle_chart()
	game.front.entered = 1
	await capture("secret28")
	game.front.toggle_vaults()
	await capture("vault28")
	game.front.hide()
	for i in 3:
		game.vault.pending = i
		game.launch()
		for t in 218:
			game.step(1.0/60)
		game.field.alert = 0
		if i!=0:
			game.vault.pattern(game)
		for t in 30:
			game.step(1.0/60)
		game.queue_redraw()
		await capture("guardian%d"%i)
		for stage in 2:
			for part in game.vault.seals.duplicate():
				game.strike(part,999999)
			game.strike(game.vault.core,999999)
			game.step(1.0/60)
		for t in 85:
			if game.flying:
				game.step(1.0/60)
		game.queue_redraw()
		if i==2:
			await capture("reward28")
	game.pending_secret = true
	game.launch()
	game.gear.vaults[2] = false
	game.field.progress = 6
	game.field.cleared = true
	game.vault.reveal(game,Vector2(480,415))
	game.elapsed = 29
	game.step(.01)
	game.queue_redraw()
	await capture("portal28")
	DirAccess.remove_absolute(game.save_path)
	DirAccess.remove_absolute(game.options.path)
	game.stop_audio()
	quit()
