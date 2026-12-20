extends "res://tests/run.gd"

func capture(name):
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://"+name+".png")

func test_all():
	seed(912)
	game = Game.new()
	game.save_path = "user://convoy-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	game.front.hide()
	game.set_option("difficulty",1)
	for z in 3:
		game.sector = z
		game.launch()
		var field = game.field
		for i in 2:
			var group = field.convoy.groups[i]
			var duration = [0,0,0]
			var best = 9999
			var center = 0
			var last = [Vector2.ZERO,Vector2.ZERO,Vector2.ZERO]
			var units = field.planes[i].sites.slice(-3)
			for j in range(-30,166):
				var stamp = group.start+j*.1
				field.position_planes(stamp)
				for n in 3:
					if units[n] in field.targets and units[n].pos.y<724:
						duration[n] += 1
						last[n] = units[n].pos
				var d = units[1].pos.distance_to(Vector2(720,420))
				if d<best:
					best = d
					center = stamp
			print("zone ",z," group ",i," frames ",duration," best ",center," last ",last)
			game.elapsed = center
			field.tick(game,.01)
			game.queue_redraw()
			if DisplayServer.get_name()!="headless":
				await capture("traffic-%d-%d"%[z,i])
		game.finish(false)
	DirAccess.remove_absolute(game.save_path)
	game.stop_audio()
	quit()
