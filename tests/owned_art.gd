extends "res://tests/cells.gd"

func test_all():
	seed(946)
	game = Game.new()
	game.save_path = "user://copies-%d.json"%Time.get_ticks_usec()
	game.gear.initial()
	check(game.gear.save_game(game.save_path),"Issue training spares")
	root.add_child(game)
	game.set_physics_process(false)
	game.front.hide()
	game.dock = true
	game.muted = true
	game.selected = 32
	game.options.values.reduced_motion = true
	var yard = game.yard
	press(KEY_O)
	await capture("spares-stock")
	mouse(yard.BROWSE.get_center(),true)
	await capture("spares-two")
	make_copies()
	yard.select_port(0)
	mouse(yard.NEXT.get_center(),true)
	mouse(yard.option(8).get_center(),true)
	await capture("spares-eight")
	press(KEY_I)
	for i in 4:
		await process_frame
		await RenderingServer.frame_post_draw
	await capture("spares-inspection")
	press(KEY_C)
	await capture("spares-designs")
	game.stop_audio()
	DirAccess.remove_absolute(game.save_path)
	DirAccess.remove_absolute(game.options.path)
	quit()

func make_copies():
	var inv = game.gear
	for i in 5:
		inv.cargo[14+i] = inv.roll(0,3,i%3)
		inv.cargo[14+i].level = 6+i
	for i in 14:
		inv.reserve[i] = inv.graft(0) if i<4 else inv.roll(0,1+i%3,i%6)
		inv.reserve[i].level = 3+i%8
	inv.reserve[1].chip = 3
	inv.cargo[17].chip = 2
	inv.builds.slots[1] = inv.equipped+inv.supports
	inv.builds.slots[1][0] = inv.reserve[0]
