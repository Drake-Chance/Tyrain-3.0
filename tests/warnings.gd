extends "res://tests/run.gd"

# Compare each channel with and without the same warning over it. Captures
# are taken after the sidechain compressors but before the master limiter.
var listeners = []
var carriers = []

func measure():
	for listener in listeners:
		listener.clear_buffer()
	await create_timer(.22).timeout
	var readings = []
	for listener in listeners:
		var data = listener.get_buffer(listener.get_frames_available())
		var energy = 0.0
		for point in data:
			energy += point.length_squared()*.5
		readings.append(linear_to_db(sqrt(energy/maxi(data.size(),1))))
	return readings

func test_all():
	game = Game.new()
	game.save_path = "user://alert-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.stop_audio()
	var channels = ["Music","Combat","Alerts"]
	for channel in channels:
		var id = AudioServer.get_bus_index(channel)
		check(id>0,"Bus available "+channel)
		if id<1:
			quit(1)
			return
		var capture = AudioEffectCapture.new()
		capture.buffer_length = 2.0
		listeners.append(capture)
		AudioServer.add_bus_effect(id,capture)
		var input = AudioStreamPlayer.new()
		game.add_child(input)
		input.bus = channel
		input.stream = game.sounds.tide.stream
		input.volume_db = -10
		carriers.append(input)
	check(game.music.players[0].bus=="Music" and game.sounds.fire.bus=="Combat" and game.sounds.tide.bus=="Alerts","Music, guns and warnings are routed separately")
	var tone = AudioStreamWAV.new()
	tone.format = AudioStreamWAV.FORMAT_16_BITS
	tone.mix_rate = 32000
	tone.loop_mode = AudioStreamWAV.LOOP_FORWARD
	tone.loop_end = 3200
	var data = PackedByteArray()
	data.resize(6400)
	for i in 3200:
		data.encode_s16(i*2,roundi(24576*sin(TAU*440*i/32000.0)))
	tone.data = data
	for i in 3:
		carriers[i].stream = tone
		if i<2:
			carriers[i].play()
	await create_timer(.38).timeout
	var dry = await measure()
	carriers[2].play()
	await create_timer(.44).timeout
	var ducked = await measure()
	carriers[2].stop()
	await create_timer(1.28).timeout
	var back = await measure()
	print("Music / Combat / Alerts dBFS, dry ",dry," warning ",ducked," recovered ",back)
	check(dry[0]>-28 and dry[1]>-28 and ducked[2]>-28,"Test signals reach each bus")
	check(dry[0]-ducked[0]>.2 and dry[0]-ducked[0]<3.0,"Modest automatic music dip")
	check(dry[1]-ducked[1]>dry[0]-ducked[0] and dry[1]-ducked[1]<9,"Give alerts space over combat")
	check(absf(back[0]-dry[0])<.35 and absf(back[1]-dry[1])<.35,"Music and combat recover")
	for i in 3:
		carriers[i].stop()
		var id = AudioServer.get_bus_index(channels[i])
		AudioServer.remove_bus_effect(id,AudioServer.get_bus_effect_count(id)-1)
	var field = game.sound_field
	for i in field.VOICES:
		var speaker = field.pool[i]
		speaker.stream = tone
		speaker.volume_db = -80
		speaker.play()
		field.names[i] = "tide"
	check(field.pick("impact")==-1 and field.pick("rail")==-1,"Ordinary fire cannot replace active alerts")
	field.names[8] = "wing"
	check(field.pick("rudder")==8,"Steal background voice first")
	field.emit(game,"rudder",220,1)
	check(field.pool[8].bus=="Alerts" and field.names[8]=="rudder","Spatial turn signal routed to protected bus")
	game.stop_audio()
	game.front.hide()
	game.muted = false
	game.options.values.effects_level = 8
	game.launch()
	game.immune = 0
	for sign_x in [-1,1]:
		game.stop_audio()
		game.clock += 1
		game.pilot = Vector2(720-sign_x*618,654)
		var shot = {"pos":game.pilot+Vector2(33*sign_x,-10),"v":Vector2.DOWN*300}
		game.traits.dodge(game,shot)
		check(not "flyby" in field.names,"Approaching round stays silent")
		shot.pos.y += 14
		game.traits.dodge(game,shot)
		var slot = field.names.find("flyby")
		check(slot>=0 and (field.pool[slot].position.x-720)*sign_x>150,"Close pass panned relative to pilot")
		var cursor = field.cursor
		game.clock += .6
		game.traits.dodge(game,shot)
		check(field.cursor==cursor and not game.traits.grazes,"Do not replay a pass or award an unfitted trait")
		game.immune = 1
		shot.erase("passed")
		game.traits.dodge(game,shot)
		check(field.cursor==cursor and not shot.has("passed"),"Dash immunity skips near misses")
		game.immune = 0
	game.pilot = Vector2(720,640)
	game.stop_audio()
	for mode in 6:
		game.gear.equipped[0] = game.gear.roll(0,2,mode)
		game.fire()
		check(field.names.has(["fire","twin","scatter","arc","rail","drone"][mode]),"Distinct primary voice for mode %d"%mode)
	check(not field.names.has("symbiote"),"No living layer for mechanical guns")
	game.gear.equipped[0] = game.gear.graft(0)
	game.fire()
	check(field.names.has("symbiote"),"Living weapon adds a separate resonant layer")
	game.stop_audio()
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	print(checks-failures," of ",checks," alert checks passed")
	quit(1 if failures else 0)
