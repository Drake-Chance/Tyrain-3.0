extends "res://tests/explore_audio.gd"

# Use the real stereo buses on a display with --audio-driver Dummy.
# Physics is stepped manually so each pilot's signal can be isolated.
var run
var state
var score
var track

func aligned(id):
	var part = layer.port_parts[id]
	var span = part.stream.get_length()
	var head = part.get_playback_position()-track.get_playback_position()
	check(part.playing and part.bus==&"Music" and part.stream.loop,"Port voice "+id)
	check(absf(span*3-track.stream.get_length())<.01,"Three phrases in Shelter for "+id)
	check(absf(wrapf(head,-span*.5,span*.5))<.13,"Locked to Shelter "+id)

func port_quiet():
	return layer.port_parts.values().all(func(p):return not p.playing)

func carrier():
	game.clock = 4.19
	await create_timer(.27).timeout
	var left = await measure("Combat","Inbound ferry",.42)
	var pitch = layer.ferry.pitch_scale
	check(layer.ferry.playing and left.x>left.y*1.08 and pitch>1,"Carrier approaches from the left")
	game.clock = 7.1
	await create_timer(.17).timeout
	var right = await measure("Combat","Outbound ferry",.42)
	check(right.y>right.x*1.08 and layer.ferry.pitch_scale<1,"Passing the listener reverses the bearing and drops the note")
	game.options.values.reduced_motion = true
	await create_timer(.13).timeout
	check(not layer.ferry.playing,"No moving carrier under reduced motion")
	game.options.values.reduced_motion = false

func contract(i):
	if run.map.area!=0:
		mode.arrive(0)
	layer.next_detail = 120
	game.gear.scrap += state.ROSTER[i][2]
	mode.hud.open("crew")
	mode.hud.selected = i
	# Hear the selected instrument in isolation, then the entire band.
	score.gain = 0
	track.seek(.51)
	await create_timer(.23).timeout
	var key = layer.PILOTS[i]
	aligned(key+"_port")
	var solo = await measure("Music",key+" in Shelter",.97)
	check(solo.length()>.005 and solo.length()<.07,"Pilot part is distinct and quiet")
	mode.score(score.SHELTER)
	mode.hud.hire()
	check(state.escort==i and layer.events.radio.stream==layer.library.crew,"Existing contract signal")
	check(layer.events.pilot.stream==layer.library[key],"Recognizable hire signal for "+key)
	var hired = await measure("Combat","Contract "+key,.82)
	check(hired.length()>.018 and hired.length()<.1,"Comfortable hire and radio level")
	mode.hud.open("")
	mode.arrive(1)
	layer.next_detail = 120
	check(port_quiet() and not layer.ferry.playing,"Leaving port silences traffic and the pilot's part")
	await create_timer(.91).timeout

func action(i,advanced=false):
	var f = run.formation
	run.wing = run.pos+Vector2(-250,36)
	run.safe_entry = false
	run.enemies.clear()
	run.dash = 0
	f.cooldown = 0
	run.boost(game,Vector2.UP)
	run.slip(game)
	var id = "strafe" if i==0 and advanced else layer.SKILLS[i]
	var mix = await measure("Master",id+" with dash",.28)
	check(f.clock>0 and layer.actions==f.count and f.pilot==i,"One formation action for "+id)
	var player = layer.events.assist
	check(player.playing and player.stream==layer.library[id] and player.bus==&"Combat","Matching ability for "+id)
	check(mix.length()>.022 and mix.length()<.25,"Headroom for "+id+" and the perfect dodge")
	var level = player.volume_linear
	if i==0:
		check(player.position.x<720 and is_equal_approx(player.pitch_scale,1.0),"Crossfire starts on Rook")
		f.tick(run,f.CROSS_TIME)
		run.wing = f.station(run,f.origin)
	elif i==1:
		check(is_equal_approx(player.position.x,720),"Kit patches the listener")
	else:
		check(player.position.x<720,"Nox's beam starts at the muzzle")
		f.goal.x = run.pos.x+420
		f.tick(run,.32)
	game.options.values.effects_level = 4
	await create_timer(.12).timeout
	check(is_equal_approx(player.volume_linear,.5*level),"Effects slider scales a running ability")
	if i!=1:
		check(player.position.x>720,"Crossing the bow carries the signal with it")
	game.options.values.effects_level = 8
	if advanced:
		run.toggle_guard(game)
		await create_timer(.13).timeout
		check(not player.playing,"Ordering cover cancels an active salvo")
		run.toggle_guard(game)
	f.tick(run,1)
	await create_timer(.79).timeout
	check(not player.playing and player.get_playback_position()<=0,"No repeating salvo")

func promotion(i,rank):
	# CrewLink only salutes a change in service grade. Use the service
	# ledger to reach the actual next threshold, including Veteran.
	for n in state.service.NEED[rank]-state.service.xp[i]:
		state.service.kill(i,1)
	mode.crew.advance(mode,.017)
	check(layer.promotion==i and layer.promoted_grade==rank,"Promotion queued for the right pilot")
	var mix = await measure("Combat","Service grade "+str(rank),.96)
	var call = layer.events.pilot
	check(call.stream==layer.library[layer.PILOTS[i]+"_rank"] and call.playing,"Answer to the recruit phrase")
	check(mix.length()>.012 and mix.length()<.085,"Rank salute leaves space for other cues")
	check((call.pitch_scale>1.3)==(rank==2),"Veteran's salute is a fourth higher")
	mode.crew.advance(mode,.017)
	check(layer.promotion==-1,"A second tick cannot replay the same promotion")

