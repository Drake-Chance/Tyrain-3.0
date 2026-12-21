extends RefCounted

# A moving listener hears the working jets in the middle crossing and
# the live conductor between the two hulls. Weapons use the same tell
# and impact voices as other commanders, independent of the music.
const MAGNETITE = 12
const WIRE = -1
const ORDERS = {"Stamp":"stamp","Volley":"locking","Crosscut":"crosscut","Shatter":"shatter","Reel":"reel"}
var layer
var parts = {}
var emitters = {}
var attacks = 0
var contacts = 0
var landings = 0
var active = false
var solo = -1
var shielded = false
var vent_level = 0.0

func _init(audio):
	layer = audio

func sync(f):
	contacts = f.shorts
	landings = f.impact
	active = f.active
	solo = f.solo
	shielded = f.coil>0

func cut(i):
	var p = emitters.get(i)
	if p and p.stream:
		p.stop()
		p.stream = null

func stop():
	vent_level = 0.0
	attacks = 0
	layer.stop_parts(parts)
	for i in emitters:
		cut(i)

# Enter a warning mid-call if the pilot flies into range or closes the
# map. Match the remaining simulation time. A late attack must never
# retrigger just because an earlier sample ran out.
func emit(i,name,dx,gain,span=0.0,remaining=0.0,alert=false):
	var p = emitters.get(i)
	if not p:
		p = layer.voice(true)
		p.panning_strength = 1.48
		emitters[i] = p
	var sample = layer.clip(name,span<=0)
	p.position = Vector2(720+clampf(dx*1.7,-500,500),450)
	p.volume_linear = 2*gain
	if p.stream==sample:
		return
	p.stop()
	p.bus = &"Alerts" if alert else &"Combat"
	p.stream = sample
	if span<=0:
		p.pitch_scale = 1
		p.play()
	elif remaining>.058:
		p.pitch_scale = sample.get_length()/span
		p.play(maxf(0,span-remaining)*p.pitch_scale)

func vents(run,level):
	vent_level = 0.0
	for i in run.forge.plumes.size():
		var vent = run.forge.plumes[i]
		var dx = vent.pos.x-run.pos.x
		# The galleries are separated by solid bulkheads. Only hear a
		# call in the hot lane or while flying into it through a hatch.
		if level<=0 or absf(run.pos.y)>298 or (not vent.live and vent.timer>vent.delay):
			cut(i)
			continue
		# At cruising speed the next whistle can begin outside the
		# viewport. Give an approaching pilot another half-second.
		var incoming = smoothstep(32,335,run.speed.x*signf(dx))
		var distance = absf(dx)-221*incoming
		if distance>=515:
			cut(i)
			continue
		var proximity = 1-smoothstep(95,515,distance)
		vent_level = maxf(vent_level,proximity)
		var gain = level*proximity
		if vent.live:
			emit(i,"plume",dx,.171*gain,vent.duration,vent.timer)
		else:
			emit(i,"valve",dx,.208*gain,vent.delay,vent.timer,true)

func wire(run,level):
	var f = run.forge
	if level<=0 or not f.active or f.stun>0:
		cut(WIRE)
		return
	if f.solo>=0:
		var h = f.reel
		if not h or not h.live or h.hit or h.a==h.b:
			cut(WIRE)
			return
		var closest = Geometry2D.get_closest_point_to_segment(run.pos,h.a,h.b)
		var delta = closest-run.pos
		var hub = smoothstep(53,h.inner+23,run.pos.distance_to(h.pos))
		var amount = .071+.122*hub*(1-smoothstep(36,432,delta.length()))
		emit(WIRE,"unwind",delta.x,level*amount,h.duration,h.timer)
		return
	# The closest point on the conductor is where a dash will break it.
	var near = Geometry2D.get_closest_point_to_segment(run.pos,f.twins[0].pos,f.twins[1].pos)
	var offset = near-run.pos
	var proximity = 1-smoothstep(30,590,offset.length())
	if f.link:
		var gain = .045+.118*proximity
		if f.order!="":
			gain *= .55
		emit(WIRE,"hotwire",offset.x,level*gain)
	else:
		emit(WIRE,"converge",offset.x,level*(.114+.062*proximity),f.delay,f.warm,true)

