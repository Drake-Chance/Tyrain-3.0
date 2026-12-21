extends "res://tests/explore_audio.gd"

var run
var convoy
var ship

# Measure against Redshift at its actual game level. First arrival has
# a discovery signal and radio, then machinery and the lost-log beacon.
func profile(label,seconds):
	for bus in meters:
		meters[bus].clear_buffer()
	await create_timer(seconds).timeout
	var music = reading("Music",label)
	var deck = reading("Combat",label)
	var mixed = reading("Master",label)
	check(music.x>.006 and mixed.length()<.135,"Score and effects have headroom at "+label)
	return deck

func drift():
	mode.hud.confirm()
	game.options.values.music = true
	mode.jump(1)
	await profile("Drift arrival",.81)
	check(layer.events.discovery.stream==layer.library.discovery and layer.events.radio.stream==layer.library.radio,
		"Arrival leaves room for both Rook and discovery")
	await create_timer(.26).timeout
	var calm = await profile("Drift at rest",.64)
	check(calm.length()<.05,"Room leaves space for music")
	var beacon = await profile("Beacon",1.20)
	check(beacon.x>beacon.y and beacon.length()>calm.length(),"Nearest distress call is directional")
	layer.next_detail = 60
	layer.events.detail.stop()
	run = mode.run
	convoy = run.convoy
	run.record.taken["2/boss"] = true
	convoy.deploy(run)
	ship = convoy.hauler
	convoy.navigate(1.0/60)
	await create_timer(.21).timeout
	check(ship and not layer.engine,"No engine playback at long range")

func flyby():
	mode.controller = true
	mode.mouse = Vector2(1300,450)
	run.pos = ship.pos+Vector2(300,0)
	run.speed = Vector2(-180,0)
	await create_timer(.48).timeout
	var left = await measure("Combat","Outbound engine")
	var approaching = layer.engine.pitch_scale
	check(left.x>left.y*1.08 and left.x<.045,"Panned motor can be heard over the room")
	check(layer.engine.playing and layer.engine.stream.loop,"One looping source follows the cargo")
	mode.controller = false
	mode.mouse = Vector2.ZERO
	run.pos = ship.pos-Vector2(300,0)
	await create_timer(.48).timeout
	var right = await measure("Combat","Passing engine")
	check(right.y>right.x*1.08 and layer.engine.pitch_scale+.08<approaching,"Movement past the listener changes pan and pitch")
	var before = layer.engine.volume_linear
	game.options.values.effects_level = 4
	await create_timer(.12).timeout
	check(absf(layer.engine.volume_linear/before-.5)<.02,"Live motor respects the effects slider")
	game.options.values.effects_level = 8
	layer.radio()
	await create_timer(.25).timeout
	check(layer.engine.volume_linear<before*.65,"Motor makes room for comms")
	mode.hud.open("map")
	await create_timer(.14).timeout
	check(not layer.engine.playing,"Chart silences moving sources")
	mode.hud.open("")
	await create_timer(.20).timeout
	check(layer.engine.playing,"Back in flight")
	run.pos = Vector2.ZERO
	await create_timer(.91).timeout
	check(not layer.engine.playing,"Fly-by fades out of range")

func intercept():
	run.safe_entry = false
	run.speed = Vector2.ZERO
	run.pos = ship.pos-ship.aim*100
	convoy.tick(run,game,1.0/60,Vector2.ZERO)
	check(convoy.exposed,"Intercept exposes drives")

func boarding():
	intercept()
	await create_timer(.55).timeout
	var full = layer.engine.pitch_scale
	convoy.damage(run,convoy.drive_hp)
	var drive = await measure("Combat","Drive sheared",.49)
	var voice = layer.events.freight
	check(voice.stream==layer.library.brake and drive.x>.012 and drive.x<.05,"Drive shears beneath the weapons")
	check(layer.engine.pitch_scale<full-.065,"Power loss winds the engine down")
	convoy.damage(run,convoy.drive_hp)
	await create_timer(.17).timeout
	check(voice.pitch_scale<1 and voice.playing and convoy.stage==convoy.BOARD,"Deeper final brake")
	convoy.withdraw(run)
	await create_timer(.14).timeout
	convoy.engage(run)
	await create_timer(.14).timeout
	check(not voice.playing,"Returning to a disabled ship never breaks the drive again")
	var last_pitch = 0
	for count in 3:
		convoy.board(run,game,.42)
		var latch = await measure("Combat","Board contact "+str(count+1),.42)
		check(layer.contact==count+1 and voice.stream==layer.library.contact,"Physical tether advances the coupling")
		check(voice.pitch_scale>last_pitch and latch.length()>.01,"Rising contact pitch")
		last_pitch = voice.pitch_scale
	# Re-entering the radius after a short withdrawal never double-counts.
	convoy.distance = 220
	convoy.board(run,game,.56)
	await create_timer(.12).timeout
	convoy.distance = 106
	convoy.board(run,game,.41)
	await create_timer(.12).timeout
	check(not voice.playing and layer.contact==3,"No latch spam on re-entry")
	convoy.board(run,game,.40)
	var mix = await measure("Master","Secured and legendary",.64)
	check(convoy.claimed and not layer.engine.playing and voice.stream==layer.library.secured,"Secured cargo closes the motor")
	check(voice.playing and layer.events.pickup.stream==layer.library.legendary and mix.length()<.14,
		"Coupling and gear both sound without drowning the score")
	await create_timer(.65).timeout
	check(not voice.playing,"Claim sounds once")
	mode.arrive(1)
	await create_timer(.20).timeout
	check(not voice.playing and not layer.engine.playing,"No celebration on return to the same route")

func wake():
	mode.arrive(4)
	layer.next_detail = 60
	convoy = run.convoy
	ship = convoy.hauler
	intercept()
	var music = game.music
	var source = music.players[music.current]
	source.stream = music.TRACKS[1]
	source.play()
	await create_timer(.92).timeout
	convoy.discharge(run,game,1.82)
	# Simulate several physics ticks between frames before the mix.
	convoy.discharge(run,game,.14)
	var sound = await measure("Alerts","Wake",.4)
	var voice = layer.events.freight
	check(sound.length()>.015 and sound.length()<.075 and voice.bus==&"Alerts","Wake gets its own warning channel")
	check(voice.stream==layer.library.wake and voice.stream.get_length()/voice.pitch_scale<convoy.wake.timer-.06,
		"Wake sound clears the first live frame")
	check(not layer.pulse.playing and source.stream==music.TRACKS[1],"No change to a local score")
	convoy.damage(run,convoy.drive_hp)
	await create_timer(.10).timeout
	check(voice.stream==layer.library.brake and voice.bus==&"Combat","Breaking a drive immediately cancels the warning")
	game.options.values.effects_level = 0
	convoy.discharge(run,game,1.82)
	await create_timer(.14).timeout
	check(not layer.engine.playing and not voice.playing,"Effects off silences the whole convoy")
	game.options.values.effects_level = 8
	await create_timer(.19).timeout
	check(layer.engine.playing and not voice.playing,"A missed tell is never replayed late")
	mode.arrive(0)
	check(not layer.engine.playing and not voice.playing,"Travel closes both convoy voices")

func audition():
	await drift()
	await flyby()
	await boarding()
	await wake()
	mode.leave()
	await create_timer(.42).timeout
	var off = await measure("Combat","Back at title")
	check(off.length()<.0001,"No motor or boarding leak")
