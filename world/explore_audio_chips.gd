extends RefCounted

# One voice for the mounted power, one for reflected rounds and one
# for the distant link. All three sit under the Alerts sidechain.
const Rules = preload("res://world/reactions.gd")
const LINKS = ["link_breach","link_arc","link_flare","link_induction","link_stasis","link_surge"]
const POWERS = ["power_firestorm","power_mirror","power_thunder","power_recovery"]
const TRIM = [.234,.174,.189,.181,.22,.202]
const OPEN = [.271,.232,.278,.248]
const VARIATION = [1.0,1.036,.97,1.014]
const ROCKETS = [1.0,1.04,1.07,1.13,.913]
const STORM = [1.0,1.09,.963]
var layer
var triggered = 0
var volley = 0
var returned = 0
var linked = 0
var previous = -1
var charging = false

func _init(audio):
	layer = audio

func sync(run):
	var power = run.special
	triggered = power.trigger
	volley = power.volley
	returned = power.rebounds
	linked = run.links.cue
	previous = power.active
	charging = power.kind>=0 and power.cooldown>0

func cut(slot):
	var player = layer.events.get(slot)
	if player and player.playing:
		player.stop()

func stop():
	cut("power")
	cut("deflect")
	cut("link")

func arrive(run):
	stop()
	sync(run)

# Resonant parts and the ready chime land on the closest D-relative
# root or fifth of this bar. Unpitched weapons keep their own timing.
func tune():
	var music = layer.scene.g.music
	var id = music.current
	if not layer.ROOTS.has(id) or layer.music_level(music,id)<=0 or not music.players[id].playing:
		return 1.0
	var head = music.players[id].get_playback_position()+AudioServer.get_time_since_last_mix()
	var bar = floori(head*music.BPM[id]/240.0)%8
	var root = wrapi(layer.ROOTS[id][bar]-50,-6,6)
	var fifth = wrapi(root+7,-6,6)
	return pow(2.0,(root if absi(root)<=absi(fifth) else fifth)/12.0)

func bearing(dx,reach):
	if layer.scene.g.options.values.reduced_motion:
		return 0.0
	return clampf(dx/reach,-.68,.68)

func link(run,quiet):
	var pair = run.links.last_kind
	if pair<0:
		return
	var offset = run.links.last_pos.x-run.pos.x
	var pitch = VARIATION[(linked-1)%4]
	var level = TRIM[pair]
	if pair==Rules.TRANSFER or pair==Rules.SURGE:
		pitch = tune()
		# Still acknowledge a contact at capacity, without playing a
		# full-strength charge sound when the resource didn't move.
		if run.links.bursts and run.links.bursts.back().amount<=0:
			pitch *= .75
			level *= .57
	layer.cue("link",LINKS[pair],level*(.66 if quiet else 1.0),0,pitch,bearing(offset,612))

func release(power,launch):
	var kind = power.active
	var pitch = 1.0
	if kind==0:
		pitch = ROCKETS[power.volley-1]
	elif kind==2:
		pitch = STORM[power.volley-1]
	else:
		pitch = tune()
	layer.cue("power",POWERS[kind],OPEN[kind]*(1.0 if launch else .77),0,pitch)

func advance(run,blocked):
	var power = run.special
	var launch = triggered!=power.trigger
	var wave = volley!=power.volley
	var bounce = returned!=power.rebounds
	var contact = linked!=run.links.cue
	var ending = previous>=0 and power.active<0
	var ready = charging and power.cooldown<=0
	# Observe edges while silent. Closing Ship or restoring volume must
	# not replay the opening or bunch missed volleys into one instant.
	sync(run)
	if blocked or not power.flying(run):
		stop()
		return
	if ending:
		cut("power")
		cut("deflect")
	if power.active>=0 and (launch or wave):
		release(power,launch)
	elif ready and not contact and power.ready(run):
		var tell = layer.events.get("tell")
		if not tell or not tell.playing:
			layer.cue("power","power_ready",.143,0,tune())
	if bounce and power.active==1:
		# Dozens of shots may rebound at once. The newest bearing wins
		# and a short gap keeps a sustained barrage from turning tonal.
		var pan = bearing(power.last_reflect.x-run.pos.x,244)
		layer.cue("deflect","power_rebound",.159,.193,VARIATION[returned%4],pan)
	if contact:
		link(run,launch or wave or bounce)
