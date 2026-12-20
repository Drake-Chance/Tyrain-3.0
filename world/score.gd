extends Node

const TRACKS = [
	preload("res://assets/score/daybreak.ogg"),
	preload("res://assets/score/updraft.ogg"),
	preload("res://assets/score/crucible.ogg"),
	preload("res://assets/score/nightfall.ogg"),
	preload("res://assets/score/siege.ogg"),
	preload("res://assets/score/shelter.ogg"),
	preload("res://assets/score/pursuit.ogg"),
	preload("res://assets/score/whitewater.ogg"),
	preload("res://assets/score/switchyard.ogg"),
	preload("res://assets/score/pollination.ogg"),
	preload("res://assets/score/redshift.ogg"),
	preload("res://assets/score/undertow.ogg"),
	preload("res://assets/score/magnetite.ogg"),
	preload("res://assets/score/lightsout.ogg"),
	preload("res://assets/score/chitin.ogg"),
	preload("res://assets/score/coronation.ogg")
]
const EFFECTS = {
	"fire":"Pulse cannon", "twin":"Twin lance", "scatter":"Scattergun", "drone":"Drone wing", "arc":"Arc discharge",
	"rail":"Railgun", "rocket":"Rocket motor", "laser":"Flagship beam", "wing":"Wing gun", "aft":"Rear gun",
	"turret":"Heavy turret", "lock":"Beam lock", "impact":"Armor impact", "ping":"Critical hit", "shield":"Shield hit",
	"fracture":"Shield depleted", "hit":"Hull impact", "reform":"Shield reforming", "blast":"Fighter explosion",
	"detonate":"Fuel tank", "aftershock":"Secondary blast", "rupture":"Core rupture", "dash":"Thrusters", "nova":"Pulse",
	"charge":"Wing command", "firestorm":"Firestorm", "mirror":"Mirror", "thunder":"Thunderhead", "recover":"Recovery",
	"loot":"Pickup", "up":"Level up", "alarm":"Incoming", "secret":"Discovery", "tick":"Selection", "equip":"Confirm",
	"primed":"Charge full", "plasma":"Plasma lance", "hail":"Flechette fan", "fork":"Arc cascade", "swarm":"Drone swarm",
	"arrival":"Flagship horn", "sunder":"Hull breakup",
	"falls":"River spray", "furnace":"Molten iron", "crossing":"Night train",
	"critical":"Critical hull", "weld":"Plate repaired", "install":"Coupling lock", "graft":"Living graft",
	"clamp":"Cutter motors", "ignition":"Cutter countdown", "cutter":"Cutter beam",
	"tide":"Solar tide", "curtain":"Closing walls", "rudder":"Turn signal",
	"flyby":"Close pass", "symbiote":"Living weapon", "centered":"Perfect turn"
}
const NAMES = ["Daybreak","Updraft","Crucible","Nightfall","Siege","Shelter","Pursuit",
	"Whitewater","Switchyard","Pollination","Redshift","Undertow","Magnetite","Lights Out","Chitin","Coronation"]
const BPM = [102,138,118,146,162,128,144,128,152,116,156,132,150,140,136,162]
const PLACES = ["Hangar","The Rift","Ember Fault","Neon Reach","Flagships","First operation",
	"Second operation","Iona","Red Mesa","Nacre","The Boneyard","Ghost Current","Magma Siphon","Blackout","The Hive","The Empress"]
const HIVE = 14
const RAIDS = 11
const FRONTIER = 7
const SHELTER = 5
const PURSUIT = 6
var preview = -1
var resume_at = {}
var players = []
var current = -1
var gain = 0.0
var local = preload("res://world/local_music.gd").new()
const FADE = .48
const ENTRY_ANGLE = PI/5
var outgoing = {}
var transition = 1.0
var opening = PI/2

func _ready():
	local.setup(NAMES)
	for track in TRACKS:
		var player = AudioStreamPlayer.new()
		player.bus = &"Music"
		player.stream = track
		player.volume_linear = 0
		add_child(player)
		players.append(player)

func duration(id):
	if local.enabled(id):
		return local.durations.get(id,0.0)
	return TRACKS[id].get_length()

func release(id):
	var player = players[id]
	player.stop()
	player.stream_paused = false
	player.volume_linear = 0
	if player.stream!=TRACKS[id]:
		player.stream = TRACKS[id]

func reload_track(id,stream=null):
	stop()
	if stream:
		players[id].stream = stream
	preview = id

func song_level(track):
	if players[track].stream==TRACKS[track]:
		return gain
	return gain*db_to_linear(local.mix.trim(local,track))

func crossfade(track):
	# Preserve the first transient. A solo start is immediately audible.
	# When another cue is playing, divide the energy between the two.
	outgoing.clear()
	for i in players.size():
		if i!=track and players[i].playing and players[i].volume_linear>.0001:
			outgoing[i] = players[i].volume_linear
	opening = PI/2 if outgoing.is_empty() else ENTRY_ANGLE
	transition = 1.0 if outgoing.is_empty() else 0.0
	players[track].volume_linear = song_level(track)*sin(opening)
	for i in outgoing:
		players[i].volume_linear = outgoing[i]*cos(opening)

func cue(track,level):
	gain = level
	if preview==-2:
		return
	if preview>=0:
		track = preview
	if track!=current:
		# Resume the sector phrase after an operation. A new sortie starts
		# from the beginning, and an interlude always starts on its downbeat.
		if preview>=0:
			resume_at.clear()
		elif track in [SHELTER,PURSUIT] and current in [1,2,3]:
			resume_at[current] = players[current].get_playback_position()
		elif track==0:
			resume_at.clear()
		current = track
		if players[track].playing and preview>=0:
			players[track].stop()
		if not players[track].playing and players[track].stream==TRACKS[track]:
			var replacement = local.resolve(track)
			if replacement:
				players[track].stream = replacement
		crossfade(track)
		if DisplayServer.get_name()!="headless" and not players[track].playing:
			players[track].play(fposmod(resume_at.get(track,0.0),players[track].stream.get_length()))
	if level<=0:
		outgoing.clear()
		transition = 1.0
		for player in players:
			player.volume_linear = 0

func _process(dt):
	transition = minf(1,transition+dt/(.21 if preview>=0 else FADE))
	var angle = lerpf(opening,PI/2,smoothstep(0,1,transition))
	for i in players.size():
		var p = players[i]
		if not p.playing:
			continue
		if i==current:
			var level = song_level(i)*sin(angle)
			p.volume_linear = lerpf(p.volume_linear,level,1-exp(-dt*36)) if transition>=1 else level
		elif transition<1 and outgoing.has(i):
			p.volume_linear = outgoing[i]*cos(angle)
		else:
			release(i)
			outgoing.erase(i)

func stop():
	current = -1
	outgoing.clear()
	transition = 1.0
	resume_at.clear()
	for i in players.size():
		release(i)
