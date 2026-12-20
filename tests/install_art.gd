extends "res://tests/cells.gd"

func test_all():
	seed(161)
	game = Game.new()
	game.save_path = "user://installation-%s.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	game.front.hide()
	game.dock = true
	game.muted = true
	game.controls.keyboard_focus = true
	game.selected = 32
	var inv = game.gear
	for style in 4:
		if style==0:
			inv.put(32,inv.roll(0,2,1))
		elif style==1:
			for i in range(2,8):
				inv.put(32+i,inv.roll(i,2,1))
		elif style==2:
			for i in 11:
				var port = inv.builds.MOUNTS[i]
				var part = inv.graft(inv.mount_type(port))
				part.level = 7
				inv.put(port,part)
		else:
			inv.put(32,null)
			inv.put(38,null)
		game.update_gear()
		for ms in [82,215,386,581,1190,2220]:
			game.clock = ms*.001
			game.refit.timer = maxf(0,game.refit.DURATION-ms*.001)
			game.queue_redraw()
			await capture("install51-%d-%d"%[style,ms])
	game.stop_audio()
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	quit()
