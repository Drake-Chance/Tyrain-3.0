extends "res://tests/cells.gd"

func test_all():
	seed(821)
	game = Game.new()
	game.save_path = "user://mounts-%d.json"%Time.get_ticks_usec()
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
