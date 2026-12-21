extends RefCounted

const Fits = preload("res://world/loadouts.gd")
const Flight = preload("res://world/special.gd")
const LENGTH = Flight.LENGTH
const COOLDOWN = Flight.COOLDOWN
const SHIELD = Flight.SHIELD
const INTERVAL = .6
const SPREAD = .35
const STORM_INTERVAL = .7
const ARC_LIFE = .26
const REFLECT_LIFE = .23
const REACH = 665.0
const FIRST = 555.0
const HOP = 290.0
const CONTACTS = 6
const ELITE_LIMIT = .36
const BOSS_LIMIT = .22
const REPAIR = 40.0
const SHIELD_RATE = 3.0
const WING_RATE = 2.0

var kind = -1
var active = -1
var left = 0.0
var cooldown = 0.0
var volley = 0
var trigger = 0
var rebounds = 0
var last_reflect = Vector2.ZERO
var last_axis = Vector2.UP
var arcs = []
var flashes = []
var repaired = 0.0
var _power = 0.0
var _spent = {}
var _salvo = -1
var _flying = 0.0
var _prune = false

func cancel():
	active = -1
	left = 0.0
	volley = 0
	repaired = 0.0
	arcs.clear()
	flashes.clear()
	_spent.clear()
	# A refit can happen while missiles are airborne. Changing back to
	# the same family must not re-arm them or restore a spent activation.
	if _salvo>=0:
		_prune = true
		_salvo = -1
	_flying = 0.0

func fit(gear):
	var next = Fits.special(gear.equipped+gear.supports)
	if next!=kind:
		cancel()
		kind = next

func arrive(_run):
	cancel()

func flying(run):
	return run.map.area!=0 and not run.safe_entry and run.hull>0 and run.briefing<0

func ready(run):
	return kind>=0 and active<0 and cooldown<=0 and flying(run)

func activate(run,_g):
	if not ready(run):
		return false
	trigger += 1
	_salvo = trigger
	_spent.clear()
	volley = 0
	active = kind
	left = LENGTH[kind]
	cooldown = COOLDOWN
	match kind:
		0:
			_power = run.stats[1]*.78
			firestorm(run)
		1:
			_power = run.stats[0]*1.75
		2:
			_power = run.stats[0]*2.9
			thunderhead(run)
		3:
			repaired = clampf(run.stats[5]-run.hull,0,REPAIR)
			run.hull += repaired
	return true

func legal(run,e):
	# Reuse the exact visibility and encounter protections on weapon
	# links. A bouncing attack also needs its own clear segment.
	return e and run.pos.distance_squared_to(e.pos)<=REACH*REACH and run.links.legal(run,e)

func nearest(run,origin,reach,skip=[]):
	var distance = reach*reach
	var found
	for e in run.enemies:
		var d = origin.distance_squared_to(e.pos)
		if d>distance or e.id in skip or not legal(run,e):
			continue
		if origin!=run.pos and not run.map.clear_ray(origin,e.pos):
			continue
		found = e
		distance = d
	return found

func strike(run,e,power):
	# A dense point-blank barrage is still fully reflected. Only the
	# damage a single activation can deal to one command ship is limited.
	if not e.elite and not e.freight:
		return run.hit(e,power)
	var fraction = BOSS_LIMIT if e.boss or e.tide==3 else ELITE_LIMIT
	var used = _spent.get(e.id,0.)
	var remaining = floorf(e.max*fraction)-used
	if remaining<=0:
		return 0
	var before = e.hp
	var limit = remaining/1.5 if e.stun>0 else remaining
	var amount = run.hit(e,minf(power,limit))
	_spent[e.id] = used+maxf(0,before-e.hp)
	return amount

static func muzzle(run,axis,lane):
	var p = run.pos+axis*16-axis.orthogonal()*lane*13
	return p if run.map.passable(p,2) and run.map.clear_ray(run.pos,p,2) else run.pos

