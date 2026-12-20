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
	preload("res://assets/score/redshift.ogg")
]
const FRONTIER = 7
const SHELTER = 5
const PURSUIT = 6
var resume_at = {}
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
		# Resume the sector phrase after an operation. A new sortie starts
		# from the beginning, and an interlude always starts on its downbeat.
		if track in [SHELTER,PURSUIT] and current in [1,2,3]:
			resume_at[current] = players[current].get_playback_position()
		elif track==0:
			resume_at.clear()
		current = track
		if DisplayServer.get_name()!="headless" and not players[track].playing:
			players[track].play(resume_at.get(track,0.0))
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
			p.stop()

func stop():
	for player in players:
		player.stop()
