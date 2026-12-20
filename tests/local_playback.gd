extends "res://tests/cells.gd"

# The audio.py --playback harness supplies three short, original test tones.
func test_all():
	var args = OS.get_cmdline_user_args()
	if not args:
		print("Run python3 tests/audio.py --playback with a display")
		quit(1)
		return
	var path = args[0]
	game = Game.new()
	game.save_path = "user://local-mix-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.front.entered = 1
	var score = game.music
	var bank = score.local
	var j = game.front.jukebox
	bank.portable = path
	bank.folder = path.path_join("personal")
	bank.scan()
	check(bank.files.size()==3,"Discover three portable audio formats")
	press(KEY_J)
	press(KEY_RIGHT)
	await create_timer(.8).timeout
	await capture("music-tracks")
	press(KEY_C)
	await capture("music-custom")
	press(KEY_C)
	for i in [1,2,3]:
		j.choose(game,i)
		var p = score.players[i]
		check(p.stream!=score.TRACKS[i] and p.stream.get_class()==["AudioStreamOggVorbis","AudioStreamMP3","AudioStreamWAV"][i-1],"Loaded external format %d"%i)
		check(absf(score.duration(i)-3.5)<.04,"Correct length for format %d"%i)
		await create_timer(.68).timeout
		check(j.position>.21 and not j.amplitude.is_empty(),"Playhead advances for format %d"%i)
		var peak = 0.0
		for v in j.amplitude:
			peak = maxf(peak,v)
		check(peak>.04,"Live meter responds to format %d"%i)
		j.repeat = true
		p.seek(p.stream.get_length()-.6)
		await create_timer(1.15).timeout
		check(j.track==i and p.playing and j.position<2.2,"Repeat local song %d"%i)
		j.repeat = false
		p.seek(p.stream.get_length()-.7)
		await create_timer(1.35).timeout
		check(j.track==i+1 and score.current==i+1,"Playlist advances after local song %d"%i)
		j.choose(game,i)
		press(KEY_C)
		press(KEY_L)
		check(j.editor.opened,"Edit local music %d"%i)
		for k in 13:
			press(KEY_RIGHT)
		for k in 3:
			press(KEY_DOWN)
		await create_timer(.45).timeout
		check(absf(p.volume_linear-score.gain*db_to_linear(-3.0))<.01,"Per-song trim reaches the music bus")
		if i==1:
			await capture("music-loop-editor")
		press(KEY_T)
		# The audio driver keeps mixing if a frame stalls. Observe the first
		# backward jump after the ending instead of guessing the frame time.
		var end = Time.get_ticks_msec()+6500
		var last = j.position
		var resumed = -1.0
		while Time.get_ticks_msec()<end:
			await process_frame
			if last>2.6 and j.position<last-.5:
				resumed = j.position
				break
			last = j.position
		print("Loop ",i," from ",last," to ",resumed,"s")
		check(resumed>1.24 and resumed<1.94 and p.playing,"Play intro once and loop at 1.3s for format %d"%i)
		press(KEY_HOME)
		press(KEY_ESCAPE)
		press(KEY_C)
	j.choose(game,1)
	game.get_window().files_dropped.emit(PackedStringArray([path.path_join("crucible.mp3")]))
	await create_timer(.65).timeout
	await capture("music-draft")
	check(score.players[1].stream is AudioStreamMP3 and j.position>.2,"Dropped MP3 plays on selected slot")
	score.players[1].seek(score.duration(1)-.72)
	await create_timer(1.4).timeout
	check(j.track==1 and j.position<2.0,"Hold selected destination while editing local music")
	press(KEY_I)
	await create_timer(.45).timeout
	check(score.players[1].stream==score.TRACKS[1] and j.position>.1,"Original starts on request")
	press(KEY_I)
	press(KEY_DELETE)
	press(KEY_ESCAPE)
	press(KEY_ESCAPE)
	game.sector = 0
	game.front.hide()
	game.launch()
	await create_timer(.65).timeout
	check(score.current==1 and score.players[1].playing and bank.enabled(1) and score.players[1].stream!=score.TRACKS[1],"Flight plays local file")
	game.start_wave(game.Routes.BOSS_WAVE)
	await create_timer(1.45).timeout
	check(score.current==4 and score.players[4].playing and score.players[1].stream==score.TRACKS[1],"Release inactive file after fading to boss")
	game.stop_audio()
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	print(checks-failures," of ",checks," local playback checks passed")
	quit(1 if failures else 0)
