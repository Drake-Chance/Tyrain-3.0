extends "res://tests/explore_audio.gd"

# Mix the actual Saltglass score on a display with --audio-driver Dummy.
# Step only the encounters by hand, so each order can be recorded alone.
const Tide = preload("res://world/tide.gd")
var run
var fight
var source

func aligned(name):
	var stem = layer.tide_parts[name]
	var length = stem.stream.get_length()
	var phase = stem.get_playback_position()-source.get_playback_position()
	check(stem.playing and stem.bus==&"Music" and stem.stream.loop,"Music part "+name)
	check(absf(length*5-source.stream.get_length())<.01,"Five complete phrases of "+name)
	check(absf(wrapf(phase,-length*.5,length*.5))<.11,"Locked to Whitewater "+name)

func quiet():
	return layer.tide_parts.values().all(func(player): return not player.playing)

func descent():
	mode.hud.confirm()
	game.options.values.music = true
	mode.arrive(Tide.ZONE)
	layer.next_detail = 120
	run = mode.run
	fight = run.tide
	source = game.music.players[layer.WHITEWATER]
	check(layer.rooms[layer.current].stream==layer.library.saltglass,"Saltglass has its own room")
	check(layer.events.detail.stream==layer.library.descent,"Descent through the clouds")
	var mix = await measure("Master","Touchdown",1.44)
	check(mix.length()>.028 and mix.length()<.16,"Room for descent, score and radio")
	aligned("sluice")
	check(layer.tide_parts.size()==1,"Only the machinery at first")
	await create_timer(.75).timeout
	layer.next_detail = 0
	await create_timer(.21).timeout
	check(layer.events.detail.stream==layer.library.buoy and layer.events.detail.position.x>720,
		"Buoy points east to Intake")
	layer.events.detail.stop()
	layer.next_detail = 120
	await open_ship()
	check(quiet(),"Refit suspends music parts")
	await close_ship()
	await create_timer(.29).timeout
	check(not layer.events.detail.playing,"No second descent after a refit")
	aligned("sluice")

func over_water():
	run.pos = Vector2(1580,0)
	run.speed = Vector2(340,0)
	await create_timer(.51).timeout
	var left = await measure("Combat","Port spray")
	check(layer.spray.playing and left.x>left.y*1.06,"Spray trails the pilot")
	var before = layer.spray.pitch_scale
	mode.controller = true
	mode.mouse = Vector2.ZERO
	run.speed = Vector2(-415,0)
	await create_timer(.38).timeout
	var right = await measure("Combat","Starboard spray")
	check(layer.spray.pitch_scale>before and right.y>right.x*1.06,"Wake follows velocity independently of aim")
	mode.controller = false
	mode.hud.open("map")
	await create_timer(.12).timeout
	check(quiet() and not layer.spray.playing,"Map suspends wake and score parts")
	mode.hud.open("")
	await create_timer(.22).timeout
	aligned("sluice")
	run.pos = Tide.SITES[0]
	await create_timer(.77).timeout
	check(not layer.spray.playing,"Flying above land clears spray")
	run.speed = Vector2.ZERO
	# A quiet backing track makes the actual part audible in isolation.
	game.music.gain = 0
	source.seek(74.74)
	await create_timer(.61).timeout
	aligned("sluice")
	var pulse = await measure("Music","Pumps at rest",.81)
	check(pulse.x>.002 and pulse.x<.03,"Quiet but audible machinery across a loop")

func enter_site(index):
	var e = fight.sites[index]
	run.pos = e.pos+Vector2(-298,0)
	run.invincible = 30
	fight.engage(run,e)
	await create_timer(.17).timeout
	check(layer.installation==index,"Engaged "+Tide.name_of(index))

func announce(order,name):
	fight.clear_order()
	fight.arm(run,order)
	var level = await measure("Alerts",order,.41)
	var tell = layer.events.tell
	check(tell.playing and tell.stream==layer.library[name],order+" signature")
	check(tell.stream.get_length()/tell.pitch_scale<fight.target.windup-.05,"Clear the live attack "+order)
	check(level.length()>.01 and level.length()<.076,"Audible and comfortable "+order)
	return level

func exposed():
	await create_timer(.12).timeout
	check(fight.exposed>0 and layer.events.reaction.stream==layer.library.breach,"Opening gets a release sound")
	check(quiet() and not layer.events.tell.playing,"No attack or pressure under a counter")
	# The player stops immediately. Drain the last rendered block before
	# measuring the Music bus, even when the mixer trails a busy frame.
	await create_timer(.10).timeout
	var rest = await measure("Music","Exposed",.27)
	check(rest.length()<.0001,"Only the underlying score remains")
	fight.tick(run,game,fight.exposed+.01)
	await create_timer(.24).timeout

func defeat():
	var e = fight.target
	e.hp = 0
	run.defeat(game,e)
	run.enemies.erase(e)
	var level = await measure("Master",e.title+" and salvage",.96)
	check(level.length()>.018 and level.length()<.25,"Breakup, part and score have room")
	check(layer.installation<0 and not layer.events.tell.playing,"Orders stop on destruction")

