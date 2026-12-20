extends "res://tests/run.gd"

func capture(name):
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://"+name+".png")

func test_all():
	seed(77)
	game = Game.new()
	game.save_path = "user://epics-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	game.front.hide()
	game.dock = true
	for i in 8:
		var part = game.gear.roll(i,2,1)
		part.level = 10
		part.affix = i
		game.gear.cargo[i] = part
	game.selected = 7
	game.controls.keyboard_focus = true
	await capture("loot26")
	press(KEY_O)
	await capture("parts26")
	press(KEY_ESCAPE)
	for i in 8:
		game.selected = i
		press(KEY_E)
	game.selected = 33
	await capture("guns26")
	game.launch()
	game.elapsed = 4.1
	var foe = game.spawn_enemy("heavy")
	foe.pos = game.pilot+Vector2(151,-174)
	game.traits.tick(game,1)
	game.traits.grazes = 3
	game.take_drop({"item":game.Gear.Affix.mark(game.gear.roll(4,2))})
	await capture("active26")
	game.finish(false)
	press(KEY_D)
	await capture("receipt26")
	DirAccess.remove_absolute(game.save_path)
	DirAccess.remove_absolute(game.options.path)
	game.stop_audio()
	quit()
