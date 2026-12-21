extends RefCounted

const Ash = preload("res://world/ash.gd")
const Loot = preload("res://world/foundry_loot.gd")
const Difficulty = preload("res://world/difficulty.gd")
const Tactics = preload("res://world/rogue_tactics.gd")
const BAYS = [Vector2(1190,-268),Vector2(1190,268)]
const ARENA = Rect2(504,-876,1408,1752)
const BAY = Rect2(424,-960,1576,1920)
const FURNACES = [-920,-205,175]
const CYCLE = ["Volley","Stamp","Crosscut","Shatter"]
const WINDUP = {"Stamp":.90,"Volley":.76,"Shatter":.74,"Crosscut":.88,"Reel":1.10}
const POWER = {"Stamp":43,"Volley":20,"Shatter":25,"Crosscut":22,"Reel":39}
const LUNGE = .34
const PLATING = .45
# Two rows in each gallery. The central lane never crosses a patrol.
const WATCH = [
	[Vector2(-1015,622),0],[Vector2(-826,513),3],[Vector2(-699,740),1],[Vector2(-545,616),2],
	[Vector2(-241,591),1],[Vector2(-83,481),3],[Vector2(145,649),4],[Vector2(272,786),0]
]
var plumes = []
var twins = [null,null]
var wreck = [null,null]
var active = false
var won = false
var solo = -1
var reel
var capacity = 0
var coil = 0
var transfer = 0.0
var crack = 0.0
var solo_time = 1.10
var link = false
var band = 18.0
var delay = 1.05
var warm = 0.0
var stun = 0.0
var break_time = 1.65
var shorts = 0
var contact = Vector2.ZERO
var order = ""
var source = -1
var cue = 0
var impact = 0
var last_impact = ""
var salvage

var elapsed = 0.0
var phase = 0
var cooldown = 0.0
var touch = 0.0
var thrust = 1.0
var strength = 1.0
var cadence = 1.0
var spin = 1
var watch = []

func deploy(run):
	won = Ash.won(run.record)
	var cycle = mini(10,run.record.cycle)
	var scale = Difficulty.HULL[run.level]/1.24*(1+.16*cycle)
	capacity = roundi(3300*scale)
	thrust = Difficulty.SPEED[run.level]/1.09
	strength = Difficulty.DAMAGE[run.level]*(1+.052*cycle)
	cadence = Difficulty.RATE[run.level]/1.18
	spin = -1 if run.record.cycle%2 else 1
	for i in FURNACES.size():
		var x = FURNACES[i]
		plumes.append({"pos":Vector2(x,0),"a":Vector2(x,-298),"b":Vector2(x,298),
			"axis":Vector2.UP if i==1 else Vector2.DOWN,"radius":47.0,
			"live":i==1,"timer":[1.12,.52,.47][i],"rest":2.15,"duration":1.55,"delay":.94,"hit":false})
	for lane in 2:
		var side = 2*lane-1
		for i in WATCH.size():
			var p = WATCH[i][0]*Vector2(1,side)
			var kind = WATCH[i][1]
			if (lane+cycle)%2:
				kind = [2,3,0,1,2,4,3,1][i]
			var guard = run.spawn("7/watch/%d.%d"%[lane,i],p,kind)
			if guard:
				guard.dormant = true
				watch.append(guard)
	for i in 2:
		var e = run.spawn(Ash.id(i),BAYS[i],3)
		if not e:
			continue
		e.press = i
		e.elite = true
		e["class"] = 5
		e.kind = "press"
		e.title = Ash.PAIR[i]
		e.radius = 59
		e.max = roundi([2780,2470][i]*scale)
		e.hp = e.max
		e.aim = Vector2.LEFT
		e.facing = e.aim
		e.dormant = true
		e.tip = e.pos
		twins[i] = e
	if not won and twins.has(null):
		solo = 1-twins.find(null)
		coil = capacity
		twins[solo].enraged = true
		twins[solo].pos = Ash.CENTER

func vent(run,g,h,dt,dashing):
	h.timer -= dt
	if h.timer<=0:
		h.live = not h.live
		h.timer += h.duration if h.live else h.rest
		h.hit = false
	if h.live and not h.hit and absf(h.pos.x-run.pos.x)<=h.radius and absf(run.pos.y)<=298:
		h.hit = true
		if dashing:
			run.slip(g,true)
		else:
			run.hurt(g,33*strength,h.axis)

