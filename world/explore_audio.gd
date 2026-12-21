extends Node

# Environmental sounds share Combat's warning ducking. Instruments and
# percussion follow the beat and volume of the current built-in score.
const Region = preload("res://world/rogue_map.gd")
const Tide = preload("res://world/tide.gd")
const Coast = preload("res://ui/salt_coast.gd")
const Traffic = preload("res://ui/port_traffic.gd")
const ROOMS = ["breakwater","drift","cinder","mercy","reach","court","saltglass","foundry"]
const PILOTS = ["rook","kit","nox"]
const SKILLS = ["crossfire","patch","railburst"]
const WHITEWATER = 7
const TEMPO = 144.0
const FADE = .72
const DIRECTORY = "res://assets/effects/explore/"
# MIDI roots for each eight-bar progression in tools/score.py,
# frontier.py, raids.py and flight_band.py. Keep the brass below the lead.
const ROOTS = {
	4:[50,50,51,50,46,48,43,45],
	6:[52,48,53,47,52,43,50,47],
	7:[43,50,52,48,45,47,48,50],
	10:[53,53,49,51,46,44,49,48],
	11:[50,53,48,43,46,48,45,45],
	12:[45,45,46,43,45,48,50,52],
	13:[54,50,45,52,47,50,54,49]
}
# Sixteenth-note offset, interval above the current chord's root, gain.
const CALL = [[0,0,.21],[2,7,.15],[3,7,.14],[6,0,.18]]
const ANSWER = [[0,7,.15],[2,0,.14],[3,7,.14],[6,12,.18]]
# The lost tape answers Bellwire's descending fifth after two beats.
# Voss hears it in another key on the High Court transmission.
const TAPE = [[8,19,.148],[10,12,.143],[13,7,.118],[16,12,.131],[18,19,.136],[22,24,.141]]
const TELLS = {"Rush":"rush","Mines":"mines","Crosshairs":"sights",
	"Wave":"shockwave","Flak ring":"shockwave","Guard fan":"volley",
	"Broadside":"volley","Barrage":"volley"}
const PRIZES = ["epic","legendary","living","bounty"]
const ORDERS = {"Press":"press","Serum":"serum","Scalpel":"scalpel",
	"Quarantine":"quarantine","Echo":"decree","Sweep":"sweep"}
const SURFACE_ORDERS = {"Geyser":"geyser","Shear":"shear","Bloom":"bloom",
	"Breaker":"breaker","Backwash":"breaker","Rush":"rush"}
# A two-bar answer to Siege's alternating 7/8 and 9/8. Each entry
# maps a sixteenth-note position to an interval over that bar's root.
# Stage two develops the same figure by shifting its accents.
const SIEGE = 4
const BRIDGE_PARTS = {
	Region.CINDER:{"sound":"anvil","key":50,"lines":[
		{0:0,6:0,11:7,14:0,24:7,29:0},
		{0:0,3:0,6:7,10:7,14:12,17:7,20:0,24:0,29:7}]},
	Region.MERCY:{"sound":"glass","key":62,"lines":[
		{1:19,3:12,14:19,16:12,25:7},
		{1:19,3:12,9:19,11:12,15:24,17:19,25:19,27:12}]},
	Region.COURT:{"sound":"edict","key":55,"lines":[
		{0:0,5:7,10:12,16:7,21:0},
		{0:0,4:7,8:12,12:7,16:12,20:7,24:0,28:7}]}
}
var scene
var area = -1
var suspended = -1
var resume_at = 0.0
var ready_to_play = false
var rooms = []
var current = 0
var blend = 1.0
var bed_level = 1.0
var next_detail = 0.0
var beacon_origin = Vector2.ZERO
var detail_index = 0
var pulse
var tension = 0.0
var rhythm_track = -1
var bridge = false
var library = {}
var events = {}
var trims = {}
var cooldown = {}
var last_panel = ""
var grade = 0
var engaged = false
var last_tell = 0
var horns = []
var phrase = []
var phrase_track = -1
var start_row = 0
var next_note = 0
var bridge_phase = 0
var bridge_row = -1
var bridge_rest = 0.0
var bridge_cue = 0
var counters = 0
var impacts = 0
var engine
var engine_gain = 0.0
var freight_cue = 0
var stalled = false
var contact = 0
var tide_parts = {}
var spray
var installation = -1
var dredge_stage = 0
var tide_rest = 0.0
var actions = 0
var warnings = 0
var promotion = -1
var promoted_grade = 0
var salute_in = 0.0
var port_parts = {}
var ferry
var foundry
var chips

func _ready():
	set_process(false)
	scene = get_parent()
	ready_to_play = DisplayServer.get_name()!="headless"

func voice(spatial=false):
	var player
	if spatial:
		player = AudioStreamPlayer2D.new()
		player.max_distance = 100000.0
		player.panning_strength = 1.36
	else:
		player = AudioStreamPlayer.new()
	player.bus = &"Combat"
	player.volume_linear = 0.0
	add_child(player)
	return player

func clip(id,repeat=false):
	if not library.has(id):
		var sample = load(DIRECTORY+id+".ogg")
		sample.loop = repeat
		library[id] = sample
	return library[id]

