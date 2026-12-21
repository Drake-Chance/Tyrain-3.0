extends "res://tests/cells.gd"

func test_all():
	game = Game.new()
	game.save_path = "user://journal-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	game.front.open(game.Frontend.Page.TITLE)
	game.front.entered = 1
	await capture("pt32title")
	game.gear.records["0"] = {"wins":3,"score":187015}
	game.gear.records["ace-0"] = {"wins":1,"score":282815}
	game.front.open(game.Frontend.Page.JOURNAL)
	game.front.entered = 1
	var j = game.front.journal
	for g in j.groups.size():
		for i in j.groups[g].size():
			j.select(game.front,g,i)
			game.front.queue_redraw()
			if i==0 or i==3:
				await capture("jour%d-%d"%[g,i])
			else:
				await process_frame
				await RenderingServer.frame_post_draw
	game.stop_audio()
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	quit()
