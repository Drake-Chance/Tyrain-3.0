extends RefCounted

const Deck = preload("res://world/rogue_environment.gd")
# Index each table by the pilot's service grade.
const PERIOD = [10.0,9.0,8.0]
const VOLLEYS = [3,4,4]
const BOLTS = 3
const STRIKE = [24,29,38]
const SHIELD = [22,30,38]
const PATCH = [8,11,14]
const PULSE = [164,194,224]
const RAIL = [205,275,355]
const REACH = [720,780,840]
const WIDTH = [23,29,35]
const CROSS_TIME = .42
const INTERVAL = .15
const TIME = [.82,.68,.56]

var cooldown = 0.0
var period = 0.0
var clock = 0.0
var duration = 0.0
var pilot = -1
var grade = 0
var count = 0
var origin = Vector2.ZERO
var goal = Vector2.ZERO
var axis = Vector2.UP
var radius = 0.0
var trace = []
var hits = []
var volleys = 0
var anchor

func stop():
	clock = 0.0
	trace.clear()
	hits.clear()

func reset():
	stop()
	anchor = null
	cooldown = 0.0
	period = 0.0
	duration = 0.0
	pilot = -1
	grade = 0
	count = 0
	volleys = 0
	radius = 0.0
	origin = Vector2.ZERO
	goal = Vector2.ZERO
	axis = Vector2.UP

func begin(run):
	if cooldown>0 or run.guard or run.safe_entry or run.map.area==0:
		return
	if not run.record.enlisted() or run.wing_hp<=0 or run.hull<=0:
		return
	pilot = run.record.escort
	grade = run.record.service.rank(pilot)
	count += 1
	period = PERIOD[grade]
	cooldown = period
	duration = TIME[pilot]
	clock = duration
	origin = run.wing
	axis = run.face
	trace.clear()
	hits.clear()
	match pilot:
		0: crossfire(run)
		1: patch(run)
		2: rail(run)

func crossfire(run):
	var e = run.nearest(origin,640)
	if e and e.pos!=origin:
		axis = origin.direction_to(e.pos)
	var across = axis.orthogonal()
	if across.dot(origin-run.pos)>0:
		across = -across
	goal = run.pos
	# Prefer a long crossing to the opposite flank. In a side passage
	# shorten the pass, then try the open flank instead.
	for scale in [1.0,.7,.4,-.65,-.4]:
		var p = run.pos+across*scale*165+axis*45
		if run.map.passable(p,18) and run.map.clear_ray(run.pos,p,18) and run.map.clear_ray(origin,p,18):
			goal = p
			break
	# Stay protected through the attack run. With no target (a spent
	# ambush, for instance), cover only the initial break from formation.
	run.wing_guard = maxf(run.wing_guard,duration+.16 if e else CROSS_TIME+.14)
	trace.append(origin)
	volleys = 0
	burst(run)

func burst(run):
	var e = run.nearest(run.wing,640)
	var heading = axis
	if e:
		var p = e.pos+e.motion*minf(.32,run.wing.distance_to(e.pos)/1120)
		if p!=run.wing and run.map.clear_ray(run.wing,p):
			heading = run.wing.direction_to(p)
		elif e.pos!=run.wing:
			heading = run.wing.direction_to(e.pos)
	var amount = STRIKE[grade]*(1+.08*run.record.cycle)
	for i in BOLTS:
		var ray = heading.rotated((i-(BOLTS-1)*.5)*.043)
		run.fire(run.wing,ray,1120,amount,"drone").crossfire = true
	volleys += 1

func crossing():
	return clock>0 and pilot==0

func station(run,normal):
	var t = duration-clock
	var outbound = t<CROSS_TIME
	var from = origin if outbound else goal
	var to = goal if outbound else normal
	var k = smoothstep(0,CROSS_TIME,t) if outbound else smoothstep(CROSS_TIME,duration,t)
	var p = from.lerp(to,k)
	if not run.map.passable(p,18) or not run.map.clear_ray(run.wing,p,14) or not run.map.clear_ray(run.pos,p,14):
		return normal
	return p

