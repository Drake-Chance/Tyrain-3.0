extends "res://tests/cells.gd"

func test_all():
	seed(784)
	game = Game.new()
	game.save_path = "user://turns-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	press(KEY_F2)
	press(KEY_8)
	press(KEY_H)
	press(KEY_ENTER)
	var ex = game.front.exercise
	var tidal = ex.tide
	var seen = {}
	for i in ex.TIME[ex.TIDE]*60:
		if ex.result:
			break
		if tidal.active:
			var id = tidal.walls.route
			if not seen.has(id):
				seen[id] = 0
			if seen[id]==0 and tidal.t<0 or seen[id]==1 and tidal.pending_turn()>0:
				await capture("course-%d-%d"%[id,seen[id]])
				seen[id] += 1
			if i%5==0:
				ex.point_ship(Vector2(tidal.walls.center(tidal.t),664))
		ex.advance(1./60)
	print("Practice ",ex.progress(),"/",ex.target()," at ",ex.elapsed,"s")
	check(ex.passed and seen.size()==3,"Three patterns in the same course")
	await capture("course-cleared")
	press(KEY_ESCAPE)
	press(KEY_ESCAPE)
	game.front.hide()
	game.options.values.difficulty = 2
	game.sector = 2
	for part in game.gear.equipped+game.gear.supports:
		part.level = 5
	game.launch()
	game.start_wave(5)
	game.options.values.low_flash = true
	game.options.values.reduced_motion = true
	var tide = game.tide
	var expected = 0
	for tick in 2100:
		if tide.active:
			var turn = tide.pending_turn()
			if turn>0 and turn>expected:
				await capture("skybridge-%d"%turn)
				expected = turn
			if tide.centered==1 and tide.t-tide.walls.turn_time(1)<.0167:
				await capture("first-center")
			game.point_ship(Vector2(tide.walls.center(tide.t),675))
		elif tick%5==0:
			var target = game.nearest(Vector2(game.pilot.x,560))
			if target:
				game.point_ship(Vector2(target.pos.x,650+sin(game.elapsed*2.3)*105))
		if game.shots.filter(func(b): return b.bad).size()>=8:
			game.pulse()
		game.step(1./60)
		if tide.evaded or not game.flying:
			break
	print("Wave ",game.wave," / ",expected," turns / ",tide.evaded," evaded / ",game.leg_time,"s / ",game.hull," hull / sent ",tide.sent)
	check(expected==4 and tide.evaded==1,"All reversals on the live route")
	game.finish(false)
	press(KEY_D)
	press(KEY_V)
	await capture("tide-defense")
	game.stop_audio()
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	quit(1 if failures else 0)
