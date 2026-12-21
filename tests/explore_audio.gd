extends SceneTree

# Run once headless for the inert path and once with a display and
# --audio-driver Dummy to measure Godot's actual stereo mixer.
const Game = preload("res://main.gd")
var game
var mode
var layer
var meters = {}
var checks = 0
var failures = 0

func _initialize():
	test.call_deferred()

func check(value,why):
	checks += 1
	if not value:
		failures += 1
		push_error(why)

func meter(bus):
	var capture = AudioEffectCapture.new()
	capture.buffer_length = 4.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index(bus),capture)
	meters[bus] = capture

func measure(bus,label,seconds=.44):
	var capture = meters[bus]
	capture.clear_buffer()
	await create_timer(seconds).timeout
	var block = capture.get_buffer(capture.get_frames_available())
	var rms = Vector2.ZERO
	var peak = 0.0
	for frame in block:
		rms += frame*frame
		peak = maxf(peak,maxf(absf(frame.x),absf(frame.y)))
	rms /= maxi(1,block.size())
	rms = Vector2(sqrt(rms.x),sqrt(rms.y))
	check(block.size()>1000 and peak<.96,label+" mixed samples and headroom")
	print("%s    %s    dBFS L/R %.2f / %.2f    peak %.3f"%[label,bus,linear_to_db(rms.x),linear_to_db(rms.y),peak])
	return rms

func bed_checks():
	await create_timer(.25).timeout
	check(layer.events.has("radio") and layer.events.radio.stream==layer.library.radio,"Warrant opens with a radio cue")
	mode.hud.confirm()
	await create_timer(.75).timeout
	mode.hud.open("crew")
	mode.hud.hire()
	check(layer.events.radio.playing and layer.events.radio.stream==layer.library.crew,"Hiring has its own reply")
	mode.radio.speak(mode,3,"Signal lost","",true)
	layer.radio()
	check(layer.events.radio.playing and layer.events.radio.stream==layer.library.lost,"Crew loss takes priority over routine messages")
	var farewell = await measure("Combat","Broken transmission",1.23)
	check(farewell.length()>.012,"Last transmission audible")
	mode.hud.open("")
	var sounds = {}
	for id in 6:
		mode.arrive(id)
		layer.next_detail = 40
		await create_timer(.94).timeout
		var player = layer.rooms[layer.current]
		check(player.playing and player.stream.loop and not layer.rooms[1-layer.current].playing,"Single room remains after crossfade")
		sounds[player.stream.resource_path] = true
		var rms = await measure("Combat",layer.ROOMS[id])
		check(rms.x>.002 and rms.x<.06,"Environmental level "+str(id))
		layer.next_detail = 0
		await create_timer(.16).timeout
		check(layer.events.has("detail") and layer.events.detail.playing,"Distant sound in "+layer.ROOMS[id])
	check(sounds.size()==6,"Distinct area loops")
	mode.hud.open("map")
	await create_timer(.65).timeout
	check(layer.bed_level<.42,"Map softens the room")

func beacon():
	mode.arrive(1)
	mode.run.pos = Vector2(-670,-420)
	await create_timer(.9).timeout
	layer.next_detail = 0
	var left = await measure("Combat","Cinder distress",.98)
	check(left.x>left.y*1.12 and layer.events.detail.stream==layer.library.beacon,"Beacon at the nearest lost log")
	mode.run.pos = Vector2(-1800,-425)
	await create_timer(.16).timeout
	check(layer.events.detail.position.x>720,"Beacon follows the wreck when the listener moves past it")
	mode.run.pos = Vector2.ZERO
	mode.run.record.taken["2/boss"] = true
	layer.next_detail = 0
	var right = await measure("Combat","Blue Mercy distress",.98)
	check(right.y>right.x*1.12,"Beacon switches sides when the first log is secure")
	mode.run.record.taken["3/boss"] = true
	layer.events.detail.stop()
	layer.next_detail = 0
	await create_timer(.16).timeout
	check(not layer.events.detail.playing,"Silence when both records are secure")
	mode.run.record.taken.clear()

