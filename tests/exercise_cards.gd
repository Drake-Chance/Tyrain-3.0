extends "res://tests/cells.gd"

# Render the manual illustrations using the actual practice flights.
# Use the default 1152 × 720 window and allow three frames for 3D viewports.
func test_all():
	seed(1731)
	game = Game.new()
	game.save_path = "user://illustrations-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	press(KEY_F2)
	var ex = game.front.exercise
	var atlas = Image.create(1088,256*ex.TOPICS.size(),false,Image.FORMAT_RGB8)
	for i in ex.TOPICS.size():
		press(KEY_1+i)
		press(KEY_ENTER)
		if i==4:
			ex.options.values.auto_fire = false
		for tick in [97,154,121,113,199,206,283,228][i]:
			if i==ex.TIDE and ex.tide.active:
				ex.point_ship(Vector2(ex.tide.walls.center(ex.tide.t),647))
			if i==6 and tick==258:
				ex.pulse()
			ex.advance(1./60)
		for j in 3:
			await process_frame
			await RenderingServer.frame_post_draw
		var camera = Rect2i(32,[345,375,405,353,336,117,205,375][i],1088,256)
		var picture = root.get_texture().get_image()
		assert(picture.get_size()==Vector2i(1152,720))
		picture.convert(Image.FORMAT_RGB8)
		atlas.blit_rect(picture,camera,Vector2i(0,i*256))
		press(KEY_ESCAPE)
	assert(atlas.save_webp("res://assets/flight_manual.webp",true,.93)==OK)
	game.stop_audio()
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	quit()