func relay():
	# The Medic can answer a real gate call as soon as a pilot needs
	# repairs. Keep the remote support audible with Explore suspended.
	var gate = run.map.sites.filter(func(s):return s.kind=="stargate").front()
	run.pos = gate.pos
	game.trip.inspect(gate)
	game.trip.launch()
	await create_timer(1.47).timeout
	check(game.relay.attack and not layer.is_processing(),"Quiet behind the gate")
	game.immune = 0
	game.shield = 0
	game.relay.moving = true
	game.relay.evade()
	game.relay.tick(game,.017)
	var reply = await measure("Combat","Remote patch",.39)
	var signal_voice = layer.events.assist
	check(game.relay.calls==1 and layer.is_processing() and signal_voice.stream==layer.library.patch,"Gate call reaches the same mixer")
	check(signal_voice.playing and reply.length()>.013 and reply.length()<.12,"Remote support audible")
	await create_timer(.73).timeout
	check(not layer.is_processing(),"No continued processing in the sortie")
	layer.wing_action(0,1,380,true)
	var left = await measure("Combat","Remote Crossfire",.35)
	check(signal_voice.stream==layer.library.crossfire and left.x>left.y*1.16,"Three remote salvos on the left")
	check(is_equal_approx(.15/signal_voice.pitch_scale,game.relay.VOLLEY_INTERVAL),"Sound lines up with faster relay volleys")
	await create_timer(.52).timeout
	layer.wing_action(2,2,1060,true)
	var right = await measure("Combat","Remote rail",.36)
	check(signal_voice.stream==layer.library.railburst and right.y>right.x*1.16,"Remote beam on the right")
	game.dock = true
	await create_timer(.15).timeout
	check(not layer.is_processing() and not signal_voice.playing,"A paused flight silences the relay")
	game.dock = false
	game.finish(true)
	game.trip.resume()
	check(layer.promotion==1 and state.service.rank(1)==1,"Gate victory queued Kit's salute")
	await create_timer(.28).timeout
	check(layer.events.gate.playing and layer.promotion==1,"Gate return gets the first beat")
	var mix = await measure("Master","Gate reward and promotion",1.24)
	check(mix.length()>.027 and mix.length()<.18,"Victory, pilot and return cue coexist")
	check(layer.events.pilot.stream==layer.library.kit_rank,"Promotion arrives in Explore")

func loss(i):
	var key = layer.PILOTS[i]
	run.wing_guard = 0
	run.hurt_escort(game,run.wing_hp*.69)
	mode.radio.advance(mode,.016,i)
	var warning = await measure("Alerts",key+" requests cover",.62)
	check(layer.events.pilot.stream==layer.library[key+"_cover"] and layer.events.pilot.bus==&"Alerts","The pilot's warning gets priority")
	check(warning.length()>.017 and warning.length()<.17,"Request for cover and critical alarm")
	mode.radio.advance(mode,.016,i)
	check(layer.events.pilot.get_playback_position()>.43,"A single warning under sustained damage")
	layer.promoted(i,1)
	run.wing_guard = 0
	run.hurt_escort(game,run.wing_hp+10)
	mode.radio.advance(mode,.016,i)
	var mix = await measure("Master",key+" carrier lost",1.06)
	check(layer.events.radio.stream==layer.library.lost and layer.events.pilot.stream==layer.library[key+"_last"],"Last call closes with the pilot's signature")
	check(mix.length()>.03 and mix.length()<.25 and layer.promotion==-1,"Death cancels pending celebrations")
	check(state.lost(i) and state.service.loss[i]==1,"Permanent loss in Picket Drift")
	await create_timer(.56).timeout

func home():
	mode.arrive(0)
	layer.next_detail = 90
	state.lantern.open(1)
	for i in 3:
		state.lantern.mark(1,i)
	await create_timer(.72).timeout
	aligned("haven")
	aligned("memorial")
	var haven = layer.port_parts.haven
	var volume = haven.volume_linear
	state.visited |= 1<<layer.Region.SALT
	await create_timer(.73).timeout
	check(haven.volume_linear>volume*1.7,"Coastal discovery grows the civilian part")
	game.options.values.music_level = 0
	await create_timer(.15).timeout
	check(port_quiet(),"Music at zero clears the additional parts")
	game.options.values.music_level = 7
	track.stream = score.TRACKS[0]
	track.play()
	await create_timer(.24).timeout
	check(track.playing and port_quiet(),"No additional parts under local music")
	game.set_option("sound",false)
	await create_timer(.32).timeout
	var off = await measure("Master","Quiet harbor")
	check(off.length()<.0001 and layer.get_children().all(func(p):return not p.playing),"Master mute clears every active voice")

func audition():
	mode.hud.confirm()
	run = mode.run
	state = run.record
	score = game.music
	track = score.players[score.SHELTER]
	game.options.values.music = true
	mode.score(score.SHELTER)
	layer.next_detail = 120
	await create_timer(.87).timeout
	check(port_quiet(),"No extra music on a first visit")
	await carrier()
	for i in [1,0,2]:
		await contract(i)
		await action(i)
		if i==1:
			await relay()
		else:
			await promotion(i,1)
			if i==0:
				await action(i,true)
			else:
				await promotion(i,2)
		await loss(i)
	await home()
	mode.leave()
	check(not layer.is_processing(),"No remaining port processing")
