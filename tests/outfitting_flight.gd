extends "res://tests/run.gd"

# Start from the full training kit to compare two main guns.
# Render at 30 fps with --write-movie.
func test_all():
	seed(574)
	game = Game.new()
	game.save_path = "user://outfitting-reel-%d.json"%Time.get_ticks_usec()
	game.gear.initial()
	check(game.gear.save_game(game.save_path),"Issue training spares")
	root.add_child(game)
	game.set_physics_process(false)
	game.controls.keyboard_focus = true
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	var quick = DisplayServer.get_name()=="headless"
	var yard = game.yard
	var ex
	for frame in 1360:
		match frame:
			33: game.front.open_hangar()
			61: click_part(game.refit.anchor(game,game.picker.origin(game),0,-1))
			109:
				check(game.picker.port==32,"Main gun selected")
				click_part(game.picker.LIST.get_center())
			160:
				check(game.picker.listed,"Two bays in one list")
				click_part(game.picker.row(1).get_center())
			203:
				check(game.selected==9,"Scattergun selected")
				press(KEY_O)
			224: press(KEY_C)
			258: press(KEY_SPACE)
			310:
				check(yard.preview.visible and yard.candidate[0].model==2,"Scattergun preview")
				press(KEY_LEFT)
			369:
				check(yard.preview.visible and yard.candidate[0].model==1,"Twin lance preview")
				press(KEY_I)
			407: press(KEY_SPACE)
			465: press(KEY_SPACE)
			501: press(KEY_E)
			533:
				check(game.gear.equipped[0].model==1,"Install the exact spare")
				press(KEY_ESCAPE)
			542: press(KEY_ESCAPE)
			574: press(KEY_ESCAPE)
			596: press(KEY_F2)
			612: press(KEY_8)
			631: press(KEY_H)
			660:
				press(KEY_ENTER)
				ex = game.front.exercise
		if frame>=384 and frame<489 and yard.inspection.room:
			var phase = (frame-384)/105.0
			yard.inspection.orbit(Vector2(-2.8*sin(phase*PI),1.15*sin(phase*TAU)))
		if game.front.practicing() and not ex.result:
			for tick in 2:
				if ex.tide.active:
					ex.point_ship(Vector2(ex.tide.walls.center(ex.tide.t),644+54*sin(ex.elapsed*1.86)))
				ex.advance(1.0/60)
		if frame%120==0 and ex:
			print(frame,"   ",game.front.page,"   ",ex.elapsed,"   ",ex.tide.centered," turns")
		if not quick:
			await process_frame
	check(ex.passed and ex.tide.centered==9 and ex.tide.perfect==3,"Ace course with nine accurate turns")
	game.stop_audio()
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	print(checks-failures," of ",checks," outfitting and practice checks passed")
	quit(1 if failures else 0)