func crews(run):
	# Break contact on crossing between galleries or into the casting bay.
	# Finish returning to the post in the ordinary patrol routine.
	for e in watch:
		if e.hp<=0:
			continue
		var sleeping = active or absf(run.pos.y)<326 or run.pos.y*e.home.y<0
		if e.dormant!=sleeping:
			e.dormant = sleeping
			if sleeping:
				Tactics.clear(e)
				e.rush = 0
				e.engaged = false
				e.cd = .62

func clear_order():
	order = ""
	reel = null
	for e in twins:
		if e:
			Tactics.clear(e)
			e.rush = 0
			e.touch = 0

func engage(run):
	if active or won:
		return
	active = true
	elapsed = 0
	phase = 0
	cooldown = .45
	warm = delay if solo<0 else 0.0
	for e in twins:
		if e:
			e.engaged = true
			e.dormant = false
	# A spent gallery volley cannot hit the player during the opening.
	run.rounds = run.rounds.filter(func(b):return not b.bad)
	run.beams.clear()

func disarm(run):
	clear_order()
	run.rounds = run.rounds.filter(func(b):return not b.has("press"))
	link = false
	touch = 0
	stun = 0
	warm = 0
	for e in twins:
		if e:
			e.stun = 0
			e.motion = Vector2.ZERO

func withdraw(run):
	disarm(run)
	transfer = 0
	active = false
	for e in twins:
		if e:
			e.dormant = true
			e.engaged = false

func interrupt(run,g,p):
	disarm(run)
	contact = p
	shorts += 1
	stun = solo_time if solo>=0 else break_time
	cooldown = .42
	for e in twins:
		if e:
			e.stun = stun
			run.burst(e.pos,80,"86ffe6",.45,"",null,"breach",e.aim)
	if solo>=0:
		absorb(run,roundi(capacity*.10))
	run.slip(g,true)

func absorb(run,damage):
	var blocked = minf(damage,coil)
	coil -= blocked
	if not coil and blocked>0:
		# The final impact may come from inside the projectile loop.
		# Expire the attack here, leave array removals to that loop.
		clear_order()
		for b in run.rounds:
			if b.has("press"):
				b.age = 10
		phase = 0
		crack = .68
		transfer = 0
		stun = solo_time
		twins[solo].stun = stun
		twins[solo].motion = Vector2.ZERO
		cooldown = .24
		run.burst(twins[solo].pos,97,"86ffe6",.6,"",null,"breach")
	return damage-blocked

func complete(run,g,e):
	wreck[e.press] = e.pos
	disarm(run)
	twins[e.press] = null
	run.burst(e.pos,112,"ffab4f",.92,"",null,"press",e.facing)
	run.sparks.back().press = e.press
	g.sfx("rupture",720+e.pos.x-run.pos.x)
	if not Ash.won(run.record):
		solo = 1-e.press
		twins[solo].enraged = true
		coil = capacity
		transfer = .65
		phase = 0
		cooldown = transfer
		return
	solo = -1
	coil = 0
	transfer = 0
	crack = 0
	won = true
	active = false
	if run.record.taken.has(Ash.RECORDING):
		return
	run.record.taken[Ash.RECORDING] = true
	run.gear.scrap += 180
	salvage = Loot.reward(run.gear)
	run.loot(g,salvage,e.pos,run.Salvage.BOSS)
	run.burst(e.pos+Vector2(0,45),6,"ffd28c",1.4,"+180",null,"bounty")

func align(e,p):
	if e.pos!=p:
		e.aim = e.pos.direction_to(p)

func turn(e,dt):
	# The move has a locked bearing. Give the heavy hull time to rotate
	# into it during the warning, even after a point blank flyby.
	var angle = e.facing.angle_to(e.aim)
	var limit = dt*(6.5 if e.hint else 4.6)
	e.facing = e.aim if absf(angle)<=limit else e.facing.rotated(signf(angle)*limit).normalized()
	e.tilt = Vector2.DOWN.angle_to(e.facing)

func steer(run,e,dt):
	# Track the player from opposite ends of a rotating diameter. A
	# sideways oscillation moves the live wire past a stationary pilot.
	var t = elapsed*spin
	var axis = Vector2.UP.rotated(t*.69)
	var center = run.pos.clamp(Vector2(798,-572),Vector2(1590,572))
	var goal = center+axis*(268 if e.press==0 else -268)+axis.orthogonal()*128*sin(t*1.52)
	var speed = 202
	if solo>=0:
		goal = run.pos+axis*233
		speed = 241
	else:
		var partner = twins[1-e.press]
		if e.pos.distance_to(partner.pos)<154 and (goal-e.pos).dot(partner.pos-e.pos)>0:
			goal = partner.pos+partner.pos.direction_to(e.pos)*168
	var next = e.pos.move_toward(goal.clamp(ARENA.position,ARENA.end),speed*thrust*dt)
	e.motion = (next-e.pos)/dt
	e.pos = next
	align(e,run.pos)

