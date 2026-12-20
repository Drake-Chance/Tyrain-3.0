extends RefCounted

# A fixed pool lets simultaneous voices ring out at the point that emitted
# them. Keep the mix near the middle for listeners using a single speaker.
const VOICES = 18
const STRENGTH = 1.28
const LIMIT = 548
const GROUPS = {"blast":3,"aftershock":3,"impact":3,"rocket":4}
const SIGNALS = ["alarm","critical","lock","arrival","clamp","ignition","cutter","tide","curtain","rudder","fracture"]
const BACKGROUND = ["falls","furnace","crossing","impact","aftershock","ping","wing","aft","flyby"]
var pool = []
var names = []
var cursor = 0

func channel(key):
	if key in SIGNALS:
		return &"Alerts"
	if key in ["tick","equip","install","graft","up","secret","loot"]:
		return &"Master"
	return &"Combat"

func priority(key):
	return 2 if key in SIGNALS else 0 if key in BACKGROUND else 1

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
	var lowest = priority(key)+1
	var replace = -1
	for n in pool.size():
		var i = (cursor+n)%pool.size()
		if not pool[i].playing:
			if first<0:
				first = i
		elif names[i]==key:
			live += 1
			if oldest<0:
				oldest = i
		elif priority(names[i])<lowest:
			lowest = priority(names[i])
			replace = i
	if live>=GROUPS.get(key,2):
		return oldest
	return first if first>=0 else replace

func emit(game,key,x,ratio):
	var i = pick(key)
	if i<0:
		return
	var speaker = pool[i]
	if speaker.playing:
		speaker.stop()
	speaker.bus = channel(key)
	speaker.volume_db = gain(game,key)
	speaker.position = Vector2(720+clampf(x-720,-LIMIT,LIMIT),450)
	speaker.pitch_scale = clampf(ratio,.76,1.25)
	speaker.stream = game.sounds[key].stream
	speaker.play()
	names[i] = key
	cursor = (i+1)%pool.size()
