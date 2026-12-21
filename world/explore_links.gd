extends RefCounted

const Rules = preload("res://world/reactions.gd")
const WINDOW = Rules.WINDOW
const REARM = Rules.REARM
const RADIUS = Rules.RADIUS
const LINGER = 1.12
const JUMP = 385.0
const EPSILON = 1e-9
# Visible combat area relative to the player. Camera shake must never
# influence which hull a chain can strike.
const VIEW = Rect2(-720,-374,1440,728)
var socket = [-1,-1,-1,-1,-1]
var enabled = false
var cooldown = 0.0
var counts = [0,0,0,0,0,0]
var time = 0.0
var bursts = []
var zones = []
var arcs = []
var cue = 0
var last_kind = -1
var last_pos = Vector2.ZERO

func fit(parts):
	socket = Rules.read(parts)
	enabled = false
	for n in Rules.PAIRS.size():
		if Rules.matches(socket,n):
			enabled = true
			break

func arrive(_run):
	# A deck change leaves the field behind. Keep the shared rearm timer
	# and serial across travel, refits and trips to the firing range.
	arcs.clear()
	bursts.clear()
	zones.clear()

func color(channel):
	return socket[channel] if channel>=0 and channel<socket.size() else -1

func expired(e):
	return e.get("link_until",0.0)<=time+EPSILON

func breached(e):
	return e.get("breach",0.0)>time+EPSILON

func arm(b,channel):
	# Do not reread a socket when a delayed missile lands. Unchipped
	# weapons still benefit from an existing Breach.
	if channel<0 or channel>=socket.size() or b.get("bad",false):
		return b
	b.link_chip = color(channel)
	b.link_channel = channel
	return b

func legal(run,e):
	if not e or e.hp<=0 or e.dormant or e.locked or run.safe_entry or run.map.area==0 or run.hull<=0:
		return false
	if not VIEW.grow(e.radius).has_point(e.pos-run.pos):
		return false
	if e.freight and (not run.convoy.exposed or not is_same(e,run.convoy.hauler) or run.convoy.stage!=run.convoy.CHASE):
		return false
	if e.boss and is_same(e,run.bridge.boss) and not run.bridge.active:
		return false
	return not run.on_station(e) and run.map.clear_ray(run.pos,e.pos)

func tick(run,_g,dt):
	if run.safe_entry or run.map.area==0 or dt<=0:
		return
	time += dt
	cooldown -= dt
	if cooldown<EPSILON:
		cooldown = 0.0
	if not arcs and not bursts and not zones:
		return
	# Resolve lightning outside the projectile hit loop. A killed target,
	# closed wall or returning patrol can invalidate a pending jump.
	for arc in arcs:
		var e = arc.target
		if e:
			arc.target = null
			if e in run.enemies and legal(run,e) and run.map.clear_ray(arc.start,e.pos):
				run.hit(e,arc.power)
	for group in [arcs,bursts,zones]:
		for i in range(group.size()-1,-1,-1):
			group[i].life -= dt
			if group[i].life<EPSILON:
				group.remove_at(i)

func react(run,_g,b,e,amount):
	if amount<=0 or not b.has("link_channel") or b.bad or b.has("link_flare") or b.has("special"):
		return amount
	var channel = b.link_channel
	var grade = b.link_chip
	var ready = enabled and cooldown<=0 and grade>=0
	if not ready and not breached(e):
		return amount
	if not legal(run,e) or not run.map.clear_ray(b.pos,e.pos):
		return amount
	if ready:
		var n = Rules.pair(grade,e.get("link_chip",-1))
		if n>=0 and not expired(e) and channel!=e.link_channel:
			e.link_until = 0.0
			trigger(run,e,n)
		else:
			e.link_chip = grade
			e.link_channel = channel
			e.link_until = time+WINDOW
	return amount*1.3 if breached(e) else amount

func trigger(run,e,n):
	cooldown = REARM
	counts[n] += 1
	cue += 1
	last_kind = n
	last_pos = e.pos
	var burst = {"id":cue,"enemy":e.id,"pos":e.pos,"pair":n,"first":e.get("link_chip",-1),"life":LINGER,"duration":LINGER,
		"radius":e.radius,"rotation":time,"count":0,"amount":0.0,"offline":false}
	bursts.append(burst)
	match n:
		Rules.BREACH:
			e.breach = time+3.0
		Rules.ARC:
			burst.count = chain(run,e)
		Rules.FLARE:
			scatter(run,e,burst.rotation)
		Rules.TRANSFER:
			burst.amount = clampf(run.stats[4]-run.shield,0,10)
			run.shield += burst.amount
		Rules.STASIS:
			zones.append({"id":cue,"pos":e.pos,"life":2.0})
		Rules.SURGE:
			var mastery = run.systems.mastery
			burst.offline = not mastery.has_cells
			if mastery.has_cells:
				var before = mastery.charged.reserve
				mastery.bank(.5)
				burst.amount = mastery.charged.reserve-before

func chain(run,target):
	var origin = target.pos
	var used = [target.id]
	for i in 3:
		var nearest = null
		var best = JUMP*JUMP
		for e in run.enemies:
			var distance = origin.distance_squared_to(e.pos)
			if distance>=best or e.id in used or not legal(run,e):
				continue
			if run.map.clear_ray(origin,e.pos):
				nearest = e
				best = distance
		if not nearest:
			break
		used.append(nearest.id)
		arcs.append({"start":origin,"end":nearest.pos,"target":nearest,"power":run.stats[0]*2.35,"life":.29})
		origin = nearest.pos
	return used.size()-1

func scatter(run,e,initial):
	for i in 10:
		var ray = Vector2.from_angle(initial+i*TAU/10)
		var origin = e.pos+ray*(e.radius+11)
		# Never put a fragment on the other side of a bulkhead. The normal
		# swept projectile pass will stop a blocked ray on the wall itself.
		if not run.map.clear_ray(e.pos,origin):
			origin = e.pos
		var shard = run.fire(origin,ray,625,run.stats[0]*1.2,"pellet")
		shard.link_flare = true
		shard.struck.append(e.id)

func speed(run,p,ahead=0.0):
	# Predicted dash contacts sample the field at each projected frame.
	# A short-lived field can expire before an intercepted round arrives.
	for zone in zones:
		if zone.life>ahead+EPSILON and p.distance_squared_to(zone.pos)<RADIUS*RADIUS and run.map.clear_ray(zone.pos,p):
			return .35
	return 1.0
