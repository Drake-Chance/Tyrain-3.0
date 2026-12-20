extends "res://tests/cells.gd"

func test_all():
	seed(793)
	game = Game.new()
	game.save_path = "user://test-fire-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.dock = true
	game.front.hide()
	game.selected = 32
	game.muted = true
	press(KEY_O)
	var yard = game.yard
	yard.set_process(false)
	for mount in 2:
		yard.select_port(mount)
		for n in yard.choices.size():
			yard.change(n)
			press(KEY_SPACE)
			var bench = yard.preview
			for i in (6 if n==4 else 27 if mount==0 else 16):
				bench.fire_tick()
			yard.queue_redraw()
			await capture("bench-%d-%d"%[mount,n])
			print(yard.candidate[mount].model," ",bench.pulses," ",bench.shots.size())
	press(KEY_ESCAPE)
	press(KEY_ESCAPE)
	DirAccess.remove_absolute(game.save_path)
	DirAccess.remove_absolute(game.options.path)
	game.stop_audio()
	quit()