func enter(zone):
	if not ready_to_play:
		return
	var lift = suspended!=zone and area!=zone and (zone==Region.ASH or (zone==Region.CINDER and area==Region.ASH))
	if not rooms:
		rooms = [voice(),voice()]
		pulse = voice()
		pulse.stream = clip("pursuit",true)
		pulse.bus = &"Music"
	current = 1-current
	rooms[current].stop()
	rooms[current].stream = clip(ROOMS[zone],true)
	rooms[current].volume_linear = 0
	blend = 0
	area = zone
	var descent = zone==Region.SALT and suspended!=zone
	# A quick refit should not restart the distress call or bridge reveal.
	if suspended==zone:
		next_detail = maxf(3.0,next_detail)
	else:
		resume_at = 0.0
		bridge = false
		next_detail = 2.85 if zone==Region.PORT else 1.8
		detail_index = 0
		engaged = false
		last_tell = 0
		bridge_phase = 0
		bridge_rest = 0
		bridge_cue = 0
		counters = 0
		impacts = 0
		freight_cue = 0
		stalled = false
		contact = 0
		warnings = 0
		installation = -1
		dredge_stage = 0
	suspended = -1
	last_panel = ""
	if events.has("detail"):
		events.detail.stop()
	actions = scene.run.formation.count
	stop_escort()
	stop_weapon()
	if zone!=Region.PORT and not chips:
		chips = preload("res://world/explore_audio_chips.gd").new(self)
	if chips:
		chips.arrive(scene.run)
	if foundry:
		foundry.stop()
	if zone==Region.ASH:
		if not foundry:
			foundry = preload("res://world/explore_audio_forge.gd").new(self)
		foundry.sync(scene.run.forge)
	stop_port()
	stop_freight()
	stop_coast()
	stop_squad()
	stop_rhythm()
	if descent:
		next_detail = 3.9
		cue("detail","descent",.156)
	elif lift:
		next_detail = 4.7
		cue("detail","lower" if zone==Region.ASH else "hoist",.185)
	set_process(true)

func stop_rhythm():
	if pulse and pulse.playing:
		pulse.stop()
	tension = 0.0
	rhythm_track = -1

func stop_phrase():
	if phrase_track<0 and bridge_row<0:
		return
	for horn in horns:
		horn.stop()
	bridge_row = -1
	phrase_track = -1
	phrase = []

func stop_squad():
	stop_phrase()
	stop_strikes()

func stop_strikes():
	for slot in ["tell","reaction","crest"]:
		if events.has(slot) and events[slot].playing:
			events[slot].stop()

func stop_freight():
	engine_gain = 0.0
	if engine and engine.playing:
		engine.stop()
	if events.has("freight") and events.freight.playing:
		events.freight.stop()

func silence():
	promotion = -1
	if foundry:
		foundry.stop()
	stop_port()
	stop_coast()
	stop_freight()
	stop_squad()
	stop_rhythm()
	for player in rooms:
		if player.playing:
			player.stop()
	for player in events.values():
		if player.playing:
			player.stop()

func stop():
	set_process(false)
	if not ready_to_play:
		return
	if area>=0:
		suspended = area
		var player = rooms[current]
		resume_at = player.get_playback_position() if player.playing else 0.0
	silence()
	cooldown.clear()
	area = -1

func effects():
	return 0.0 if scene.g.muted else scene.g.options.values.effects_level*.1

# Bound simultaneous pickups and radio messages, including on paused panels.
func cue(slot,id,trim,interval=0.0,pitch=1.0,pan=0.0,start=0.0):
	if not ready_to_play or effects()<=0 or cooldown.get(slot,0.0)>0:
		return
	var spatial = slot in ["detail","tell","discovery","freight","crest","assist","bellwire","link","deflect"]
	if not events.has(slot):
		events[slot] = voice(spatial)
		if slot=="tell":
			events[slot].bus = &"Alerts"
			events[slot].panning_strength = 1.04
	var player = events[slot]
	if slot=="freight":
		player.bus = &"Alerts" if id=="wake" else &"Combat"
	elif slot=="pilot":
		player.bus = &"Alerts" if id.ends_with("_cover") else &"Combat"
	if spatial:
		player.position = Vector2(720+clampf(pan,-1,1)*540,450)
		# Centered 2D sources contribute half amplitude per channel.
		trim *= 2
	player.stream = clip(id)
	player.pitch_scale = pitch
	trims[slot] = trim
	player.volume_linear = trim*effects()
	player.play(start)
	cooldown[slot] = interval

func discovery(x):
	cue("discovery","discovery",.19,.83,1.0,(x-720.0)/540.0)

func stop_weapon():
	if events.has("bellwire") and events.bellwire.playing:
		events.bellwire.stop()

func bellwire(x,remote=false):
	if not ready_to_play or effects()<=0 or (area<0 and not remote):
		return
	cue("bellwire","bellwire",.232,0,1,(x-720.0)/675)
	if remote:
		set_process(true)

