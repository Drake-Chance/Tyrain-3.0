extends "res://tests/run.gd"

# Uses Godot's actual stereo mixer. Run with a display and --audio-driver Dummy.
var bus = AudioEffectCapture.new()

func measure(x):
	bus.clear_buffer()
	if x!=null:
		game.sfx("rocket",x)
	else:
		game.sfx("rocket")
	await create_timer(.68).timeout
	var data = bus.get_buffer(bus.get_frames_available())
	var rms = Vector2.ZERO
	for frame in data:
		rms += frame*frame
	# Slow draws can add extra silent mixer blocks to the capture. Keep
	# the reference length fixed at the actual number of frames in the cue.
	rms /= maxf(1,game.sounds.rocket.stream.get_length()*AudioServer.get_mix_rate())
	var level = Vector2(sqrt(rms.x),sqrt(rms.y))
	print("Position ",x," / stereo RMS ",level," over ",data.size()," samples")
	return level

func test_all():
	game = Game.new()
	game.save_path = "user://stereo-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.options.values.music = false
	game.stop_audio()
	game.music.gain = 0
	game.front.hide()
	bus.buffer_length = 3.0
	AudioServer.add_bus_effect(0,bus)
	await create_timer(.42).timeout
	var neutral = await measure(null)
	var left = await measure(50)
	var mid = await measure(720)
	var right = await measure(1390)
	check(neutral.x>.001 and absf(neutral.x-neutral.y)<.0001,"Centered reference")
	check(absf(mid.x-mid.y)<.0001 and absf(mid.x-neutral.x)<neutral.x*.1,"No gain jump in the center")
	check(left.x>left.y*1.25 and left.y>0,"Left launch")
	check(right.y>right.x*1.25 and right.x>0,"Right launch")
	check(absf(left.x-right.y)<.0005 and absf(left.y-right.x)<.0005,"Symmetric pan")
	game.set_option("sound",false)
	check(game.sound_field.pool.all(func(channel):return not channel.playing),"Mute stops every active voice")
	# The mix thread can still deliver the tail of the last 650 ms rocket
	# through the limiter. Drain it before capturing a new muted launch.
	await create_timer(.18).timeout
	var quiet = await measure(345)
	check(quiet.length()<.0001,"Mute stops spatial effects")
	game.stop_audio()
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	print(checks-failures," of ",checks," stereo checks passed")
	quit(1 if failures else 0)