func firestorm(run):
	volley += 1
	last_axis = run.face.normalized()
	# Split each fan across nearby contacts. A lone target receives every
	# missile. A target lost to a kill or a closing door is replaced in flight.
	var targets = []
	var skip = []
	for i in 5:
		var e = nearest(run,run.pos,REACH,skip)
		if not e:
			break
		targets.append(e)
		skip.append(e.id)
	if targets:
		var aim = run.pos.direction_to(targets[0].pos)
		if aim!=Vector2.ZERO and last_axis.dot(aim)<.6:
			last_axis = aim
	if last_axis==Vector2.ZERO:
		last_axis = Vector2.UP
	for i in 5:
		var lane = i-2
		var origin = muzzle(run,last_axis,lane)
		var target = targets[i%targets.size()] if targets else null
		var b = run.fire(origin,last_axis.rotated(lane*SPREAD),720,_power,"rocket",false,target)
		b.special = 0
		b.salvo = _salvo
	_flying = 1.2

func guide(run):
	for b in run.rounds:
		if b.get("special",-1)!=0:
			continue
		if b.guided and legal(run,b.seek) and run.map.clear_ray(b.pos,b.seek.pos):
			continue
		b.seek = nearest(run,b.pos,REACH)
		b.guided = b.seek!=null

func thunderhead(run):
	volley += 1
	var start = run.pos
	var struck = []
	for i in CONTACTS:
		var e = nearest(run,start,FIRST if i==0 else HOP,struck)
		if not e:
			break
		arcs.append({"a":start,"b":e.pos,"left":ARC_LIFE,"order":i})
		struck.append(e.id)
		strike(run,e,_power)
		start = e.pos

func reflect(run,_g,b):
	if active!=1 or not b.bad or not flying(run):
		return false
	if run.pos.distance_squared_to(b.pos)>SHIELD*SHIELD or not run.map.clear_ray(run.pos,b.pos):
		return false
	var e = nearest(run,b.pos,REACH)
	var axis = b.pos.direction_to(e.pos) if e else -b.v.normalized()
	if axis==Vector2.ZERO:
		axis = Vector2.UP
	b.bad = false
	b.guided = false
	b.seek = null
	b.crit = false
	b.age = 0.0
	b.fx = "needle"
	b.power = _power
	b.v = axis*960
	b.special = 1
	b.salvo = _salvo
	b.tail.clear()
	b.struck.clear()
	b.erase("crossed")
	rebounds += 1
	last_reflect = b.pos
	if flashes.size()>=24:
		flashes.pop_front()
	flashes.append({"pos":b.pos,"axis":axis,"left":REFLECT_LIFE})
	return true

func impact(run,_g,b,e):
	if b.salvo!=_salvo or b.special!=kind or not flying(run):
		return true
	if not legal(run,e) or not run.map.clear_ray(b.pos,e.pos):
		return false
	var dealt = strike(run,e,b.power)
	var color = Fits.COLOR[b.special] if dealt>0 else "6d9abb"
	run.burst(b.pos,14,color,.16,"",null,"impact" if dealt>0 else "shield",b.v.normalized())
	return true

func age(effects,dt):
	for i in range(effects.size()-1,-1,-1):
		effects[i].left -= dt
		if effects[i].left<=.000001:
			effects.remove_at(i)

func tick(run,_g,dt):
	if dt<=0 or not flying(run):
		return
	if _prune:
		_prune = false
		run.rounds = run.rounds.filter(func(b):return not b.has("special") or b.salvo==_salvo)
	if cooldown>0:
		cooldown -= dt
		if cooldown<.000001:
			cooldown = 0.
	if _flying>0:
		_flying -= dt
		guide(run)
	if active<0:
		return
	if flashes:
		age(flashes,dt)
	if arcs:
		age(arcs,dt)
	var seconds = minf(left,dt)
	left -= seconds
	var elapsed = LENGTH[active]-left+.000001
	match active:
		0:
			while volley<5 and elapsed>=volley*INTERVAL:
				firestorm(run)
		2:
			while volley<3 and elapsed>=volley*STORM_INTERVAL:
				thunderhead(run)
		3:
			run.shield = minf(run.stats[4],run.shield+SHIELD_RATE*seconds)
			if run.record.enlisted() and run.wing_hp>0:
				var limit = run.record.ROSTER[run.record.escort][3]
				run.wing_hp = minf(limit,run.wing_hp+WING_RATE*seconds)
	if left<.000001:
		left = 0.
		active = -1
		arcs.clear()
		flashes.clear()