# Remote support is the same call pitched up through the gate.
# Explore itself is suspended during a sortie, so wake just this voice.
func wing_action(pilot,rank,x,remote=false):
	if not ready_to_play or effects()<=0 or pilot not in [0,1,2]:
		return
	var id = "strafe" if pilot==0 and rank>0 and not remote else SKILLS[pilot]
	var pitch = 1.08 if remote else 1.0
	if pilot==0:
		# The remote fighters fire three faster salvos at all grades.
		pitch = .15/(scene.g.relay.VOLLEY_INTERVAL if remote else scene.run.formation.INTERVAL)
	var pan = 0.0 if scene.g.options.values.reduced_motion else (x-720.0)/590
	# Up close the call must cut through both thrusters and the perfect
	# dodge. A distant relay can also answer a quiet near miss.
	var trim = .184 if remote else .354 if pilot==0 else .308
	cue("assist",id,trim,0,pitch,pan)
	if remote:
		set_process(true)

# A promotion can arrive with a level, a gate, and a part. Give those
# transients room before the answer. CrewLink owns rank detection.
func promoted(pilot,rank):
	if area<0 or effects()<=0 or pilot not in [0,1,2]:
		return
	promotion = pilot
	promoted_grade = rank
	salute_in = .91 if events.has("gate") and events.gate.playing else .37

func stop_escort():
	if events.has("assist") and events.assist.playing:
		events.assist.stop()

func wing(run,blocked,dt):
	var f = run.formation
	var launch = f.count!=actions
	actions = f.count
	var pilot = run.record.escort if run.record.enlisted() else -1
	if promotion!=pilot or effects()<=0:
		promotion = -1
	if promotion>=0 and not blocked:
		salute_in -= dt
		if salute_in<=0 and cooldown.get("pilot",0)<=0:
			var level = .14 if cooldown.get("pickup",0)>0 else .185
			cue("pilot",PILOTS[promotion]+"_rank",level,0,1.0 if promoted_grade==1 else 1.335)
			promotion = -1
	if blocked or run.guard or pilot<0 or f.pilot!=pilot:
		stop_escort()
		return
	if launch and f.clock>0:
		wing_action(pilot,f.grade,720+f.origin.x-run.pos.x)
	if not events.has("assist") or not events.assist.playing:
		return
	# Rook physically crosses the bow. Kit patches the pilot, while
	# Nox's arc moves from the muzzle to the far end of the shot.
	var x = run.wing.x if pilot==0 else run.pos.x
	if pilot==2:
		x = lerpf(f.origin.x,f.goal.x,smoothstep(0,.29,f.duration-f.clock))
	var offset = 0.0 if scene.g.options.values.reduced_motion else (x-run.pos.x)*1.54
	events.assist.position.x = 720+clampf(offset,-430,430)

func bloom(index):
	if area==Region.SALT and index in [0,1,2]:
		cue("light","biolight",.19,0,pow(2.0,[0,4,7][index]/12.0))

func radio(crew=false,lost=false):
	if area<0:
		return
	var run = scene.run
	var pilot = scene.radio.who-scene.radio.ROOK
	if not scene.g.muted and not scene.radio.keyed and run.record.taken.has(Region.Ash.RECORDING):
		if (area==Region.ASH and scene.radio.who==scene.radio.JADE) or (area==Region.COURT and scene.radio.who==scene.radio.VOSS):
			fanfare(TAPE)
	if lost:
		stop_escort()
		promotion = -1
		cooldown.radio = 0
		cooldown.pilot = 0
		cue("radio","lost",.23,1.45)
		if pilot in [0,1,2]:
			cue("pilot",PILOTS[pilot]+"_last",.156,1.45)
	else:
		if crew and events.has("radio") and events.radio.stream==library.get("radio"):
			cooldown.radio = 0
		var contract = crew and area==Region.PORT and run.record.escort>=0
		if contract:
			pilot = run.record.escort
			cue("pilot",PILOTS[pilot],.19,.56,.75 if run.record.berthed else 1.0)
		elif crew and pilot>=0 and run.record.escort==pilot and (scene.radio.warnings & (1<<pilot)) and not (warnings & (1<<pilot)):
			# The normal hull alarm and the pilot's short request for
			# cover take precedence over a rank or routine message.
			warnings |= 1<<pilot
			cooldown.pilot = 0
			cue("pilot",PILOTS[pilot]+"_cover",.218,1.05)
			return
		cue("radio","crew" if crew else "radio",.14 if contract else .25,.45)

func ping(key):
	if area<0:
		return
	if key=="up":
		cue("level","level",.19 if grade>=2 and cooldown.get("pickup",0)>0 else .31,.46)
	elif key=="loot" and cooldown.get("pickup",0)<=0:
		grade = 0
		cue("pickup","pickup",.12 if cooldown.get("level",0)>0 else .27,.19)

# Several ships can drop gear in a single blast. Upgrade the existing
# pickup voice once for the best part, including a generic ping on this frame.
func reward(item):
	if area<0 or not item or effects()<=0:
		return
	var rank = 5 if item.has("bounty") else 4 if item.get("living",false) else item.tier
	if rank<2:
		ping("loot")
		return
	if cooldown.get("pickup",0)>0 and rank<=grade:
		return
	grade = rank
	cooldown.pickup = 0
	cue("pickup",PRIZES[rank-2],.18 if cooldown.get("level",0)>0 else .25,.72)