func combat():
	mode.arrive(2)
	var run = mode.run
	layer.next_detail = 40
	game.options.values.music = true
	mode.score(12)
	# Keep the source clock running but mute its stem to meter the overlay.
	game.music.gain = 0
	await create_timer(1.1).timeout
	check(not layer.pulse.playing,"No combat rhythm at rest")
	run.enemies.front().engaged = true
	await create_timer(.42).timeout
	check(layer.pulse.playing and layer.tension>0,"Combat layer responds to pursuit")
	run.record.taken[run.map.officer()] = true
	run.map.layout()
	run.pos = run.map.DOOR.get_center()
	await create_timer(.60).timeout
	check(layer.bridge and layer.events.has("bridge"),"Bridge approach cue after breaking the seal")
	check(layer.tension>.72 and is_equal_approx(layer.pulse.pitch_scale,150.0/144),"Tempo follows Magnetite")
	var pulse = await measure("Music","Bridge percussion",.73)
	check(pulse.x>.003 and pulse.x<.05,"Low percussion sits under the score")
	var span = layer.pulse.stream.get_length()
	var phase = game.music.players[12].get_playback_position()*layer.pulse.pitch_scale-layer.pulse.get_playback_position()
	check(absf(wrapf(phase,-span/2,span/2))<.09,"Late combat entry stays on the source beat")
	mode.score(4)
	game.music.gain = 0
	await create_timer(.6).timeout
	check(layer.pulse.playing and is_equal_approx(layer.pulse.pitch_scale,162.0/144),"New tempo for the flagship")
	var gain = layer.pulse.volume_linear
	game.options.values.music_level = 3
	await create_timer(.15).timeout
	check(is_equal_approx(layer.pulse.volume_linear,gain*3/7),"Music slider scales the extra layer")
	game.options.values.music_level = 7
	game.options.values.effects_level = 0
	await create_timer(.24).timeout
	var silent = await measure("Combat","Effects at zero")
	check(silent.length()<.0001 and layer.pulse.playing,"Music independent from effects")
	game.options.values.music_level = 0
	await create_timer(.2).timeout
	silent = await measure("Music","Music at zero")
	check(silent.length()<.0001 and not layer.pulse.playing,"Music at zero stops the rhythm")
	game.options.values.music_level = 7
	game.options.values.effects_level = 8
	game.music.players[4].stream = game.music.TRACKS[1]
	await create_timer(.12).timeout
	check(not layer.pulse.playing,"A replacement track supplies its own rhythm")
	game.music.players[4].stream = game.music.TRACKS[4]
	game.options.values.music = false
	mode.score(12)
	await create_timer(.12).timeout
	check(not layer.pulse.playing,"Music toggle silences the rhythm")
	game.trip.outfit()
	check(not layer.is_processing() and layer.suspended==2,"Refit suspends the freighter")
	game.trip.resume()
	check(layer.area==2 and layer.bridge and layer.next_detail>3.0,"Refit preserves bridge reveal and distant cue timing")

func transitions():
	mode.arrive(1)
	layer.next_detail = 60
	await create_timer(.92).timeout
	game.sfx("loot")
	game.sfx("up")
	check(layer.events.pickup.playing and layer.events.level.playing,"Both reward signals reach the Explore mixer")
	check(layer.events.pickup.stream!=layer.events.level.stream,"Gear and level announcements are distinct")
	var before = layer.events.level.volume_linear
	game.options.values.effects_level = 4
	await create_timer(.13).timeout
	check(is_equal_approx(layer.events.level.volume_linear,before*.5),"Effects slider scales active one-shots")
	game.options.values.effects_level = 8
	game.set_option("sound",false)
	await create_timer(.27).timeout
	var silent = await measure("Master","Master mute")
	check(silent.length()<.0001 and layer.get_children().all(func(p):return not p.playing),"Mute cancels pending sounds")
	game.set_option("sound",true)
	mode.score(10)
	await create_timer(.35).timeout
	var site = mode.run.map.sites.filter(func(s): return s.kind=="stargate").front()
	mode.run.pos = site.pos
	game.trip.inspect(site)
	game.trip.launch()
	check(layer.area==-1 and layer.rooms.all(func(p):return not p.playing),"No room alongside the sortie")
	var out = await measure("Combat","Outbound",.86)
	check(out.length()>.009 and layer.events.gate.stream==layer.library.cross,"Gate stretches outward")
	await create_timer(.6).timeout
	check(not layer.is_processing() and not layer.events.gate.playing,"Transit stops processing after crossing")
	game.finish(false)
	game.trip.resume()
	var back = await measure("Combat","Inbound",.86)
	check(back.length()>.009 and layer.events.gate.stream==layer.library["return"],"Return tail survives room entry")
	check(layer.area==1 and layer.rooms[layer.current].playing,"Picket Drift restores its ambience")
	game.options.values.music = true
	mode.score(10)
	mode.run.enemies.front().engaged = true
	await create_timer(.56).timeout
	meters.Alerts.clear_buffer()
	game.sfx("alarm")
	var mixed = await measure("Master","Full mix with warning",.45)
	var warnings = meters.Alerts.get_buffer(meters.Alerts.get_frames_available())
	var total = 0.0
	for sample in warnings:
		total += sample.length_squared()
	check(mixed.length()>.03 and layer.pulse.playing and total>1.0,"Score and environmental layers coexist with a warning")
	check(layer.library.size()==19,"All synthesized sounds played")
	mode.leave()
	check(not layer.is_processing() and layer.get_children().all(func(p):return not p.playing),"Title leaves no Explore voices")
	await create_timer(.26).timeout
	var off = await measure("Combat","After leaving")
	check(off.length()<.0001,"No ambient leak after exit")

func test():
	game = Game.new()
	game.save_path = "user://explore-audio-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.hide()
	game.options.values.music = false
	mode = game.arcade
	layer = mode.ambience
	if DisplayServer.get_name()=="headless":
		mode.start()
		mode.arrive(1)
		layer.ping("up")
		layer.radio(true)
		layer.transit(false)
		check(not layer.is_processing() and not layer.get_child_count() and layer.library.is_empty(),"No headless voices or decoding")
	else:
		for bus in ["Master","Combat","Music","Alerts"]:
			meter(bus)
		mode.start()
		await bed_checks()
		await beacon()
		await combat()
		await transitions()
		for bus in meters:
			var id = AudioServer.get_bus_index(bus)
			AudioServer.remove_bus_effect(id,AudioServer.get_bus_effect_count(id)-1)
	game.stop_audio()
	var path = game.save_path
	var config = game.options.path
	game.free()
	for file in [path,path+".bak",config]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	print(checks-failures," of ",checks," Explore audio checks passed")
	quit(int(failures>0))