func follow(run,goal,dt):
	var distance = run.wing.distance_to(run.pos)
	var speed = 1570 if run.blink>0 or crossing() or distance>225 else maxf(495,run.stats[6]+72)
	# A call can leave the wing on the far side of a doorway. Return by
	# the last visible point in the pilot's path, then through the hatch.
	if run.map.clear_ray(run.wing,run.pos,14):
		anchor = run.pos
		if not run.map.clear_ray(run.wing,goal,14):
			goal = run.pos
	elif anchor!=null and run.wing!=anchor and run.map.clear_ray(run.wing,anchor,14):
		goal = anchor
	else:
		goal = run.wing
		for p in run.map.route(run.wing,run.pos):
			if p!=run.wing and run.map.clear_ray(run.wing,p,14):
				goal = p
				break
	return run.wing.move_toward(goal,dt*speed)

func tick(run,dt):
	cooldown = maxf(0,cooldown-dt)
	if clock<=0:
		return
	clock = maxf(0,clock-dt)
	if clock<=0 or run.guard or not run.record.enlisted() or run.record.escort!=pilot:
		stop()
		return
	if crossing():
		trace.append(run.wing)
		if trace.size()>10:
			trace.pop_front()
		while volleys<VOLLEYS[grade] and duration-clock>=volleys*INTERVAL:
			burst(run)

func patch(run):
	goal = run.pos
	radius = PULSE[grade]
	var hull = minf(PATCH[grade],run.stats[5]-run.hull)
	var shield = minf(SHIELD[grade],run.stats[4]-run.shield)
	run.hull += hull
	run.shield += shield
	if hull+shield>0:
		run.burst(goal,42,"77ffbd",.71,"+%d"%ceili(hull+shield),null,"patch")
	# A dodge can happen inside the projectile loop. Mark rounds expired
	# in place, leaving that loop in sole control of array removals.
	for b in run.rounds:
		if b.bad and b.age<3.6 and goal.distance_squared_to(b.pos)<=radius*radius and run.map.clear_ray(goal,b.pos):
			b.age = 10
			hits.append(b.pos)

func aligned(map,e,tip):
	var p = Geometry2D.get_closest_point_to_segment(e.pos,origin,tip)
	return e.pos.distance_squared_to(p)<=pow(e.radius+radius,2) and map.clear_ray(p,e.pos)

func rail(run):
	radius = WIDTH[grade]
	var reach = REACH[grade]
	var amount = RAIL[grade]*(1+.08*run.record.cycle)
	var visible = []
	for e in run.enemies:
		if e.hp<=0 or e.dormant or run.on_station(e) or (e.freight and not run.convoy.exposed):
			continue
		if origin.distance_to(e.pos)<=reach and run.map.clear_ray(origin,e.pos):
			visible.append(e)
	# Count useful damage, not overkill. Prefer a heavy target or the
	# pilot's firing solution when two lines are otherwise close.
	var score = -1.0
	for e in visible:
		if origin==e.pos:
			continue
		var ray = origin.direction_to(e.pos)
		var tip = Deck.beam_end(run.map,{"pos":origin,"aim":ray,"reach":reach})
		var weight = .05*int(e.elite)+.03*int(is_same(e,run.target))-.01*origin.distance_to(e.pos)/reach
		for other in visible:
			if aligned(run.map,other,tip):
				weight += minf(amount,other.hp)/amount
		if weight>score:
			score = weight
			axis = ray
	goal = Deck.beam_end(run.map,{"pos":origin,"aim":axis,"reach":reach})
	for e in visible:
		if aligned(run.map,e,goal) and run.hit(e,amount)>0:
			hits.append(e.pos)
			run.burst(e.pos,31,"ffcf70",.28,"",null,"impact",axis)