func transit(back):
	if not ready_to_play or effects()<=0:
		return
	cue("gate","return" if back else "cross",.33)
	set_process(true)

# The call comes from the nearest freighter still carrying evidence.
# Once both logs are safe, the channel falls silent.
func distress(run):
	var nearest = INF
	for site in run.map.sites:
		if site.kind!="wreck" or run.record.evidence(site.to-Region.CINDER):
			continue
		var distance = site.pos.distance_to(run.pos)
		if distance<nearest:
			nearest = distance
			beacon_origin = site.pos
	if nearest<INF:
		cue("detail","beacon",beacon_trim(nearest),0,1.0,(beacon_origin.x-run.pos.x)/1050.0)

func beacon_trim(distance):
	return lerpf(.18,.106,smoothstep(120,2200,distance))

func detail(run,dt):
	next_detail -= dt
	if next_detail>0:
		return
	var pan = [.82,-.6,.33,-.76][detail_index%4]
	# Uneven intervals keep machinery independent of the musical loop.
	# No consumption of the combat and loot random number generator.
	next_detail = [12.3,18.7,15.6,21.4,14.8][detail_index%5]
	detail_index += 1
	match area:
		Region.PORT: cue("detail","gantry",.145,0,1+pan*.11,pan)
		Region.DRIFT: distress(run)
		Region.CINDER: cue("detail","gantry",.135,0,.69+pan*.06,pan)
		Region.MERCY: cue("detail","monitor",.10,0,1.0,pan)
		Region.REACH: cue("detail","radar",.12,0,1.0,pan)
		Region.COURT: cue("detail","radio",.09,0,.71,pan)
		Region.ASH:
			if run.forge.won:
				cue("detail","mooring",.093,0,.64,pan)
			else:
				var twin = run.forge.twins[run.forge.solo if run.forge.solo>=0 else detail_index%2]
				cue("detail","dropforge",.13,0,1.19 if twin.press else .84,(twin.pos.x-run.pos.x)/1430)
		Region.SALT:
			var target = -1
			var nearest = INF
			for i in 4:
				if run.record.taken.has(Tide.id(i)) or (i==3 and not Tide.open(run.record)):
					continue
				var distance = Tide.position(i).distance_squared_to(run.pos)
				if distance<nearest:
					target = i
					nearest = distance
			if target<0:
				cue("detail","biolight",.085,0,.68,pan)
			else:
				var direction = (Tide.position(target).x-run.pos.x)/1700
				cue("detail","buoy",.127,0,[1.0,1.19,1.5,.749][target],direction)

# Drive health and speed set the engine note. Shift that note by
# relative radial velocity even when only the listener is moving.
func flyby(run,ship,delta,dt):
	var proximity = 1.0-smoothstep(110,730,delta.length())
	if proximity<=0 and engine_gain==0:
		return
	var power = .5*(ship.drives[0]+ship.drives[1])
	var closing = (run.speed-ship.motion).dot(delta.normalized())
	var rate = .74+.18*power+.00076*ship.motion.length()+.10*clampf(closing/350,-1,1)
	if not engine:
		engine = voice(true)
		engine.stream = clip("hauler",true)
	if not engine.playing:
		engine.volume_linear = 0
		engine.pitch_scale = rate
		engine.play()
	var target = (.046+.147*power)*proximity
	for slot in ["freight","radio","tell","pickup"]:
		if events.has(slot) and events[slot].playing:
			target *= .45
			break
	var blend_rate = 1.0-exp(-dt*9)
	engine_gain = lerpf(engine_gain,target,blend_rate)
	if proximity<=0 and engine_gain<.0005:
		engine_gain = 0.0
		engine.stop()
		return
	engine.pitch_scale = lerpf(engine.pitch_scale,rate,blend_rate)
	engine.position = Vector2(720+clampf(delta.x*1.38,-510,510),450)
	engine.volume_linear = 2*engine_gain*effects()

# Keep the engine and a single foreground voice independent of the score.
# Mark new steps even while muted. A failed pass cannot replay contacts
# by hovering on the edge of the tractor radius.
func freight(run,blocked,dt):
	var convoy = run.convoy
	if not convoy.hauler:
		return
	var signal_changed = freight_cue!=convoy.cue
	freight_cue = convoy.cue
	# Reacquiring an already disabled ship also issues a Board order.
	var final_brake = not stalled and convoy.stage==convoy.BOARD
	stalled = stalled or final_brake
	var progress = convoy.progress
	var step = int(progress>=.21)+int(progress>=.48)+int(progress>=.77)
	var latch = step>contact and convoy.stage==convoy.BOARD
	contact = maxi(step,contact) if convoy.stage==convoy.BOARD else 0
	if blocked:
		stop_freight()
		return
	if convoy.claimed:
		if signal_changed:
			stop_freight()
			cue("freight","secured",.17 if cooldown.get("pickup",0)>0 else .21)
		return
	var delta = convoy.hauler.pos-run.pos
	var pan = delta.x/460.0
	if signal_changed:
		match convoy.order:
			"Drive":
				cue("freight","brake",.19,0,1.13,pan)
			"Board":
				if final_brake:
					cue("freight","brake",.19,0,.91,pan)
			"Wake":
				# On slow frames still finish before the pulse. Drop a
				# missed warning rather than playing it over the impact.
				var wake = convoy.wake
				if wake and not wake.live and wake.timer>.55:
					var pitch = maxf(1,clip("wake").get_length()/(wake.timer-.08))
					cue("freight","wake",.23,0,pitch,pan)
			"Break":
				if events.has("freight"):
					events.freight.stop()
	elif latch and delta.length()<=convoy.tether:
		cue("freight","contact",.195,0,[.89,1.06,1.33][step-1],pan)
	flyby(run,convoy.hauler,delta,dt)

