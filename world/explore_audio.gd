extends Node

# Environmental sounds share Combat's warning ducking. Only the rhythm
# layer belongs to Music. It follows the current built-in score's beat.
const Region = preload("res://world/rogue_map.gd")
const ROOMS = ["breakwater","drift","cinder","mercy","reach","court"]
const TEMPO = 144.0
const FADE = .72
const DIRECTORY = "res://assets/effects/explore/"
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
	suspended = -1
	last_panel = ""
	if events.has("detail"):
		events.detail.stop()
	stop_rhythm()
	set_process(true)

func stop_rhythm():
	if pulse and pulse.playing:
		pulse.stop()
	tension = 0.0
	rhythm_track = -1

func silence():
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
	var spatial = slot=="detail"
	if not events.has(slot):
		events[slot] = voice(spatial)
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
		cue("level","level",.31,.46)
	elif key=="loot":
		cue("pickup","pickup",.12 if cooldown.get("level",0)>0 else .27,.19)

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

func rhythm(goal,dt):
	var music = scene.g.music
	var id = music.current
	var level = scene.g.options.values.music_level*.1
	# A local song has its own meter, phase and arrangement.
	if level<=0 or not scene.g.music_on or id<0 or music.players[id].stream!=music.TRACKS[id]:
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
	pulse.volume_linear = level*tension*.21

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
	if scene.g.muted:
		silence()
		return
	var panel = scene.hud.panel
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
