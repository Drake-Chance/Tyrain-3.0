extends Node

# Environmental sounds share Combat's warning ducking. Percussion and
# horn phrases follow the beat and volume of the current built-in score.
const Region = preload("res://world/rogue_map.gd")
const ROOMS = ["breakwater","drift","cinder","mercy","reach","court"]
const TEMPO = 144.0
const FADE = .72
const DIRECTORY = "res://assets/effects/explore/"
# MIDI roots for each eight-bar progression in tools/score.py,
# frontier.py, raids.py and flight_band.py. Keep the brass below the lead.
const ROOTS = {
	4:[50,50,51,50,46,48,43,45],
	6:[52,48,53,47,52,43,50,47],
	10:[53,53,49,51,46,44,49,48],
	11:[50,53,48,43,46,48,45,45],
	12:[45,45,46,43,45,48,50,52],
	13:[54,50,45,52,47,50,54,49]
}
# Sixteenth-note offset, interval above the current chord's root, gain.
const CALL = [[0,0,.21],[2,7,.15],[3,7,.14],[6,0,.18]]
const ANSWER = [[0,7,.15],[2,0,.14],[3,7,.14],[6,12,.18]]
const TELLS = {"Rush":"rush","Mines":"mines","Crosshairs":"sights",
	"Wave":"shockwave","Flak ring":"shockwave","Guard fan":"volley",
	"Broadside":"volley","Barrage":"volley"}
const PRIZES = ["epic","legendary","living","bounty"]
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
	suspended = -1
	last_panel = ""
	if events.has("detail"):
		events.detail.stop()
	stop_squad()
	stop_rhythm()
	set_process(true)

func stop_rhythm():
	if pulse and pulse.playing:
		pulse.stop()
	tension = 0.0
	rhythm_track = -1

func stop_phrase():
	if phrase_track<0:
		return
	for horn in horns:
		horn.stop()
	phrase_track = -1
	phrase = []

func stop_squad():
	stop_phrase()
	if events.has("tell") and events.tell.playing:
		events.tell.stop()

func silence():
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
func cue(slot,id,trim,interval=0.0,pitch=1.0,pan=0.0):
	if not ready_to_play or effects()<=0 or cooldown.get(slot,0.0)>0:
		return
	var spatial = slot in ["detail","tell"]
	if not events.has(slot):
		events[slot] = voice(spatial)
		if slot=="tell":
			events[slot].bus = &"Alerts"
			events[slot].panning_strength = 1.04
	var player = events[slot]
	if spatial:
		player.position = Vector2(720+clampf(pan,-1,1)*540,450)
		# Centered 2D sources contribute half amplitude per channel.
		trim *= 2
	player.stream = clip(id)
	player.pitch_scale = pitch
	trims[slot] = trim
	player.volume_linear = trim*effects()
	player.play()
	cooldown[slot] = interval

func radio(crew=false,lost=false):
	if area<0:
		return
	if lost:
		cooldown.radio = 0
		cue("radio","lost",.26,1.45)
	else:
		if crew and events.has("radio") and events.radio.stream==library.get("radio"):
			cooldown.radio = 0
		cue("radio","crew" if crew else "radio",.25,.45)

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
			cue("bridge","bridge",.20)
		strength = maxf(strength,.8*approach)
	return strength

func music_level(music,id):
	# A local song has its own meter, phase and arrangement.
	if not scene.g.music_on or id<0 or music.players[id].stream!=music.TRACKS[id]:
		return 0.0
	return scene.g.options.values.music_level*.1

