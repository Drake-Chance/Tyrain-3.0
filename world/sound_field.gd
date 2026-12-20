extends RefCounted

# A fixed pool lets simultaneous voices ring out at the point that emitted
# them. Keep the mix near the middle for listeners using a single speaker.
const VOICES = 18
const STRENGTH = 1.28
const LIMIT = 548
const GROUPS = {"blast":3,"aftershock":3,"impact":3,"rocket":4}
var pool = []
var names = []
var cursor = 0

func setup(game):
	for i in VOICES:
		var speaker = AudioStreamPlayer2D.new()
		speaker.max_distance = 100000.0
		speaker.attenuation = 1.0
		speaker.panning_strength = STRENGTH
		game.add_child(speaker)
		pool.append(speaker)
		names.append("")

func stop():
	for speaker in pool:
		speaker.stop()
	names.fill("")

func mix(game):
	for i in pool.size():
		if names[i]!="":
			pool[i].volume_db = gain(game,names[i])

func gain(game,key):
	# 2D panning sends half the amplitude per side at the center.
	return game.volume(key)+linear_to_db(2.0)

func pick(key):
	var first = -1
	var oldest = -1
	var live = 0
	for n in pool.size():
		var i = (cursor+n)%pool.size()
		if not pool[i].playing:
			if first<0:
				first = i
		elif names[i]==key:
			live += 1
			if oldest<0:
				oldest = i
	if live>=GROUPS.get(key,2):
		return oldest
	return first if first>=0 else cursor

func emit(game,key,x,ratio):
	var i = pick(key)
	var speaker = pool[i]
	if speaker.playing:
		speaker.stop()
	speaker.volume_db = gain(game,key)
	speaker.position = Vector2(720+clampf(x-720,-LIMIT,LIMIT),450)
	speaker.pitch_scale = clampf(ratio,.76,1.25)
	speaker.stream = game.sounds[key].stream
	speaker.play()
	names[i] = key
	cursor = (i+1)%pool.size()