func endpoint(e):
	var reach = 493 if e.enraged else 426
	for i in 2:
		if e.aim[i]>0:
			reach = minf(reach,(ARENA.end[i]-e.pos[i])/e.aim[i])
		elif e.aim[i]<0:
			reach = minf(reach,(ARENA.position[i]-e.pos[i])/e.aim[i])
	if solo<0:
		# Keep enough space between the two hulls for a pilot to cut
		# the cable even at the end of the charge.
		var offset = twins[1].pos-e.pos
		var along = offset.dot(e.aim)
		var side = offset.cross(e.aim)
		if along>0 and absf(side)<171:
			reach = minf(reach,along-sqrt(171*171-side*side))
	return e.pos+e.aim*maxf(0,reach)

func reel_tip(axis):
	# Even tangency blocks a deck ray. Leave a subpixel gap at the wall.
	var bounds = BAY.grow(-.01)
	var reach = reel.reach
	for i in 2:
		if axis[i]>0:
			reach = minf(reach,(bounds.end[i]-reel.pos[i])/axis[i])
		elif axis[i]<0:
			reach = minf(reach,(bounds.position[i]-reel.pos[i])/axis[i])
	return reel.pos+axis*reach

func point_reel(e,axis):
	var h = reel
	h.axis = axis
	h.b = reel_tip(axis)
	h.a = h.pos.move_toward(h.b,h.inner)
	e.aim = axis

func wind(e):
	# Hammer swings a shorter, heavier cable. Anvil sweeps a wider arc.
	# Both reverse on the next cast, with the same clear hub.
	var turn = (3.50 if solo==0 else -4.48)*(-1 if phase%4==3 else 1)
	var start = e.aim.rotated(-turn*.32)
	reel = {"pos":e.pos,"start":start,"turn":turn,"inner":115.0,"reach":500.0,
		"band":band,"live":false,"hit":false,"delay":e.duration,"duration":1.8,"timer":e.duration}
	point_reel(e,start)

func sweep(run,g,e,dt,origin,dashing):
	var h = reel
	var previous = h.timer
	h.timer = maxf(0,h.timer-dt)
	var travel = origin.distance_to(run.pos)+absf(h.turn)*h.reach*dt/h.duration
	var steps = maxi(1,ceili(travel/h.band))
	for i in range(1,steps+1):
		var k = float(i)/steps
		var progress = 1-lerpf(previous,h.timer,k)/h.duration
		var axis = h.start.rotated(h.turn*progress)
		var pos = origin.lerp(run.pos,k)
		if h.hit or not BAY.has_point(pos):
			continue
		var delta = pos-h.pos
		var length = delta.dot(axis)
		if length<h.inner or length>h.reach or absf(delta.cross(axis))>h.band:
			continue
		if length>h.pos.distance_to(reel_tip(axis)):
			continue
		h.hit = true
		if dashing and origin!=run.pos:
			interrupt(run,g,h.pos+axis*length)
			return
		run.hurt(g,e.power,-axis.orthogonal()*signf(h.turn))
	point_reel(e,h.start.rotated(h.turn*(1-h.timer/h.duration)))
	if h.timer<=0:
		clear_order()
		cooldown = .32/cadence

func arm(run,action=""):
	if not action:
		if solo<0:
			action = CYCLE[phase%4]
		elif coil and phase%2==0:
			action = "Reel"
		else:
			var step = phase/2 if coil else phase
			action = CYCLE[(1-solo)+2*(step%2)]
	source = solo if action=="Reel" else 0 if action in ["Stamp","Shatter"] else 1
	var e = twins[source]
	var lead = run.speed.limit_length(435)*.26 if run.level>=2 else Vector2.ZERO
	align(e,run.pos+lead)
	if action=="Stamp":
		e.tip = endpoint(e)
		if e.tip.distance_to(e.pos)<130 or e.pos.distance_to(run.pos)>595:
			action = "Shatter"
	phase += 1
	cue += 1
	order = action
	e.hint = action
	e.duration = WINDUP[action]
	e.windup = e.duration
	e.power = POWER[action]*strength
	e.motion = Vector2.ZERO
	e.rays.clear()
	var extra = 2 if e.enraged else 0
	match action:
		"Reel":
			if solo==0:
				e.power *= 1.2
			wind(e)
		"Stamp":
			e.rays.append(e.aim)
		"Volley":
			Tactics.fan(e,e.aim,5+extra,.165)
		"Shatter":
			Tactics.fan(e,e.aim,9+extra,.27)
		"Crosscut":
			for side in [-1,1]:
				Tactics.fan(e,e.aim.rotated(side*.36),3+extra,.14)

