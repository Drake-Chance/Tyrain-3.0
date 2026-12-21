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
	meters[bus].clear_buffer()
	await create_timer(seconds).timeout
	return reading(bus,label)

func reading(bus,label):
	var capture = meters[bus]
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
	for id in layer.ROOMS.size():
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
	check(sounds.size()==layer.ROOMS.size(),"Distinct area loops")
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
	await open_ship()
	check(layer.area==2 and layer.bed_level<.6 and not layer.pulse.playing,"Ship lowers the room and silences combat")
	await close_ship()
	check(layer.area==2 and layer.bridge and layer.next_detail>3.0,"Refit preserves bridge reveal and distant cue timing")

func open_ship():
	mode.hud.inventory()
	await create_timer(.38).timeout
	check(game.ship_ui.visible and layer.last_panel=="stash","Ship blocks combat cues")

func close_ship():
	game.ship_ui.key(KEY_ESCAPE)
	await process_frame
	check(not game.ship_ui.visible and mode.hud.panel=="","Back returns to the same encounter")

func prizes():
	mode.arrive(1)
	layer.next_detail = 60
	await create_timer(.95).timeout
	game.sfx("loot")
	layer.reward({"tier":1})
	check(layer.events.pickup.stream==layer.library.pickup,"Ordinary pickup stays on one voice")
	var grades = {"epic":{"tier":2},"legendary":{"tier":3},"living":{"tier":3,"living":true},"bounty":{"tier":2,"bounty":1}}
	for name in grades:
		var part = grades[name]
		layer.reward(part)
		layer.reward({"tier":1})
		game.sfx("loot")
		check(layer.events.pickup.stream==layer.library[name],"One "+name+" cue takes priority over the generic sound")
		var sound = await measure("Combat",name,.75)
		check(sound.x>.015 and sound.x<.06,"Audible "+name+" chime with room for combat")
	layer.reward({"tier":2})
	layer.reward({"tier":3})
	layer.reward({"tier":2})
	game.sfx("up")
	check(layer.events.pickup.stream==layer.library.legendary and layer.events.level.volume_linear<.17,"Simultaneous drops keep the best sound under a quieter level up")
	game.options.values.effects_level = 0
	await create_timer(.12).timeout
	layer.reward({"tier":2,"bounty":1})
	check(not layer.events.pickup.playing,"Effects at zero cancels and suppresses reward sounds")
	game.options.values.effects_level = 8

func horn_call(fight):
	var score = game.music
	var source = score.players[10]
	var rows = score.BPM[10]/15.0
	# Enter just before a chord change. Verify the actual note attacks,
	# including the change from F to Db in bar three of Redshift.
	source.seek(30.5/rows)
	await create_timer(.05).timeout
	meters.Music.clear_buffer()
	fight.active = true
	var heard = 0
	var limit = Time.get_ticks_msec()+1800
	while heard<4 and Time.get_ticks_msec()<limit:
		await process_frame
		if layer.phrase_track!=10 or layer.next_note<=heard:
			continue
		var part = layer.CALL[heard]
		var row = layer.start_row+part[0]
		var now = source.get_playback_position()+AudioServer.get_time_since_last_mix()
		check(absf(now-row/rows)<.095,"Brass attack %d lands on the current sixteenth"%heard)
		var player = layer.horns[heard%3]
		var key = (53 if row<32 else 49)+part[1]
		var pitch = pow(2.0,(key-(55 if heard==3 else 50))/12.0)
		check(player.bus==&"Music" and is_equal_approx(player.pitch_scale,pitch),"Horn follows current chord %d"%heard)
		heard += 1
	check(heard==4 and layer.phrase==layer.CALL,"Leader has a distinct four-note entrance")
	var level = reading("Music","Isolated brass")
	check(level.x>.005 and level.x<.036,"Entrance leaves room for score")
	game.options.values.music_level = 3
	await create_timer(.14).timeout
	check(is_equal_approx(layer.horns[0].volume_linear,.3*layer.CALL.back()[2]),"Music slider scales the current held note")
	game.options.values.music_level = 7
	fight.withdraw(mode.run)
	await create_timer(.09).timeout
	check(layer.phrase_track<0 and layer.horns.all(func(p):return not p.playing),"Retreat silences the phrase without a victory")

