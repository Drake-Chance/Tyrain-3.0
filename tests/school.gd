extends "res://tests/run.gd"

# Exercise the same pilot input path during the rendered capture run.
func capture(name):
	if DisplayServer.get_name()!="headless":
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://"+name+".png")
func test_all():
	seed(2893)
	game = Game.new()
	game.save_path = "user://school-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.front.entered = 1
	await capture("schooltitle")
	var school = game.school
	school.begin(game)
	game._process(1/60.0)
	game.step(1/60.0)
	await capture("schoolstart")
	press(KEY_ESCAPE)
	await capture("schoolpause")
	press(KEY_ENTER)
	var seen = []
	for i in 60*100:
		if not school.active:
			break
		if school.stage not in seen and school.age>1.7:
			print("Lesson ", school.stage," elapsed ", school.elapsed)
			seen.append(school.stage)
			await capture("school%d"%school.stage)
		if i%4==0 and school.delay<=0 and school.age>2.0:
			match school.stage:
				0: game.point_ship(school.GATES[school.gate])
				1:
					game.point_ship(school.GATES[3])
					if not school.boosted:
						tap(JOY_BUTTON_B)
				2:
					if game.field.targets:
						game.point_ship(Vector2(game.field.targets.front().pos.x,770))
				3: press(KEY_Q)
				4: press(KEY_Z)
				5:
					var target = game.nearest(game.pilot)
					if target:
						game.point_ship(Vector2(target.pos.x,684))
		game._process(1/60.0)
		game.step(1/60.0)
	print("Complete ",school.report," score ",game.gear.records," in ",school.elapsed, " scrap ",game.gear.scrap)
	await capture("schoolend")
	DirAccess.remove_absolute(game.save_path)
	game.stop_audio()
	await create_timer(.35).timeout
	quit(int(not school.report))