func pumps():
	var steam = layer.tide_parts.sluice.volume_linear
	var answer = 0.0
	for i in 2:
		await enter_site(i)
		if i==0:
			await announce("Geyser","geyser")
			fight.pulse(run)
			await exposed()
		var order = fight.SIGNATURE[i]
		var signal_level = await announce(order,order.to_lower())
		check(signal_level.y>signal_level.x,"Warning comes from the active installation")
		check(layer.tide_parts.sluice.volume_linear>steam,"Under fire the pumps grow louder")
		fight.tick(run,game,fight.target.duration+.01)
		await create_timer(.17).timeout
		var fx = layer.events.reaction
		check(fx.playing and fx.stream==layer.library[["spout","cut"][i]],order+" impact")
		var first = fx.get_playback_position()
		fight.tick(run,game,.4)
		await create_timer(.095).timeout
		check(fx.get_playback_position()>first,"Delayed marks do not restart the recording")
		await defeat()
		aligned("shoal")
		check(layer.tide_parts.sluice.volume_linear<steam and layer.tide_parts.shoal.volume_linear>answer,
			"One fewer pump and a stronger answer after "+order)
		steam = layer.tide_parts.sluice.volume_linear
		answer = layer.tide_parts.shoal.volume_linear

func wave():
	var e = fight.target
	e.aim = Vector2.DOWN
	run.pos = e.pos+Vector2(0,312)
	var level = await announce("Breaker","breaker")
	var field = fight.fields.front()
	var gap = field.axis.orthogonal()*field.slot
	check((level.y-level.x)*signf(gap.x)>.002,"Sonar points toward the opening")
	fight.tick(run,game,e.duration+.02)
	await create_timer(.16).timeout
	var crest = layer.events.crest
	check(crest.playing and (crest.position.x-720)*gap.x>0,"The crest takes over at the same bearing")
	run.pos += gap*1.5
	await create_timer(.095).timeout
	check((crest.position.x-720)*gap.x<0,"Passing the gap reverses the bearing")
	run.pos = e.pos+Vector2(0,312)+gap
	fight.tick(run,game,.02)
	var depth = (run.pos-field.start).dot(field.axis)
	fight.tick(run,game,depth*field.duration/field.start.distance_to(field.end)+.04)
	await exposed()
	check(not crest.playing,"Passing through the opening cancels the crest")

func dredge():
	await enter_site(3)
	check(layer.events.reaction.stream==layer.library.foghorn and quiet(),"Dredge takes a breath on arrival")
	await create_timer(.47).timeout
	aligned("dredge")
	var first = layer.tide_parts.dredge.volume_linear
	check(fight.select_order(300)=="Breaker" and fight.power==2,"Remaining South lift powers Dredge Nine")
	await announce("Bloom","bloom")
	fight.pulse(run)
	await exposed()
	fight.target.hp = floori(fight.target.max*.48)
	fight.tick(run,game,.01)
	await create_timer(.14).timeout
	check(layer.events.reaction.stream==layer.library.overdrive and quiet(),"Stage two announces itself")
	await create_timer(.64).timeout
	check(layer.tide_parts.dredge.volume_linear>first,"The answering brass rises in stage two")
	await wave()
	aligned("dredge")
	var music = game.music
	source.stream = music.TRACKS[1]
	source.play()
	await create_timer(.14).timeout
	check(quiet(),"A local track has no added parts")
	await announce("Backwash","breaker")
	game.options.values.effects_level = 0
	await create_timer(.17).timeout
	check(not layer.events.tell.playing and source.playing,"Effects off leaves local music alone")
	game.options.values.effects_level = 8
	source.stream = music.TRACKS[layer.WHITEWATER]
	source.play()
	mode.score(layer.WHITEWATER)
	await create_timer(.64).timeout
	aligned("dredge")
	game.sfx("fire")
	game.sfx("rocket")
	var full = await measure("Master","Dredge with weapons",.68)
	check(full.length()>.031 and full.length()<.18,"Full score leaves room for weapons")
	await defeat()
	await create_timer(.45).timeout
	check(not layer.tide_parts.dredge.playing and layer.events.pickup.stream==layer.library.living,
		"Living part replaces the brass")

func lights():
	await enter_site(2)
	await announce("Bloom","bloom")
	fight.tick(run,game,fight.target.duration+.01)
	await create_timer(.11).timeout
	check(layer.events.reaction.stream==layer.library.spout,"Bloom washes over the shore")
	await defeat()
	await create_timer(.43).timeout
	check(not layer.tide_parts.sluice.playing,"All three pumps are silent")
	aligned("shoal")
	var volume = layer.tide_parts.shoal.volume_linear
	game.options.values.music_level = 3
	await create_timer(.93).timeout
	check(absf(layer.tide_parts.shoal.volume_linear/volume-3.0/7)<.05,"Music slider scales the recovered melody")
	game.options.values.music_level = 0
	await create_timer(.15).timeout
	check(quiet(),"Disabling music clears every stem")
	for i in 3:
		layer.bloom(i)
		var note = await measure("Combat","Bio-light "+str(i+1),.40)
		var ratio = pow(2.0,[0,4,7][i]/12.0)
		check(is_equal_approx(layer.events.light.pitch_scale,ratio) and note.x>.012,"G major triad as lights open")
	mode.arrive(1)
	check(not layer.events.light.playing and quiet() and not layer.spray.playing,"No surface audio follows the pilot")

func audition():
	await descent()
	await over_water()
	await pumps()
	await dredge()
	await lights()
	mode.leave()
	await create_timer(.38).timeout
	var off = await measure("Combat","After Saltglass")
	check(off.length()<.0001 and layer.get_children().all(func(p):return not p.playing),"Every voice closes")
