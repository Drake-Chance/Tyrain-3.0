extends Node

const TRACKS = [
	preload("res://assets/score/daybreak.ogg"),
	preload("res://assets/score/updraft.ogg"),
	preload("res://assets/score/crucible.ogg"),
	preload("res://assets/score/nightfall.ogg"),
	preload("res://assets/score/siege.ogg")
]
const GAINS = [1.0,1.0,1.0,1.0,1.0]
var players = []
var current = -1
var gain = 0.0

func _ready():
	for track in TRACKS:
		var player = AudioStreamPlayer.new()
		player.stream = track
		player.volume_linear = 0
		add_child(player)
		players.append(player)

func cue(track,level):
	gain = level
	if track!=current:
		current = track
		if DisplayServer.get_name()!="headless" and not players[track].playing:
			players[track].play()
	if level<=0:
		for player in players:
			player.volume_linear = 0

func _process(dt):
	for i in players.size():
		var p = players[i]
		if not p.playing:
			continue
		var volume = gain*GAINS[i] if i==current else 0.0
		p.volume_linear = move_toward(p.volume_linear,volume,dt*.40)
		if i!=current and p.volume_linear<.0002:
			p.stop()

func stop():
	for player in players:
		player.stop()
