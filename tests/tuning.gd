extends "res://tests/run.gd"

func capture(name):
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://"+name+".png")

func test_all():
	seed(416)
	game = Game.new()
	game.save_path = "user://tuning-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	game.front.hide()
	var gear = game.gear
	gear.scrap = 4000
	gear.spores = 8
	gear.equipped[0] = gear.hybrid(0)
	gear.equipped[0].level = 10
	gear.supports[1] = gear.graft(8)
	game.refresh()
	game.selected = 32
	press(KEY_V)
	press(KEY_RIGHT)
	press(KEY_4)
	await capture("bench")
	press(KEY_R)
	for i in 43:
		game.step(1.0/60)
	await capture("bench-trial")
	press(KEY_ESCAPE)
	press(KEY_ENTER)
	await capture("bench-apply")
	press(KEY_ENTER)
	await capture("bench-hangar")
	press(KEY_V)
	press(KEY_DELETE)
	await capture("bench-reset")
	press(KEY_ESCAPE)
	press(KEY_ESCAPE)
	game.selected = 0
	press(KEY_V)
	await capture("bench-cargo")
	DirAccess.remove_absolute(game.save_path)
	game.stop_audio()
	quit()