func pressure(run):
	if area<=0:
		return 0.0
	var strength = 0.0
	for e in run.enemies:
		if not e.engaged:
			continue
		if e.boss:
			strength = 1.0
			break
		strength = maxf(strength,.74 if e.elite else minf(.66,strength+.35))
	if run.map.inside() and not run.map.seal and not run.record.taken.has(run.map.boss()):
		var approach = 1.0-smoothstep(80,420,run.pos.distance_to(Region.DOOR.get_center()))
		if not bridge and (approach>.68 or strength>=1.0):
			bridge = true
			if not bridge_phase:
				cue("bridge","bridge",.20)
		strength = maxf(strength,.8*approach)
	return strength

func music_level(music,id):
	# A local song has its own meter, phase and arrangement.
	if not scene.g.music_on or id<0 or music.players[id].stream!=music.TRACKS[id]:
		return 0.0
	return scene.g.options.values.music_level*.1

# Three voices shared by all five ace encounters and all three bridges.
func instrument(i,sound,offset,trim,level):
	if not horns:
		for slot in 3:
			var player = voice()
			player.bus = &"Music"
			horns.append(player)
	var player = horns[i]
	player.stream = clip(sound)
	player.pitch_scale = pow(2.0,offset/12.0)
	trims[i] = trim
	player.volume_linear = level*trim
	player.play()

func mix_instruments(level):
	var sounding = false
	for i in horns.size():
		if horns[i].playing:
			sounding = true
			horns[i].volume_linear = level*trims[i]
	return sounding

func fanfare(motif=null):
	if not motif and phrase_track<0:
		return
	var music = scene.g.music
	var id = music.current
	var level = music_level(music,id)
	if level<=0 or not ROOTS.has(id) or not music.players[id].playing:
		stop_phrase()
		return
	if phrase_track!=id or motif:
		stop_phrase()
		if not motif:
			return
	var source = music.players[id]
	var rows = music.BPM[id]/15.0
	var head = (source.get_playback_position()+AudioServer.get_time_since_last_mix())*rows
	var span = roundi(source.stream.get_length()*rows)
	if motif:
		phrase_track = id
		phrase = motif
		start_row = ceili(head)
		next_note = 0
	# The score can loop during a phrase. A note that was completely
	# missed during a stall is dropped, never fired as a cluster.
	var elapsed = wrapi(floori(head)-start_row,-2,span-2)
	while next_note<phrase.size() and elapsed>=phrase[next_note][0]:
		var i = next_note%3
		var note = phrase[next_note]
		next_note += 1
		if elapsed!=note[0]:
			continue
		var held = next_note==phrase.size()
		var bar = (start_row+note[0])%span/16
		var key = ROOTS[id][bar%8]+note[1]
		if phrase==TAPE:
			instrument(i,"recorder",key-64,note[2],level)
		else:
			instrument(i,"horn_hold" if held else "horn_hit",key-(55 if held else 50),note[2],level)
	if not mix_instruments(level) and next_note==phrase.size():
		stop_phrase()

func warn(leader,listener,id,elapsed=0.0):
	if id=="" or effects()<=0 or leader.windup<.22:
		return
	# Leave a short gap before the muzzle flash even on the second dash.
	var rate = maxf(.78,clip(id).get_length()/(leader.windup+elapsed-.075))
	if rate<=1.7:
		cue("tell",id,.245,0,rate,(leader.pos.x-listener.x)/850.0,elapsed*rate)

func squad(run,blocked):
	var fight = run.pursuit
	var active = fight.active and fight.leader!=null
	var entry = active and not engaged
	var ending = not active and engaged
	var warning = active and fight.cue!=last_tell
	engaged = active
	last_tell = fight.cue
	if blocked or ending:
		stop_squad()
		if blocked or not fight.defeated:
			return
	if warning:
		warn(fight.leader,run.pos,TELLS.get(fight.leader.hint,""))
	elif active and fight.leader.windup<=0 and events.has("tell") and events.tell.playing:
		events.tell.stop()
	fanfare(ANSWER if ending else CALL if entry else null)

