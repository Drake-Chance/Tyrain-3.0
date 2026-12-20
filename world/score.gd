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
	"tide":"Solar tide", "curtain":"Closing walls", "rudder":"Turn signal"
}
const NAMES = ["Daybreak","Updraft","Crucible","Nightfall","Siege","Shelter","Pursuit",
	"Whitewater","Switchyard","Pollination","Redshift","Undertow","Magnetite","Lights Out","Chitin","Coronation"]
const BPM = [84,126,116,134,152,128,144,127,148,111,158,132,150,140,136,162]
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

func _ready():
	local.setup(NAMES)
	for track in TRACKS:
		var player = AudioStreamPlayer.new()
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
		if not players[track].playing:
			if players[track].stream==TRACKS[track]:
				var replacement = local.resolve(track)
				if replacement:
					players[track].stream = replacement
			if DisplayServer.get_name()!="headless":
				players[track].play(fposmod(resume_at.get(track,0.0),players[track].stream.get_length()))
	if level<=0:
		for player in players:
			player.volume_linear = 0

func _process(dt):
	for i in players.size():
		var p = players[i]
		if not p.playing:
			continue
		var volume = gain if i==current else 0.0
		p.volume_linear = move_toward(p.volume_linear,volume,dt*.40)
		if i!=current and p.volume_linear<.0002:
			release(i)

func stop():
	current = -1
	resume_at.clear()
	for i in players.size():
		release(i)
