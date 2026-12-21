extends "res://tests/explore_audio.gd"

# Inspect the Godot stereo mixer. Leave the audio and song clocks running,
# but advance the real foundry by hand so we can isolate individual cues.
const Ash = preload("res://world/ash.gd")
var run
var f
var mix
var source
var music

func quiet():
	return mix.parts.values().all(func(p):return not p.playing)

func clear_deck():
	return mix.emitters.values().all(func(p):return not p.playing)

func aligned(id):
	var p = mix.parts[id]
	var length = p.stream.get_length()
	var delta = p.get_playback_position()-source.get_playback_position()
	check(p.playing and p.stream.loop and p.bus==&"Music","Music channel "+id)
	check(absf(length-12.8)<.01 and absf(wrapf(delta,-length*.5,length*.5))<.121,
		"Eight bars in phase with Magnetite "+id)

func descent():
	mode.hud.confirm()
	run = mode.run
	music = game.music
	game.options.values.music = true
	run.record.taken[Ash.SAFE] = true
	mode.arrive(layer.Region.CINDER)
	source = music.players[mode.track]
	source.seek(14.4)
	await create_timer(.72).timeout
	var before = source.get_playback_position()
	run.pos = Ash.LIFT
	mode.interact(run.map.sites.filter(func(s):return s.kind=="lift").front())
	f = run.forge
	mix = layer.foundry
	layer.next_detail = 100
	check(layer.events.detail.stream==layer.library.lower and mode.transit.lift,"Lowering the cage")
	check(mode.track==mix.MAGNETITE and before>=14 and source.get_playback_position()>=before-.1,"No reset between decks")
	var landing = await measure("Master","Cage brake and opening call",1.41)
	check(landing.length()>.041 and landing.length()<.192,"Lift and radio leave headroom")
	check(layer.rooms[layer.current].stream==layer.library.foundry,"A new room opens")
	check(clear_deck(),"No distant tactical warning at the entrance")
	aligned("capstan")
	game.trip.outfit()
	check(quiet(),"Refit suspends Magnetite parts")
	game.trip.resume()
	await create_timer(.42).timeout
	check(not layer.events.detail.playing,"Refit never replays the descent")
	aligned("capstan")

func score():
	run.pos = Ash.CACHE[0]
	music.gain = 0
	await create_timer(.83).timeout
	aligned("gallery")
	check(clear_deck() and not mix.parts.has("pistons"),"No flame signal behind gallery bulkheads")
	var verse = await measure("Music","Cool gallery",.88)
	check(verse.x>.006 and verse.length()<.05,"Audible but quiet response in a side gallery")
	var gain = mix.parts.gallery.volume_linear
	game.options.values.music_level = 3
	await create_timer(.95).timeout
	check(absf(mix.parts.gallery.volume_linear/gain-3./7)<.038,"Active part follows music slider")
	game.options.values.music_level = 7
	source.seek(source.stream.get_length()-.34)
	await create_timer(.85).timeout
	aligned("gallery")
	run.pos = Vector2(-954,26)
	await create_timer(1.42).timeout
	aligned("pistons")
	check(not mix.parts.gallery.playing,"The hot route trades strings for machinery")
	var iron = await measure("Music","Smelting lane",.77)
	check(iron.x>.009 and iron.length()<.055,"Accent clear against the pulse")
	source.stream = music.TRACKS[0]
	source.play()
	await create_timer(.21).timeout
	check(quiet() and source.playing,"Custom tracks receive no overlay")
	source.stream = music.TRACKS[mix.MAGNETITE]
	source.play()
	mode.score(mix.MAGNETITE)