func bridge_music():
	var music = scene.g.music
	var level = music_level(music,music.current)
	if bridge_rest>0 or level<=0 or music.current!=SIEGE or not music.players[SIEGE].playing:
		stop_phrase()
		return
	mix_instruments(level)
	# Read the current row directly. Polling from the score also handles
	# a paused map, a long render frame and the loop back to bar one.
	var head = music.players[SIEGE].get_playback_position()+AudioServer.get_time_since_last_mix()
	var row = floori(head*music.BPM[SIEGE]/15.0)
	if row==bridge_row:
		return
	bridge_row = row
	var part = BRIDGE_PARTS[area]
	var line = part.lines[bridge_phase-1]
	var step = row%32
	if line.has(step):
		var key = ROOTS[SIEGE][row/16%8]+line[step]
		var trim = .17 if step%2==0 else .136
		instrument(next_note%3,part.sound,key-part.key,trim,level)
		next_note += 1

func bridge_fight(run,blocked,dt):
	var fight = run.bridge
	var phase = fight.stage if fight.active and fight.boss else 0
	var change = phase!=bridge_phase
	var alarm = fight.cue!=bridge_cue
	var opened = fight.counters!=counters
	var impact = fight.impacts!=impacts
	bridge_phase = phase
	bridge_cue = fight.cue
	counters = fight.counters
	impacts = fight.impacts
	if change or blocked or opened:
		stop_squad()
	if not phase or blocked:
		bridge_rest = 0
		return
	if change:
		# Leave the first beat to the arrival horn or half-hull alarm.
		bridge_rest = 60.0/scene.g.music.BPM[SIEGE]
		next_note = 0
	if fight.exposed>0:
		# Make the counter audible by removing layers. No drum or melody
		# under the player's opening to fire, only a short latch sound.
		bridge_rest = .08
		if opened:
			cue("reaction","breach",.18)
		stop_phrase()
		return
	bridge_rest = maxf(0,bridge_rest-dt)
	if alarm:
		warn(fight.boss,run.pos,ORDERS.get(fight.order,""))
	if impact:
		match fight.last_impact:
			"press": cue("reaction","slam",.21)
			"echo": cue("reaction","slam",.104,0,1.41)
	if events.has("tell") and events.tell.playing:
		if fight.boss.windup<=0:
			events.tell.stop()
		elif fight.order=="Serum":
			# The courier moves. Follow it without depending on pointer
			# position, controller input or the current zoom.
			for field in fight.fields:
				if field.kind=="serum":
					events.tell.position.x = 720+clampf((field.pos.x-run.pos.x)*1.82,-510,510)
					break
	bridge_music()

func stop_parts(parts):
	for stem in parts.values():
		if stem.playing:
			stem.stop()

func stop_port():
	stop_parts(port_parts)
	if ferry and ferry.playing:
		ferry.stop()
	if events.has("moor"):
		events.moor.stop()

# Pan the actual carrier, including the Doppler shift at its closest
# point. No moving sound if the reduced motion setting parks the ship.
func traffic(level,dt):
	var offset = Traffic.pass_at(scene.clock).x-720
	if level<=0 or absf(offset)>=816 or scene.g.options.values.reduced_motion:
		if ferry and ferry.playing:
			ferry.stop()
		return
	if not ferry:
		ferry = voice(true)
		ferry.panning_strength = 1.68
		ferry.stream = clip("ferry",true)
	if not ferry.playing:
		ferry.volume_linear = 0
		ferry.play()
	var amount = .32*level*bed_level*(1-smoothstep(60,813,absf(offset)))
	ferry.volume_linear = lerpf(ferry.volume_linear,amount,1-exp(-dt*8))
	ferry.position = Vector2(720+clampf(offset,-481,481),450)
	ferry.pitch_scale = 1-.137*tanh(offset/246)

func harbor(state,panel,dt):
	var music = scene.g.music
	var id = music.SHELTER
	var level = music_level(music,music.current)
	if level<=0 or music.current!=id or not music.players[id].playing:
		stop_parts(port_parts)
		return
	var head = music.players[id].get_playback_position()+AudioServer.get_time_since_last_mix()
	var selected = scene.hud.selected if panel=="crew" else state.escort
	# Hear a candidate's instrument in the crew lounge. The signed
	# pilot's part follows the player around the rest of Breakwater.
	var focus = 1.0 if panel in ["","crew"] else .42
	for i in PILOTS.size():
		var gain = 0.0
		if i==selected and not state.lost(i):
			gain = .166 if panel=="crew" else .095+.017*state.service.rank(i)
			if state.berthed and panel!="crew":
				gain *= .56
		play_part(port_parts,PILOTS[i]+"_port",head,level*focus*gain,dt)
	# The civilian line grows with the population. A quiet bell marks
	# the missing, even with nobody left to hire.
	var people = state.lantern.count()+state.witnesses()+int(state.seen(Region.SALT))
	var chorus = .026*mini(people,3)+.03*int(state.evidence(2) or state.wins>0)
	var bell = 0.0
	if state.fallen:
		bell = .13 if panel=="crew" and selected>=0 and state.lost(selected) else .078
	play_part(port_parts,"haven",head,level*focus*chorus,dt)
	play_part(port_parts,"memorial",head,level*focus*bell,dt)

func stop_coast():
	stop_parts(tide_parts)
	tide_rest = 0.0
	if spray and spray.playing:
		spray.stop()
	if events.has("light") and events.light.playing:
		events.light.stop()

