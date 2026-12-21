extends "res://tests/cells.gd"

func test_all():
	seed(821)
	game = Game.new()
	game.save_path = "user://mounts-%d.json"%Time.get_ticks_usec()
	game.gear.initial()
	check(game.gear.save_game(game.save_path),"Issue training spares")
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	game.front.hide()
	game.dock = true
	game.muted = true
	var inv = game.gear
	game.options.values.reduced_motion = true
	await snap("dock")
	var aim = game.refit.anchor(game,game.picker.origin(game),0,-1)
	click(aim)
	await snap("gun")
	click(game.picker.LIST.get_center())
	await snap("first-list")
	press(KEY_ESCAPE)
	for i in range(14,32):
		var item = inv.roll(i%10,i%4)
		item.level = i%10+1
		if i%3==0:
			item.locked = true
		inv.cargo[i] = item
	for i in range(25):
		var item = inv.graft(i%10)
		item.level = 7
		item.chip = i%4
		inv.reserve[i] = item
	click(game.slot_rect(32).get_center())
	await snap("loaded")
	inv.builds.slots[1] = inv.equipped+inv.supports
	inv.builds.slots[1][0] = inv.reserve[0]
	press(KEY_SPACE)
	click(game.picker.row(4).get_center())
	await snap("list")
	click(game.picker.NEXT_PAGE.get_center())
	await snap("last-page")
	press(KEY_ESCAPE)
	click(game.BAYS[1].get_center())
	await snap("reserve")
	click(game.picker.NEXT.get_center())
	await snap("preview")
	press(KEY_O)
	await snap("yard")
	press(KEY_I)
	await process_frame
	await snap("3d")
	press(KEY_ESCAPE)
	press(KEY_ESCAPE)
	click(game.slot_rect(73).get_center())
	click(game.picker.NEXT.get_center())
	await snap("wing")
	press(KEY_SPACE)
	axis(JOY_AXIS_LEFT_X,.5)
	axis(JOY_AXIS_LEFT_X,0)
	await snap("wing-list")
	inv.supports[2] = null
	click(game.slot_rect(74).get_center())
	await snap("empty")
	inv.reserve.fill(null)
	inv.cargo.fill(null)
	await snap("none")
	game.stop_audio()
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	quit()

func snap(id):
	game.queue_redraw()
	await capture("mounts-"+id)

func click(p):
	mouse(p,true)
	mouse(p,false)
