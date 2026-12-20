extends "res://tests/cells.gd"

func test_all():
	seed(1731)
	game = Game.new()
	game.save_path = "user://exercise-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	game.front.open(game.Frontend.Page.GUIDEBOOK)
	for tab in [5,6,4]:
		game.front.choose(tab)
		game.front.queue_redraw()
		await capture("manual%d"%tab)
	press(KEY_ESCAPE)
	press(KEY_F2)
	var ex = game.front.exercise
	for i in 7:
		press(KEY_1+i)
		if i in [2,4,6]:
			await capture("launch53-%d"%i)
		press(KEY_ENTER)
		for step in [97,154,121,105,202,191,269][i]:
			ex.advance(1./60)
		await capture("guide53-%d"%i)
		press(KEY_ESCAPE)
	press(KEY_3)
	press(KEY_ENTER)
	for i in 220:
		ex.advance(1./60)
	await capture("guide53-retry")
	press(KEY_R)
	for i in 670:
		if ex.cutters.active:
			ex.point_ship(ex.cutters.origin+ex.cutters.axis.orthogonal()*189)
		ex.advance(1./60)
	await capture("guide53-compare")
	press(KEY_ESCAPE)
	await capture("guide53-equipped")
	press(KEY_ENTER)
	press(KEY_ESCAPE)
	press(KEY_ESCAPE)
	game.front.hide()
	game.launch()
	game.cutters.hits = 2
	game.elapsed = 74
	game.finish(false)
	await capture("guide53-results")
	press(KEY_F2)
	await capture("guide53-return")
	press(KEY_6)
	press(KEY_H)
	await capture("guide53-ace")
	for model in 4:
		game.gear.airframe = model
		for i in 11:
			var mount = game.gear.builds.MOUNTS[i]
			var part = game.gear.graft(game.gear.mount_type(mount))
			part.level = 7
			game.gear.put(mount,part)
		game.gear.builds.assign(game.gear,1)
		ex.choices[5] = 3
		await capture("guide53-build%d"%model)
	ex.choices[5] = 0
	press(KEY_ENTER)
	for step in 168:
		ex.advance(1./60)
	await capture("guide53-hard")
	game.stop_audio()
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	quit()