func combat(run,blocked):
	var f = run.forge
	var shorted = f.shorts!=contacts
	var armed = f.cue!=attacks
	var landed = f.impact!=landings
	var fell = f.solo!=solo and f.solo>=0
	var broken = shielded and f.crack>0 and not f.coil
	if blocked:
		stop()
		layer.stop_squad()
		sync(f)
		return
	if active!=f.active or fell or shorted or broken:
		layer.stop_strikes()
	sync(f)
	var level = layer.effects()
	vents(run,level)
	wire(run,level)
	if not f.active or level<=0:
		attacks = 0
		return
	if broken:
		layer.cue("crest","shedding",.237,0,1,(f.twins[solo].pos.x-run.pos.x)/490)
	elif shorted:
		layer.cue("crest","short",.26,0,1,(f.contact.x-run.pos.x)/260)
	elif fell:
		layer.cue("crest","unpaired",.188,0,1.16 if solo==1 else 1.0,(f.twins[solo].pos.x-run.pos.x)/490)
	elif landed and f.last_impact=="Stamp" and f.twins[0]:
		layer.cue("crest","recoil",.225,0,1,(f.twins[0].tip.x-run.pos.x)/450)
	# Follow the borrowed shield from the wreck to the surviving press.
	var response = layer.events.get("crest")
	if f.transfer>0 and response and response.playing and response.stream==layer.library.get("unpaired"):
		var from = f.wreck[1-solo]
		var x = lerpf(f.twins[solo].pos.x,from.x,smoothstep(0,.65,f.transfer))
		response.position.x = 720+clampf((x-run.pos.x)*1.27,-491,491)
	var e = f.twins[f.source] if f.source>=0 else null
	if armed and e:
		# A menu can pause an order. Resume the original pitch contour
		# at its actual position instead of replaying the initial attack.
		attacks = f.cue
		layer.warn(e,run.pos,ORDERS.get(f.order,""),maxf(0,e.duration-e.windup))
	var tell = layer.events.get("tell")
	if tell and tell.playing:
		if not e or e.windup<=0:
			tell.stop()
		else:
			tell.position.x = 720+clampf((e.pos.x-run.pos.x)*1.48,-472,472)

# Counterweights follows Magnetite through the lift without restarting
# the track. Keep the high frequencies free during charged attacks. A
# broken link leaves the underlying song alone until the twins recover.
func score(run,pressure,dt):
	var music = layer.scene.g.music
	var level = layer.music_level(music,music.current)
	var f = run.forge
	if level<=0 or music.current!=MAGNETITE or not music.players[MAGNETITE].playing or f.stun>0:
		layer.stop_parts(parts)
		return
	var head = music.players[MAGNETITE].get_playback_position()+AudioServer.get_time_since_last_mix()
	var side = smoothstep(111,497,absf(run.pos.y))
	var crossing = smoothstep(-1520,-914,run.pos.x)*(1-smoothstep(275,760,run.pos.x))
	var shaft = .097+.076*pressure
	var heat = .183*crossing*(1-side)
	var strings = .127*side*(1-.58*pressure)
	var twins = 0.0
	var answer = 0.0
	if active:
		shaft = .079
		heat = .182 if shielded else .118
		strings = 0.0
		if solo<0:
			twins = .186 if f.link else .115
		else:
			answer = .183 if shielded else .231
		if f.order!="":
			level *= .68
	elif f.won:
		shaft = 0
		heat *= .57
		strings = .159
	layer.play_part(parts,"capstan",head,level*shaft,dt)
	layer.play_part(parts,"pistons",head,level*heat,dt)
	layer.play_part(parts,"gallery",head,level*strings,dt)
	layer.play_part(parts,"twins",head,level*twins,dt)
	layer.play_part(parts,"solo",head,level*answer,dt)
