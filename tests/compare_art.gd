extends "res://tests/cells.gd"

func test_all():
	seed(185)
	game = Game.new()
	game.save_path = "user://compare-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	game.front.hide()
	game.dock = true
	game.gear = Gear.new()
	var gear = game.gear
	gear.initial()
	game.refresh()
	game.choose_bay(0)
	await capture("compare-hangar")
	var menu = game.comparison
	press(KEY_X)
	await capture("compare-simple")
	for i in 6:
		gear.equipped[i].chip = 0
		gear.equipped[i].level = 5
	gear.equipped[0].level = 10
	gear.equipped[0].mastery = 1
	for i in 3:
		gear.supports[i].chip = i+1
		gear.supports[i].level = 4
	for i in 21:
		var part = gear.Affix.mark(gear.roll(0,2))
		part.level = 4+i%7
		part.chip = i%4
		gear.reserve[i] = part
	var living = gear.hybrid(0)
	living.level = 10
	living.mastery = 0
	living.chip = 2
	gear.reserve[15] = living
	menu.select_port(0,Gear.RESERVE+15)
	await capture("compare-complex")
	gear.cargo[3] = gear.specimen(0,3)
	gear.equipped[3] = gear.graft(3)
	gear.airframe = 2
	menu.select_port(2,3)
	await capture("compare-vault")
	menu.select_port(8)
	await capture("compare-empty")
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	game.stop_audio()
	quit()