func jet():
	var h = f.plumes.front()
	run.pos = h.pos-Vector2(575,0)
	run.speed = Vector2.RIGHT*395
	f.vent(run,game,h,h.timer-h.delay+.01,false)
	await create_timer(.14).timeout
	check(mix.emitters[0].playing,"An approaching pilot hears the offscreen warning")
	run.pos = h.pos-Vector2(186,0)
	run.speed = Vector2.ZERO
	var right = await measure("Alerts","Valve to starboard",.32)
	var voice = mix.emitters[0]
	check(voice.playing and voice.stream==layer.library.valve and voice.bus==&"Alerts","Safety valve before the plume")
	check(right.y>right.x*1.19 and right.y>.009 and right.y<.06,"Warning placement and comfortable level")
	f.vent(run,game,h,.4,false)
	mode.hud.open("map")
	await create_timer(.19).timeout
	check(quiet() and clear_deck(),"Map suspends both conductor and pressure")
	mode.hud.open("")
	await create_timer(.15).timeout
	check(voice.playing and voice.get_playback_position()>.39,"Return mid-warning after consulting the map")
	f.vent(run,game,h,h.timer+.015,false)
	run.pos = h.pos+Vector2(186,0)
	mode.controller = true
	mode.mouse = Vector2(1400,421)
	var left = await measure("Combat","Crossing the plume",.43)
	check(voice.playing and voice.stream==layer.library.plume and voice.bus==&"Combat","Burn follows the warning")
	check(left.x>left.y*1.14 and voice.position.x<720,"Controller pilot hears the jet behind them")
	mode.controller = false
	game.options.values.effects_level = 0
	await create_timer(.15).timeout
	check(clear_deck() and not quiet(),"Zero effects leaves the score running")
	game.options.values.effects_level = 8
	f.vent(run,game,h,h.timer+.005,false)
	await create_timer(.17).timeout
	check(clear_deck(),"The cool interval is quiet")

func announce(order,id):
	f.clear_order()
	f.arm(run,order)
	var e = f.twins[f.source]
	var sound = await measure("Alerts",order,.35)
	var call = layer.events.tell
	check(call.playing and call.stream==layer.library[id],"Specific warning for "+order)
	check(call.stream.get_length()/call.pitch_scale<e.windup-.045,"Warning resolves before "+order)
	check(sound.length()>.012 and sound.length()<.086,"Comfortable warning for "+order)
	check((sound.y-sound.x)*signf(e.pos.x-run.pos.x)>.004,"Firing ship bearing for "+order)
	e.windup = 0
	f.release(run,game,e)
	if order=="Stamp":
		f.tick(run,game,f.LUNGE+.01)
	await create_timer(.19).timeout
	check(not call.playing,"No warning after firing "+order)
	if order=="Stamp":
		var recoil = layer.events.crest
		check(recoil.playing and recoil.stream==layer.library.recoil,"Stamp lands with a single weighty blow")
		check((recoil.position.x-720)*(e.tip.x-run.pos.x)>=0,"Impact comes from the end of the charge lane")
	f.clear_order()

func wire():
	run.pos = Ash.CENTER-Vector2(310,0)
	run.invincible = 15
	f.engage(run)
	var rising = await measure("Alerts","Conductor forming",.48)
	var cable = mix.emitters[mix.WIRE]
	check(cable.stream==layer.library.converge and rising.y>rising.x*1.29,"Two coils converge to starboard")
	f.wire(run,game,f.delay+.002,run.pos,false,f.twins[0].pos,f.twins[1].pos)
	await create_timer(.34).timeout
	aligned("twins")
	check(cable.playing and cable.stream==layer.library.hotwire and cable.bus==&"Combat","Conductor runs between active twins")
	var far = cable.volume_linear
	run.pos = Ash.CENTER+Vector2(51,0)
	await create_timer(.17).timeout
	check(cable.volume_linear>far and cable.position.x<720,"Conductor grows closer and crosses the listener")
	run.pos = Ash.CENTER+Vector2(259,0)
	await announce("Volley","locking")
	run.pos = Ash.CENTER-Vector2(288,0)
	await announce("Crosscut","crosscut")
	await announce("Shatter","shatter")
	run.pos = f.twins[0].pos-Vector2(300,0)
	await announce("Stamp","stamp")
	mode.hud.open("pause")
	await create_timer(.14).timeout
	check(not cable.playing and quiet(),"Paused live wire is silent")
	mode.hud.open("")
	await create_timer(.19).timeout
	check(cable.playing,"Live wire resumes")
	f.withdraw(run)
	await create_timer(.21).timeout
	check(clear_deck() and not layer.events.tell.playing,"Retreat cuts the conductor")

