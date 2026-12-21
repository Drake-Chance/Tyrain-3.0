extends "res://tests/run.gd"

func capture(name):
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://"+name+".png")

func test_all():
	seed(389)
	game = Game.new()
	game.save_path = "user://controls-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.front.open(game.Frontend.Page.OPTIONS)
	game.front.entered = 1.0
	await capture("settings-keys")
	press(KEY_K)
	var keys = game.keys
	mouse(keys.cell(6).get_center(),true)
	press(KEY_Z)
	mouse(keys.cell(5).get_center(),true)
	press(KEY_CTRL)
	await capture("remapped")
	mouse(keys.cell(0).get_center(),true)
	press(KEY_M)
	await capture("rejected")
	press(KEY_ESCAPE)
	press(KEY_ESCAPE)
	press(KEY_ESCAPE)
	press(KEY_F1)
	press(KEY_TAB) # Explore comes first. The custom flight keys apply inside gates.
	await capture("remap-guide")
	press(KEY_F1)
	game.school.begin(game)
	game.school.stage = 3
	await capture("remap-course")
	game.school.stop(game,false)
	game.stop_audio()
	await create_timer(.3).timeout
	for path in [game.save_path,game.options.path]:
		DirAccess.remove_absolute(path)
	quit()