# The same shoreline drives the picture and the passing water. Smooth
# short crossings of a peninsula instead of chopping the sound on/off.
func skim(run,level,dt):
	var speed = minf(1.38,run.speed.length()/340.0)
	var wet = level>0 and speed>.02 and not Coast.land(run.pos)
	if not wet and (not spray or not spray.playing):
		return
	if not spray:
		spray = voice(true)
		spray.stream = clip("spray",true)
	var rate = .71+.32*speed
	var volume = .30*level*speed*bed_level if wet else 0.0
	if not spray.playing:
		spray.volume_linear = 0
		spray.pitch_scale = rate
		spray.play()
	var amount = 1-exp(-dt*11)
	spray.position = Vector2(720-clampf(run.speed.x*.76,-315,315),450)
	spray.pitch_scale = lerpf(spray.pitch_scale,rate,amount)
	spray.volume_linear = lerpf(spray.volume_linear,volume,amount)
	if level<=0 or (not wet and spray.volume_linear<.001):
		spray.stop()

# Enter a part at the current song position, including after a refit,
# a visit to the map, or Magnetite's four-bar turnaround.
func play_part(parts,id,head,volume,dt):
	var stem = parts.get(id)
	if volume<=0 and (not stem or not stem.playing):
		return
	if not stem:
		stem = voice()
		stem.stream = clip(id,true)
		stem.bus = &"Music"
		parts[id] = stem
	var span = stem.stream.get_length()
	var at = fposmod(head,span)
	if not stem.playing:
		stem.volume_linear = 0
		stem.play(at)
	elif absf(wrapf(stem.get_playback_position()-at,-span*.5,span*.5))>.12:
		stem.seek(at)
	stem.volume_linear = lerpf(stem.volume_linear,volume,1-exp(-dt*4.5))
	if volume<=0 and stem.volume_linear<.001:
		stem.stop()

func tide_music(run,pressure,dt):
	var music = scene.g.music
	var level = music_level(music,music.current)
	if tide_rest>0 or level<=0 or music.current!=WHITEWATER or not music.players[WHITEWATER].playing:
		stop_parts(tide_parts)
		return
	var head = music.players[WHITEWATER].get_playback_position()+AudioServer.get_time_since_last_mix()
	var cleared = Tide.count(run.record)
	# As pumps go silent the low machinery gives way to the sea's
	# three-note answer. The last surviving pump also powers the boss.
	var iron = (3-cleared)*(.029+.047*pressure)
	var sea = (.048*cleared+.045*int(run.tide.won))*(1-.51*pressure)
	var brass = 0.0
	if dredge_stage:
		brass = .137 if dredge_stage==1 else .201
		iron += .056 if run.tide.power>=0 else 0.0
	play_part(tide_parts,"sluice",head,level*iron,dt)
	play_part(tide_parts,"shoal",head,level*sea,dt)
	play_part(tide_parts,"dredge",head,level*brass,dt)

func breaker(run,impact):
	var fight = run.tide
	if fight.fields.is_empty() or fight.fields[0].kind!="wave":
		if events.has("crest") and events.crest.playing:
			events.crest.stop()
		return
	var wave = fight.fields[0]
	# Project the opening onto the line through the pilot. Following
	# the center of the emitter here would point at the dangerous water.
	var side = wave.axis.orthogonal()
	var offset = run.pos-wave.pos
	var gap = side*(wave.slot-offset.dot(side))
	var bearing = clampf(gap.x*2.55,-461,461)
	if not wave.live:
		if events.has("tell") and events.tell.playing:
			events.tell.position.x = 720+bearing
		return
	if impact:
		cue("crest","crest",.144,0,1.0,bearing/540)
	if events.has("crest") and events.crest.playing:
		var distance = absf(offset.dot(wave.axis))
		events.crest.position.x = 720+bearing
		events.crest.volume_linear = effects()*trims.crest*lerpf(1,.27,smoothstep(46,380,distance))

func tide_fight(run,blocked,dt):
	var fight = run.tide
	var site = fight.index if fight.active else -1
	var phase = fight.stage if site==3 else 0
	var change = site!=installation or phase!=dredge_stage
	var warning = fight.cue!=last_tell
	var opening = fight.counters!=counters
	var impact = fight.impacts!=impacts
	installation = site
	dredge_stage = phase
	last_tell = fight.cue
	counters = fight.counters
	impacts = fight.impacts
	if change or opening or blocked:
		stop_squad()
		cooldown.reaction = 0
	if blocked:
		stop_coast()
		return
	tide_rest = maxf(0,tide_rest-dt)
	if site<0:
		return
	if change and phase:
		tide_rest = .36
		cue("reaction","foghorn" if phase==1 else "overdrive",.204)
	if fight.exposed>0:
		tide_rest = .08
		if opening:
			cue("reaction","breach",.18)
		return
	if warning:
		warn(fight.target,run.pos,SURFACE_ORDERS.get(fight.order,""))
	if fight.target.windup<=0 and events.has("tell") and events.tell.playing:
		events.tell.stop()
	if impact:
		# A single recording contains all delayed strikes of the salvo.
		match fight.last_impact:
			"geyser": cue("reaction","spout",.152,.67)
			"cut": cue("reaction","cut",.151,.67)
			"fan": cue("reaction","spout",.142,0,.69)
	breaker(run,impact)