func opening():
	for e in f.twins:
		e.pos = e.home
	f.engage(run)
	var p = Ash.CENTER-Vector2(92,0)
	run.pos = p
	f.wire(run,game,f.delay+.001,p,false,f.twins[0].pos,f.twins[1].pos)
	f.arm(run,"Shatter")
	music.gain = 0
	await create_timer(.32).timeout
	run.dash = 0
	run.boost(game,Vector2.RIGHT)
	run.steer(Vector2.RIGHT,run.DASH_TIME)
	f.wire(run,game,run.DASH_TIME,p,true,f.twins[0].pos,f.twins[1].pos)
	var shorted = await measure("Master","Dash short",.36)
	check(f.shorts==1 and run.perfect_dash and f.stun>0,"A real dash crossed the wire")
	check(layer.events.crest.stream==layer.library.short and layer.events.crest.playing,"Single discharge from the crossing")
	check(shorted.length()>.025 and shorted.length()<.2,"Discharge fits under the dash")
	check(clear_deck() and quiet() and not layer.events.tell.playing,"No charged attack or added score in the opening")
	var space = await measure("Music","Exposed machines",.33)
	check(space.length()<.0001,"Music leaves room for the player's counter")
	mode.score(mix.MAGNETITE)
	f.tick(run,game,f.stun+.008)
	await create_timer(.36).timeout
	check(mix.emitters[mix.WIRE].stream==layer.library.converge,"Charging resumes after stun")

func defeat(i):
	var e = f.twins[i]
	e.hp = 0
	run.defeat(game,e)
	run.enemies.erase(e)

func answer():
	check(layer.phrase==layer.TAPE and layer.next_note==0,"The recorder waits two beats after the radio")
	await create_timer(.36).timeout
	check(layer.next_note==0,"No notes over the opening transient")
	await create_timer(.92).timeout
	check(layer.next_note>0 and layer.horns.any(func(p):return p.playing and p.stream==layer.library.recorder),
		"The tape plays against "+music.NAMES[layer.phrase_track])
	await create_timer(2.61).timeout
	check(layer.phrase_track<0,"The recording ends once")

func reel():
	var survivor = f.twins[f.solo]
	run.pos = survivor.pos-Vector2(460,0)
	f.tick(run,game,f.transfer+.01)
	check(f.order=="Reel" and f.coil>0,"Survivor throws the recovered conductor")
	var whir = await measure("Alerts","Retracting ratchet",.57)
	check(whir.y>whir.x*1.24 and layer.events.tell.stream==layer.library.reel,"Ratchet at the surviving hull")
	f.tick(run,game,.51)
	mode.hud.open("map")
	await create_timer(.12).timeout
	check(not layer.events.tell.playing,"The chart silences a charging Reel")
	mode.hud.open("")
	await create_timer(.17).timeout
	var tell = layer.events.tell
	check(tell.playing and tell.get_playback_position()>.49 and absf(tell.pitch_scale-1.0)<.03,
		"The second half of the Reel resumes at the same pitch")
	f.tick(run,game,survivor.windup+.01)
	check(f.reel.live and f.last_impact=="Reel","Rotating wire is live")
	# Inside the safe hub, turn past both sides of the listener.
	run.pos = survivor.pos
	f.sweep(run,game,survivor,.79,run.pos,false)
	await create_timer(.15).timeout
	var cable = mix.emitters[mix.WIRE]
	check(cable.stream==layer.library.unwind and cable.playing and cable.position.x<720,
		"The sweep starts on the left")
	f.sweep(run,game,survivor,.88,run.pos,false)
	await create_timer(.16).timeout
	check(cable.position.x>720 and not layer.events.tell.playing,"The live wire passes to the right")
	run.hit(survivor,f.coil)
	await create_timer(.23).timeout
	var report = layer.events.crest
	check(not f.coil and f.crack>0 and quiet() and clear_deck(),"Breaking the shield opens a second gap")
	check(report.playing and report.stream==layer.library.shedding,"The shield has its own release")
	await create_timer(.26).timeout
	check(report.get_playback_position()>.32,"A shield break rings only once")
	f.tick(run,game,f.stun+.01)
	await create_timer(.41).timeout
	aligned("solo")