func fanfare(begin,victory):
	if not begin and phrase_track<0:
		return
	var music = scene.g.music
	var id = music.current
	var level = music_level(music,id)
	if level<=0 or not ROOTS.has(id) or not music.players[id].playing:
		stop_phrase()
		return
	if phrase_track!=id or begin:
		stop_phrase()
		if not begin:
			return
	var source = music.players[id]
	var rows = music.BPM[id]/15.0
	var head = (source.get_playback_position()+AudioServer.get_time_since_last_mix())*rows
	var span = roundi(source.stream.get_length()*rows)
	if begin:
		if not horns:
			for i in 3:
				var player = voice()
				player.bus = &"Music"
				horns.append(player)
		phrase_track = id
		phrase = ANSWER if victory else CALL
		start_row = ceili(head)
		next_note = 0
	# The score can loop during a phrase. A note that was completely
	# missed during a stall is dropped, never fired as a cluster.
	var elapsed = wrapi(floori(head)-start_row,-2,span-2)
	while next_note<phrase.size() and elapsed>=phrase[next_note][0]:
		var i = next_note%horns.size()
		var note = phrase[next_note]
		next_note += 1
		if elapsed!=note[0]:
			continue
		var held = next_note==phrase.size()
		var bar = (start_row+note[0])%span/16
		var key = ROOTS[id][bar%8]+note[1]
		horns[i].stream = clip("horn_hold" if held else "horn_hit")
		horns[i].pitch_scale = pow(2.0,(key-(55 if held else 50))/12.0)
		trims[i] = note[2]
		horns[i].volume_linear = level*trims[i]
		horns[i].play()
	var sounding = false
	for i in horns.size():
		if horns[i].playing:
			sounding = true
			horns[i].volume_linear = level*trims[i]
	if next_note==phrase.size() and not sounding:
		stop_phrase()

func warn(leader,listener):
	var id = TELLS.get(leader.hint,"")
	if id=="" or effects()<=0 or leader.windup<.22:
		return
	# Leave a short gap before the muzzle flash even on the second dash.
	var rate = clip(id).get_length()/(leader.windup-.075)
	if rate<=1.7:
		cue("tell",id,.245,0,maxf(rate,.78),(leader.pos.x-listener.x)/850.0)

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
		warn(fight.leader,run.pos)
	elif active and fight.leader.windup<=0 and events.has("tell") and events.tell.playing:
		events.tell.stop()
	fanfare(entry or ending,ending)

func rhythm(goal,dt):
	var music = scene.g.music
	var id = music.current
	var level = music_level(music,id)
	if level<=0:
		stop_rhythm()
		return
	if rhythm_track>=0 and rhythm_track!=id:
		stop_rhythm()
	tension = move_toward(tension,goal,dt*(1.55 if goal>tension else .52))
	if tension<=0:
		if pulse.playing:
			stop_rhythm()
		return
	if not pulse.playing:
		rhythm_track = id
		var ratio = music.BPM[id]/TEMPO
		var head = music.players[id].get_playback_position()+AudioServer.get_time_since_last_mix()
		pulse.pitch_scale = ratio
		pulse.volume_linear = 0
		pulse.play(fposmod(head*ratio,pulse.stream.get_length()))
	pulse.volume_linear = level*tension*(.14 if phrase_track>=0 else .21)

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
		if not events.has("gate") or not events.gate.playing:
			stop()
		return
	var panel = scene.hud.panel
	squad(scene.run,panel!="" or scene.g.muted)
	if scene.g.muted:
		silence()
		return
	if panel!=last_panel:
		last_panel = panel
		if panel in ["intro","witness","evidence"]:
			radio()
	var goal = pressure(scene.run) if panel=="" else 0.0
	rhythm(goal,dt)
	if level<=0:
		for player in rooms:
			if player.playing:
				player.stop()
		return
	if panel=="" and goal<.28:
		detail(scene.run,dt)
	# Panels leave a little environmental sound in the room.
	var target = .34 if panel!="" else lerpf(1.0,.43,goal)
	bed_level = lerpf(bed_level,target,1-exp(-dt*4))
	blend = minf(1.0,blend+dt/FADE)
	var angle = smoothstep(0,1,blend)*PI*.5
	var gain = level*bed_level*.16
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