func pursuit():
	game.options.values.music = true
	mode.arrive(1)
	layer.next_detail = 60
	var score = game.music
	score.gain = 0
	var fight = mode.run.pursuit
	check(fight.leader!=null and not fight.active,"Picket pursuit available")
	await create_timer(.7).timeout
	await horn_call(fight)
	# Keep a local song playing during the attack tells. The gameplay
	# warnings are still required even with a replacement score.
	var source = score.players[10]
	source.stream = score.TRACKS[1]
	source.play()
	fight.engage(mode.run)
	await create_timer(.2).timeout
	check(layer.phrase_track<0,"A custom score does not acquire a brass part")
	var side = -1
	# Trigger the actual attack scheduler in all five areas, including
	# the quick second dash and each shared secondary attack.
	for test_case in [[1,1,"rush"],[2,0,"mines"],[3,0,"volley"],[4,0,"shockwave"],
			[4,3,"volley"],[5,3,"shockwave"],[5,1,"volley"],[5,0,"sights"]]:
		if mode.run.map.area!=test_case[0]:
			mode.arrive(test_case[0])
			fight = mode.run.pursuit
			mode.run.pos = fight.leader.home+Vector2(50,0)
			fight.tick(mode.run,game,1.0/60,Vector2.ZERO)
			check(fight.active,"Proximity activates "+fight.leader.title)
		var e = fight.leader
		e.pos = mode.run.pos+Vector2(side*530,0)
		e.phase = test_case[1]
		fight.arm(mode.run)
		var alert = await measure("Alerts",e.hint,e.windup+.09)
		var tell = layer.events.tell
		check(tell.stream==layer.library[test_case[2]],"Recognizable "+e.hint+" warning")
		check(tell.stream.get_length()/tell.pitch_scale<e.windup-.05,"Warning clears the muzzle flash")
		check((alert.y-alert.x)*side>.002 and alert.length()<.067,"Attack direction and comfortable cue level")
		# The audio thread can finish a short 2D clip before the render
		# thread receives the completion event on a busy software display.
		await create_timer(.18).timeout
		check(not tell.playing and layer.last_tell==fight.cue,"No repeat on a stationary windup")
		side = -side
	fight.arm(mode.run)
	await create_timer(.12).timeout
	fight.counter(mode.run,1.25)
	await create_timer(.1).timeout
	check(not layer.events.tell.playing,"Interrupted windup cancels its warning")
	fight.complete(mode.run,game)
	mode.radio.speak(mode,3,"Clear")
	game.sfx("fire")
	await create_timer(.16).timeout
	check(layer.events.pickup.stream==layer.library.bounty,"The captured prototype supersedes the regular loot ping")
	check(layer.phrase==layer.ANSWER and layer.events.radio.playing and layer.events.pickup.playing,"Brass answer, radio and bounty coexist")
	var mixed = await measure("Master","Victory with gear and radio",.62)
	check(mixed.length()>.04 and mixed.length()<.16,"Resolution sits in the score")
	mode.arrive(0)
	check(layer.phrase_track<0 and not layer.engaged,"A new location clears the encounter")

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
	var heard = layer.ROOMS+layer.PRIZES+["beacon","bridge","crew","cross","discovery","gantry",
		"horn_hit","horn_hold","level","lost","mines","monitor","pickup","pursuit","radar",
		"radio","return","rush","shockwave","sights","volley"]
	check(heard.all(func(id):return layer.library.has(id)),"All room, pursuit and travel sounds played")
	mode.leave()
	check(not layer.is_processing() and layer.get_children().all(func(p):return not p.playing),"Title leaves no Explore voices")
	await create_timer(.26).timeout
	var off = await measure("Combat","After leaving")
	check(off.length()<.0001,"No ambient leak after exit")

func audition():
	await bed_checks()
	await beacon()
	await combat()
	await prizes()
	await pursuit()
	await transitions()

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
		layer.reward({"tier":2,"bounty":1})
		layer.radio(true)
		layer.transit(false)
		mode.arrive(layer.Region.SALT)
		layer.bloom(0)
		check(not layer.is_processing() and not layer.get_child_count() and layer.library.is_empty(),"No headless voices or decoding")
	else:
		for bus in ["Master","Combat","Music","Alerts"]:
			meter(bus)
		mode.start()
		await audition()
		for bus in meters:
			var id = AudioServer.get_bus_index(bus)
			AudioServer.remove_bus_effect(id,AudioServer.get_bus_effect_count(id)-1)
	game.stop_audio()
	# Let the mixer drain voices that received stop on this frame.
	if DisplayServer.get_name()!="headless":
		await create_timer(.26).timeout
	var path = game.save_path
	var config = game.options.path
	game.free()
	for file in [path,path+".bak",config]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	print(checks-failures," of ",checks," Explore audio checks passed")
	quit(int(failures>0))
