extends "res://tests/run.gd"

func capture(name):
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://"+name+".png")

func test_all():
	seed(86)
	game = Game.new()
	game.save_path = "user://yard-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.front.hide()
	game.gear.spores = 12
	game.gear.scrap = 1456
	game.selected = 0
	game.controls.keyboard_focus = true
	var yard = game.yard
	await capture("hardware")
	press(KEY_O)
	await capture("yard")
	press(KEY_TAB)
	await capture("brood")
	press(KEY_R)
	for i in 210:
		game.step(1.0/60.0)
		if i==183:
			game.support.command(game,0)
	await capture("brood-flight")
	press(KEY_ESCAPE)
	press(KEY_TAB)
	yard.select_port(6)
	yard.change(3)
	press(KEY_E)
	await capture("grow")
	press(KEY_E)
	press(KEY_ESCAPE)
	await capture("installed")
	for i in 4:
		game.gear.airframe = i
		press(KEY_O)
		press(KEY_TAB)
		yard.select_port(9)
		await capture("biology%d"%i)
		press(KEY_ESCAPE)
	game.stop_audio()
	await create_timer(.2).timeout
	DirAccess.remove_absolute(game.save_path)
	quit()
