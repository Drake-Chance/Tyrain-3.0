extends "res://tests/cells.gd"

func test_all():
	seed(702)
	game = Game.new()
	game.save_path = "user://links-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	game.front.hide()
	game.dock = true
	game.selected = 32
	press(KEY_K)
	press(KEY_L)
	await capture("no-links29")
	var parts = game.gear.equipped+game.gear.supports
	for i in 5:
		var part = parts[game.Reactions.MOUNTS[i]]
		part.level = 7
		part.chip = i%4
	await capture("links29")
	press(KEY_1)
	await capture("sockets29")
	press(KEY_ESCAPE)
	for i in 6:
		game.gear.equipped[0].chip = game.Reactions.PAIRS[i][0]
		game.gear.equipped[1].chip = game.Reactions.PAIRS[i][1]
		game.launch()
		game.elapsed = 19
		game.field.position_planes(19)
		for j in 7:
			var e = game.spawn_enemy("heavy")
			e.pos = Vector2(255+j*162,280+sin(j*5.0)*93)
			e.hp = 700
			e.max = 700
		var e = game.enemies[3]
		game.strike(e,10)
		if i==0:
			await capture("primed29")
		game.strike(e,10,game.Logbook.MISSILES)
		for frame in 8:
			game.reactions.tick(game,.016)
			game.update_shots(.016)
			game.update_effects(.016)
		game.queue_redraw()
		await capture("trigger-%d"%i)
		game.finish(false)
	DirAccess.remove_absolute(game.save_path)
	DirAccess.remove_absolute(game.options.path)
	game.stop_audio()
	quit()
