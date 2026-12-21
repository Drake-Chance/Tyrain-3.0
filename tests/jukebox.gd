extends "res://tests/run.gd"

func capture(name):
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://"+name+".png")

func test_all():
	seed(314)
	game = Game.new()
	game.save_path = "user://player-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	await create_timer(.5).timeout
	await capture("jukebox-title")
	press(KEY_J)
	press(KEY_LEFT)
	var j = game.front.jukebox
	var score = game.music
	await create_timer(1.14).timeout
	await capture("jukebox")
	check(j.position>.12 and j.amplitude.size()==66,"Live playback and levels")
	var peak = 0.0
	for v in j.amplitude:
		peak = maxf(peak,v)
	check(peak>.02,"Spectrum responds to actual music")
	press(KEY_SPACE)
	await create_timer(.15).timeout
	var saved_time = j.position
	await create_timer(.3).timeout
	check(j.position==saved_time and score.players[j.track].stream_paused,"Pausing freezes transport")
	press(KEY_SPACE)
	var current = score.players[j.track]
	current.seek(current.stream.get_length()-.9)
	await create_timer(1.5).timeout
	check(j.track==0 and score.current==0,"Advance at end of track")
	press(KEY_L)
	current = score.players[0]
	current.seek(current.stream.get_length()-.9)
	await create_timer(1.5).timeout
	check(j.track==0 and score.current==0 and j.position<4,"Repeat single track")
	press(KEY_TAB)
	press(KEY_DOWN)
	press(KEY_DOWN)
	press(KEY_RIGHT)
	await capture("jukebox-fx")
	press(KEY_SPACE)
	press(KEY_ESCAPE)
	await create_timer(.5).timeout
	check(score.current==0 and score.players[0].playing and j.listener==null,"Exit restores title and releases audio analyzer")
	game.front.open(game.Frontend.Page.ROUTES)
	press(KEY_ENTER)
	game.pilot = Vector2(720,564)
	game.damage(10,Vector2(.71,-.6))
	game.impacts.detonate(Vector2(481,332),146,null,true)
	game.impacts.detonate(Vector2(972,238),90)
	game.impacts.detonate(Vector2(530,626),84)
	game.impacts.detonate(Vector2(745,197),182,null,true)
	for i in 13:
		game.update_effects(1.0/60)
	for i in 5:
		var e = game.spawn_enemy(["dart","dive","heavy","rail","weaver"][i])
		e.pos = Vector2(174+i*269,216+cos(i*3.4)*53)
		if i==2:
			game.fan(e,5,0,245,.31,15)
	for b in game.shots:
		for n in 30:
			game.advance_round(b,1.0/60)
	await capture("shock")
	game.options.values.low_flash = true
	game.options.values.reduced_motion = true
	await capture("shock-reduced")
	game.stop_audio()
	await create_timer(.3).timeout
	DirAccess.remove_absolute(game.save_path)
	print(checks-failures," of ",checks," playback checks passed, peak ",peak)
	quit(int(failures>0))
