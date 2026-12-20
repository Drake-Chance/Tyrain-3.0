extends "res://tests/cells.gd"

func test_all():
	seed(117)
	game = Game.new()
	game.save_path = "user://damage-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.front.hide()
	game.muted = true
	game.options.values.difficulty = 1
	for zone in 4:
		if zone==2:
			for i in 8:
				game.gear.equipped[i] = game.gear.graft(i)
		game.sector = zone%3
		game.gear.airframe = zone
		game.launch()
		game.shield = 0
		game.pilot = Vector2(720,566)
		game.immune = 0
		game.support.begin(game)
		game.damage(game.stats[5]*.81,Vector2(1,-1))
		for tick in 62:
			game.wear.tick(game,1./60)
			game.impacts.tick(game,1./60)
			game.elapsed += 1./60
		game.pilot = Vector2(720,566)
		game.bank = [-.78,.68,.34,0][zone]
		game.damage_flash = 0
		game.toast_time = 0
		game.queue_redraw()
		await capture("wear50-%d"%zone)
		game.wear.courier.tick(game,2.1)
		game.queue_redraw()
		await capture("rescue50-%d"%zone)
		press(KEY_I)
		await capture("wear50-pause%d"%zone)
		press(KEY_I)
		game.restore_hull("Service",game.stats[5])
		game.wear.tick(game,.15)
		game.queue_redraw()
		await capture("wear50-heal%d"%zone)
		game.start_wave(7)
		var target = game.fleet.stations[0].host
		target.pos = Vector2(720,265)
		target.hp *= .15
		target.age = 4
		for pod in game.fleet.stations:
			game.move_enemy(pod,.016)
			if pod.side<0:
				pod.hp = 0
				game.fleet.defeated(game,pod)
				game.enemies.erase(pod)
		game.toast_time = 0
		game.queue_redraw()
		await capture("wear50-core%d"%zone)
		game.finish(false)
	game.front.open(game.Frontend.Page.JUKEBOX)
	press(KEY_TAB)
	await capture("wear50-audio")
	game.stop_audio()
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	quit()