func victory():
	defeat(0)
	var cry = await measure("Master","Anvil alone",.47)
	check(cry.length()>.034 and cry.length()<.22,"Rupture and survivor have room")
	check(layer.events.crest.stream==layer.library.unpaired and clear_deck(),"One survivor, no wire")
	aligned("solo")
	await create_timer(.97).timeout
	check(not mix.parts.twins.playing,"A single voice takes the duet")
	await reel()
	defeat(1)
	mode.radio.intercept(mode)
	check(f.won and run.record.taken.has(Ash.RECORDING) and mode.radio.who==mode.radio.JADE,"Jade's tape recovered")
	await answer()
	aligned("gallery")
	check(not mix.parts.solo.playing and clear_deck(),"Only the restored melody remains")
	run.pos = Ash.EXIT
	mode.interact(run.map.sites.front())
	check(layer.events.detail.stream==layer.library.hoist and quiet(),"A rising cable on return to Cinder")
	check(layer.area==layer.Region.CINDER and mode.track==mix.MAGNETITE,"Same music above the shaft")
	mode.arrive(layer.Region.COURT)
	check(mode.radio.who==mode.radio.VOSS,"Voss recognizes the recording")
	await answer()
	mode.radio.keyed = true
	mode.radio.speak(mode,mode.radio.VOSS,"Jam that frequency.")
	check(layer.phrase_track<0,"Voss's combat transmission never replays the tape")

func weapon():
	game.gear.supports[0] = f.salvage
	mode.arrive(layer.Region.DRIFT)
	run.safe_entry = false
	run.spawn("target",run.pos+Vector2.UP*187,3)
	run.dash = 0
	run.boost(game,Vector2.UP)
	var field = await measure("Master","Bellwire on the Drift",.27)
	var arc = layer.events.bellwire
	check(arc.playing and arc.stream==layer.library.bellwire and field.length()>.031,"Bellwire sounds on a live chain")
	var gate = run.map.sites.filter(func(s):return s.kind=="stargate").front()
	run.pos = gate.pos
	game.trip.inspect(gate)
	game.trip.launch()
	await create_timer(1.58).timeout
	check(not layer.is_processing(),"No underlying Explore audio in a sortie")
	game.dash = 0
	var e = game.spawn_enemy("heavy")
	e.pos = game.pilot-Vector2(26,149)
	game.steer(.016,Vector2.LEFT,true)
	var remote = await measure("Combat","Bellwire beyond the gate",.23)
	check(game.bellwire.links and arc.playing and layer.is_processing(),"The same captured weapon answers beyond the gate")
	check(remote.length()>.02 and remote.length()<.22,"Gate weapon has headroom")
	await create_timer(.64).timeout
	check(not layer.is_processing() and not arc.playing,"The chain cannot keep Explore awake")
	game.finish(false)
	game.trip.resume()

func audition():
	await descent()
	await score()
	await jet()
	await wire()
	await opening()
	await victory()
	await weapon()
	mode.arrive(Ash.ZONE)
	game.set_option("sound",false)
	await create_timer(.29).timeout
	var off = await measure("Master","Foundry muted")
	check(off.length()<.0001 and quiet() and clear_deck(),"Silence on master mute")
	mode.leave()
	check(not layer.is_processing() and layer.get_children().all(func(p):return not p.playing),"No sound leaks")
