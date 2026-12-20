extends "res://tests/cells.gd"
func test_all():
	seed(584)
	game = Game.new()
	game.save_path = "user://dread-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.front.hide()
	game.muted = true
	for i in 3:
		game.gear = Gear.new()
		game.gear.initial()
		game.sector = i
		game.launch()
		game.toast_time = 0
		game.wave = 3
		game.pilot = Vector2(749,673)
		var f = game.field
		var d = f.dread
		for phase in 4:
			game.elapsed = d.START+[11.5,15.1,17.7,20.0][phase]
			f.tick(game,.016)
			if phase<=1:
				game.pilot.x = d.sites[i%2].pos.x
				f.tick(game,.35)
			if phase==1:
				f.strike(game,d.sites[i%2],100000)
			if phase==2 and i==1:
				for j in [2,3]:
					f.strike(game,d.sites[j],100000)
			if phase==3:
				f.strike(game,d.sites[4],100000)
			game.queue_redraw()
			await capture("dread%d-%d"%[i,phase])
		game.finish(false)
	game.stop_audio()
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	quit()