func landed():
	impact += 1
	last_impact = order
	clear_order()
	cooldown = (.39 if solo>=0 else .61)/cadence

func release(run,g,e):
	if order=="Reel":
		reel.live = true
		reel.timer = reel.duration
		impact += 1
		last_impact = order
		return
	if order=="Stamp":
		e.rush = LUNGE
		return
	for ray in e.rays:
		var flak = order=="Shatter"
		run.fire(e.pos,ray,(365 if flak else 497)*thrust,e.power,"flak" if flak else "shard",true).press = e.press
		if order=="Crosscut":
			run.fire(e.pos,ray,269*thrust,e.power,"flak",true).press = e.press
	g.sfx("turret",720+e.pos.x-run.pos.x)
	landed()

func ram(run,g,e,dt,origin,dashing):
	var before = e.pos
	e.pos = before.lerp(e.tip,minf(1,dt/e.rush))
	e.motion = (e.pos-before)/dt
	e.rush = maxf(0,e.rush-dt)
	var separation = Geometry2D.get_closest_point_to_segment(Vector2.ZERO,before-origin,e.pos-run.pos)
	if not e.touch and separation.length()<e.radius+14:
		e.touch = 1
		run.slip(g,dashing)
		run.hurt(g,e.power,e.aim)
	if e.rush<=0:
		landed()

func wire(run,g,dt,origin,dashing,first,last):
	if not link:
		warm = maxf(0,warm-dt)
		if warm>0:
			return
		link = true
	var a = twins[0].pos
	var b = twins[1].pos
	touch = maxf(0,touch-dt)
	# A boost and the moving wire can trade sides within one frame.
	# Sample both motions together, using the same half width as the art.
	var distance = run.pos.distance_to(origin)+maxf(a.distance_to(first),b.distance_to(last))
	var steps = maxi(1,ceili(distance/band))
	for i in range(1,steps+1):
		var k = float(i)/steps
		var p = origin.lerp(run.pos,k)
		var near = Geometry2D.get_closest_point_to_segment(p,first.lerp(a,k),last.lerp(b,k))
		if p.distance_to(near)>band:
			continue
		if dashing and origin!=run.pos:
			interrupt(run,g,near)
		elif touch<=0:
			touch = .97
			run.hurt(g,28*strength,near.direction_to(p))
		return

func tick(run,g,dt,origin=null,dashing=false):
	if origin==null:
		origin = run.pos
	transfer = maxf(0,transfer-dt)
	crack = maxf(0,crack-dt)
	for h in plumes:
		vent(run,g,h,dt,dashing)
	if not active and not won and run.pos.x>=460:
		engage(run)
	elif active and run.pos.x<395:
		withdraw(run)
	crews(run)
	if not active:
		for e in twins:
			if e:
				e.pos = e.pos.move_toward(Ash.CENTER if solo>=0 else e.home,dt*148)
				align(e,run.pos)
				turn(e,dt)
		return
	for e in twins:
		if e:
			if e.hp<=0:
				return
			e.age += dt
			e.flash = maxf(0,e.flash-dt)
			e.motion = Vector2.ZERO
	if stun>0:
		stun = maxf(0,stun-dt)
		for e in twins:
			if e:
				e.stun = stun
		if stun<=0 and solo<0:
			warm = delay
		return
	var a = twins[0].pos if solo<0 else Vector2.ZERO
	var b = twins[1].pos if solo<0 else Vector2.ZERO
	elapsed += dt
	for e in twins:
		if e and not e.hint and order!="Stamp":
			steer(run,e,dt)
	if order:
		var e = twins[source]
		if reel and reel.live:
			sweep(run,g,e,dt,origin,dashing)
		elif e.rush>0:
			ram(run,g,e,dt,origin,dashing)
		else:
			e.windup = maxf(0,e.windup-dt)
			if reel:
				reel.timer = e.windup
			if e.windup<=0:
				release(run,g,e)
	else:
		cooldown -= dt
		if cooldown<=0:
			arm(run)
	if solo<0:
		wire(run,g,dt,origin,dashing,a,b)
	for e in twins:
		if e:
			turn(e,dt)