func rhythm(goal,dt):
	var music = scene.g.music
	var id = music.current
	var level = music_level(music,id)
	if level<=0 or bridge_rest>0:
		stop_rhythm()
		return
	if rhythm_track>=0 and rhythm_track!=id:
		stop_rhythm()
	tension = move_toward(tension,goal,dt*(1.55 if goal>tension else .52))
	if tension<=0:
		if pulse.playing:
			stop_rhythm()
		return
	# The audio clock can jump after a long frame. Cap the prediction
	# to roughly one mix block and correct a missed sixteenth instead of
	# carrying that offset into the next room.
	var ratio = music.BPM[id]/TEMPO
	var head = music.players[id].get_playback_position()*ratio
	var span = pulse.stream.get_length()
	if not pulse.playing:
		rhythm_track = id
		pulse.pitch_scale = ratio
		pulse.volume_linear = 0
		pulse.play(fposmod(head+minf(.025,AudioServer.get_time_since_last_mix())*ratio,span))
	elif absf(wrapf(pulse.get_playback_position()-head,-span*.5,span*.5))>.072:
		pulse.seek(fposmod(head,span))
	var trim = .14 if phrase_track>=0 else .21
	if bridge_phase:
		trim = .083 if bridge_phase==1 else .144
	pulse.volume_linear = level*tension*trim

func _process(dt):
	if scene.g.closing or (area>=0 and not scene.visible):
		stop()
		return
	for key in cooldown:
		cooldown[key] = maxf(0,cooldown[key]-dt)
	var level = effects()
	for key in events:
		var player = events[key]
		if player.playing:
			if level<=0:
				player.stop()
			elif key=="detail" and area==Region.DRIFT:
				var offset = beacon_origin-scene.run.pos
				player.position.x = 720+clampf(offset.x/1050.0,-1,1)*540
				player.volume_linear = level*2*beacon_trim(offset.length())*bed_level
			else:
				player.volume_linear = level*trims[key]*(bed_level if key=="detail" else 1.0)
	if area<0:
		if (events.has("assist") and events.assist.playing) or (events.has("bellwire") and events.bellwire.playing):
			if scene.g.flying and not scene.g.dock:
				return
			stop_escort()
			stop_weapon()
		if not events.has("gate") or not events.gate.playing:
			stop()
		return
	var panel = scene.hud.panel
	var blocked = panel!="" or scene.g.muted
	wing(scene.run,blocked,dt)
	if area==Region.SALT:
		tide_fight(scene.run,blocked,dt)
	elif area==Region.ASH:
		foundry.combat(scene.run,blocked)
		if not blocked:
			fanfare()
	elif bridge_phase or scene.run.bridge.active:
		bridge_fight(scene.run,blocked,dt)
	else:
		squad(scene.run,blocked)
	if area in [Region.DRIFT,Region.REACH]:
		freight(scene.run,blocked or level<=0,dt)
	if chips and area!=Region.PORT:
		chips.advance(scene.run,blocked or level<=0)
	if scene.g.muted:
		silence()
		return
	if panel!=last_panel:
		if area==Region.PORT and last_panel=="" and panel in scene.SERVICES:
			var service = scene.SERVICES.find(panel)
			cue("moor","mooring",.106,2.8,[.84,1.0,1.33,.75,1.12,.94][service])
		last_panel = panel
		if panel in ["intro","witness","evidence"]:
			radio()
	var goal = pressure(scene.run) if panel=="" else 0.0
	if area==Region.PORT:
		traffic(level,dt)
		harbor(scene.run.record,panel,dt)
	elif area==Region.SALT:
		if panel=="":
			skim(scene.run,level,dt)
			tide_music(scene.run,goal,dt)
	elif area==Region.ASH:
		if panel=="":
			foundry.score(scene.run,goal,dt)
	else:
		rhythm(goal,dt)
	if level<=0:
		for player in rooms:
			if player.playing:
				player.stop()
		return
	if panel=="" and goal<.28 and engine_gain<.04 and not scene.run.convoy.active:
		detail(scene.run,dt)
	# Panels leave a little environmental sound in the room.
	var target = .34 if panel!="" else lerpf(1.0,.43,goal)
	# Yield some of the room's low register to a passing hauler.
	if engine_gain>0:
		target *= lerpf(1,.65,smoothstep(.04,.13,engine_gain))
	if area==Region.ASH:
		target *= 1-.47*foundry.vent_level
	bed_level = lerpf(bed_level,target,1-exp(-dt*4))
	blend = minf(1.0,blend+dt/FADE)
	var angle = smoothstep(0,1,blend)*PI*.5
	var gain = level*bed_level*.16
	if area==Region.PORT and ferry and ferry.playing:
		gain *= lerpf(1,.73,smoothstep(.06,.25,ferry.volume_linear))
	var incoming = rooms[current]
	var outgoing = rooms[1-current]
	incoming.volume_linear = gain*sin(angle)
	if not incoming.playing:
		incoming.play(resume_at)
		resume_at = 0.0
	if outgoing.playing:
		if blend<1:
			outgoing.volume_linear = gain*cos(angle)
		else:
			outgoing.stop()
