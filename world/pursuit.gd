extends RefCounted

const Challenge = preload("res://world/difficulty.gd")
const Tactics = preload("res://world/rogue_tactics.gd")
const Rewards = preload("res://world/wanted_rewards.gd")

# Intel tables use the area's index. The ship art uses ace 0..4.
const NAMES = ["","Lt. Mara Pike","Cmdr. Rusk","Dr. Vela","Marshal Sable","Judge Tern"]
const MOUNTS = Rewards.MOUNTS
const POINTS = [Vector2.ZERO,Vector2(1110,760),Vector2(230,846),Vector2(-1390,-842),
	Vector2(245,720),Vector2(1840,846)]
const COUNTERS = ["","Dash through a charge","Pulse to disarm the mines",
	"Dash across shield links","Dash through the ring","Dash through a firing line"]
const RANGE = 285.0
const HOLD_RANGE = 175.0
const LEASH = 625.0
const HULL = [0,3400,4300,4900,5950,7400]
const GUARDS = [[],[0,1,2],[3,2,0],[1,1,0],[4,0,1],[3,2,1]]
const OFFSETS = [Vector2(-104,-90),Vector2(60,-112),Vector2(-120,48)]
const WARD_OFFSETS = [Vector2(-178,-31),Vector2(90,143),Vector2(-73,185)]
var leader
var escorts = []
var hazards = []
var active = false
var defeated = false
var cue = 0

static func id(area):
	return "%d/pursuit"%area

const Fields = preload("res://world/pursuit_fields.gd")
const STYLE = ["Interceptor","Sapper","Medic","Interdictor","Magistrate"]
const ORDERS = [
	["Rush","Rush","Guard fan","Broadside"],
	["Mines","Broadside","Mines","Flak ring"],
	["Guard fan","Barrage","Broadside","Flak ring"],
	["Wave","Guard fan","Wave","Broadside"],
	["Crosshairs","Barrage","Crosshairs","Flak ring"]
]
const TIMES = {"Rush":.58,"Mines":.96,"Wave":.78,"Crosshairs":1.05,
	"Guard fan":.42,"Barrage":.62,"Broadside":.5,"Flak ring":.5}
var variant = 0
var age = 0.0
var lost = 0.0

func deploy(run):
	var area = run.map.area
	if not area or run.record.taken.has(id(area)):
		return
	var cycle = run.record.cycle
	var scale = Challenge.HULL[run.level]/1.24*(1+.20*mini(10,cycle))
	var home = POINTS[area]
	variant = cycle%3
	leader = run.spawn(id(area),home,5)
	leader.ace = area-1
	leader.dormant = true
	leader.radius = 52
	leader.title = NAMES[area]
	leader.style = STYLE[leader.ace]
	leader.max = roundi(HULL[area]*scale)
	leader.hp = leader.max
	var count = 3 if cycle>0 or area==5 else 2
	for i in count:
		var kind = GUARDS[area][(i+variant)%3]
		var offset = WARD_OFFSETS[i] if area==3 else OFFSETS[i]
		var guard = run.spawn("%s/%d"%[leader.id,i],home+offset,kind)
		if not guard:
			continue
		guard.dormant = true
		guard.escort = leader.ace
		guard.station = i
		guard.cut = false
		guard.radius = 24
		guard.max = roundi((190+area*34+int(area==3)*154)*scale)
		guard.hp = guard.max
		escorts.append(guard)

func announce(run,kind,life):
	run.burst(leader.pos,94,"ffb049",life,"",null,kind,leader.aim)
	run.sparks.back().ace = leader.ace

func engage(run):
	active = true
	lost = 0
	leader.cd = .62
	leader.engaged = true
	leader.dormant = false
	for guard in escorts:
		guard.dormant = false
		guard.cd = .72+guard.station*.27
		guard.orbit = leader.pos.angle_to_point(guard.pos)
	announce(run,"hunt",.65)

# Distant patrols hold their stations during a duel. They defend themselves
# if fired upon or approached, and never suppress a case officer or boss.
func reserve(e,player):
	if not active or e.elite or e.escort>=0 or e.alert>0 or e.pos.distance_squared_to(player)<170*170:
		return false
	return e.kind=="rail" or e.home.distance_squared_to(leader.home)>285*285

func clear_fire(run):
	hazards.clear()
	run.rounds = run.rounds.filter(func(b):return not b.get("hunter",false))
	run.beams = run.beams.filter(func(b):return b.owner.escort<0 and b.owner.ace<0)

func withdraw(run):
	clear_fire(run)
	active = false
	leader.ward = false
	for e in [leader]+escorts:
		Tactics.clear(e)
		e.dormant = true
		e.engaged = false
		e.linked = false
		e.stun = 0.0
		e.rush = 0.0

func complete(run,g):
	clear_fire(run)
	announce(run,"ace",.89)
	Rewards.claim(run,g,leader)
	active = false
	defeated = true
	leader = null
	# Surviving escorts no longer have access to a captain's equipment.
	for guard in escorts:
		guard.escort = -1
		guard.linked = false
	escorts.clear()

func idle(run,e,dt):
	var theta = age*.84+leader.home.x*.03+variant
	var goal = e.home+Vector2(58*sin(theta),34*cos(theta))
	var step = e.pos.move_toward(goal,dt*100)-e.pos
	e.pos = run.map.slide(e.pos,step,e.radius)
	e.aim = Vector2(cos(theta),-.59*sin(theta)).normalized()
	e.tilt = Vector2.DOWN.angle_to(e.aim)/(.31 if e.elite else 1.0)
	e.flash = 0

func approached(run,aim):
	# Leave the central through-lines and the neighbouring gates free.
	var distance = run.pos.distance_to(leader.home)
	if distance>LEASH or not run.map.clear_ray(run.pos,leader.pos):
		return false
	if distance<=(HOLD_RANGE if run.map.inside() else RANGE):
		return true
	if aim==Vector2.ZERO:
		return false
	for e in [leader]+escorts:
		if (run.pos+aim).distance_to(e.pos)<=e.radius+8 and run.pos.distance_to(e.pos)<555 and run.map.clear_ray(run.pos,e.pos):
			return true
	return false

func counter(run,seconds):
	if leader.stun>0:
		return
	if leader.windup>0:
		leader.phase += 1
	Tactics.clear(leader)
	leader.rush = 0
	leader.stun = seconds
	leader.cd = .42
	run.burst(leader.pos,76,"78efe2",.32,"",null,"guard")

func orbit(run,e,dt):
	e.orbit -= dt*.79
	var goal = leader.pos+Vector2.from_angle(e.orbit)*172
	e.pos = run.map.slide(e.pos,e.pos.move_toward(goal,dt*236)-e.pos,e.radius)

func formation(run,e,dt):
	# A free-spinning link needs enough space for a pilot to cut it.
	# Fly out from the corner into the open aisle of the medical ward.
	var center = run.map.paths.get_point_position(run.map.room(e.home))
	var goal = center+Vector2(68+52*sin(e.age*.82),-38+37*cos(e.age*.82))
	e.pos = run.map.slide(e.pos,e.pos.move_toward(goal,dt*146)-e.pos,e.radius)

func links(run,g):
	var shielded = false
	for guard in escorts:
		guard.linked = not guard.cut and guard.hp>0 and guard.pos.distance_to(leader.pos)<302 and run.map.clear_ray(guard.pos,leader.pos)
		if not guard.linked:
			continue
		if run.blink>0:
			var point = Geometry2D.get_closest_point_to_segment(run.pos,guard.pos,leader.pos)
			if run.pos.distance_to(point)<=18:
				guard.cut = true
				guard.linked = false
				run.slip(g)
				run.burst(point,40,"72ffd2",.36,"",null,"guard")
				continue
		shielded = true
	if leader.ward and not shielded and escorts.all(func(e):return e.cut or e.hp<=0):
		counter(run,1.25)
	leader.ward = shielded

func order():
	var slot = leader.phase%4
	if slot>=2 and (leader.enraged or variant==2) and leader.ace in [0,2]:
		slot = 5-slot
	elif slot%2 and (leader.enraged or variant==1) and leader.ace not in [0,2]:
		slot = 4-slot
	return ORDERS[leader.ace][slot]

func arm(run):
	var e = leader
	e.hint = order()
	e.duration = TIMES[e.hint]
	if e.hint=="Rush" and e.phase%4==1:
		e.duration = .44
	e.windup = e.duration
	e.power = (11+run.map.area)*Challenge.DAMAGE[run.level]*(1+.05*mini(10,run.record.cycle))
	e.rays.clear()
	cue += 1
	match e.hint:
		"Rush":
			e.power *= 1.35
			e.rays.append(e.aim)
		"Mines":
			e.power *= 1.48
			Fields.mines(run,self)
		"Wave":
			e.power *= 1.35
			Fields.wave(self)
		"Crosshairs":
			e.power *= 1.4
			Fields.crosshairs(run,self)
		"Guard fan":
			Tactics.fan(e,e.aim,7 if e.enraged else 5,.18)
		"Barrage":
			Tactics.fan(e,e.aim,7 if e.enraged else 5,.21)
		"Broadside":
			for side in [-1,1]:
				Tactics.fan(e,e.aim.rotated(side*.49),5 if e.enraged else 4,.155)
		"Flak ring":
			var count = 15 if e.enraged else 12
			for i in count:
				e.rays.append(e.aim.rotated(i*TAU/count))

func release(run,g):
	var e = leader
	if e.rays.is_empty():
		e.phase += 1
		Tactics.clear(e)
	else:
		run.attack(g,e)
	var delay = .16 if e.ace==0 and e.phase%4==1 else .88 if e.enraged else 1.13
	e.cd = delay*1.18/Challenge.RATE[run.level]

func fight(run,g,dt):
	var e = leader
	e.motion = Vector2.ZERO
	e.flash -= dt
	e.touch -= dt
	e.age += dt
	e.enraged = e.hp<=e.max*.5
	if e.stun>0:
		e.stun = maxf(0,e.stun-dt)
		return
	if e.rush>0:
		var before = e.touch
		run.rush(g,e,dt)
		if run.blink>0 and before<=0 and e.touch>0 and e.pos.distance_to(run.pos)<e.radius+14:
			counter(run,1.05)
		return
	if e.windup>0:
		e.windup -= dt
		if e.windup<=0:
			release(run,g)
		return
	var old = e.pos
	if e.ace==2:
		formation(run,e,dt)
	elif e.pos.distance_to(e.home)>346:
		e.pos = run.map.slide(e.pos,e.pos.direction_to(e.home)*140*dt,e.radius)
	else:
		run.maneuver(e,e.pos.distance_to(run.pos),dt)
	e.motion = (e.pos-old)/dt
	if e.pos!=run.pos:
		e.aim = e.pos.direction_to(run.pos)
	e.tilt = Vector2.DOWN.angle_to(e.aim)/.31
	e.cd -= dt
	if e.cd<=0 and absf(e.pos.y-run.pos.y)<310 and e.pos.distance_to(run.pos)<(325 if order()=="Rush" else 585):
		arm(run)

func tick(run,g,dt,aim):
	if not leader or leader.hp<=0 or not run.enemies.has(leader):
		return
	age += dt
	if not active:
		if not approached(run,aim):
			idle(run,leader,dt)
			for guard in escorts:
				idle(run,guard,dt)
			return
		engage(run)
	var visible = run.map.clear_ray(leader.pos,run.pos)
	lost = 0.0 if visible else lost+dt
	if lost>1.2 or run.pos.distance_to(leader.home)>LEASH:
		withdraw(run)
		return
	for guard in escorts:
		if guard.hp>0:
			run.patrol(g,guard,dt)
	if leader.ace==2:
		links(run,g)
	Fields.tick(run,g,self,dt)
	if visible or leader.windup>0 or leader.rush>0:
		fight(run,g,dt)

func pulse(run):
	if active:
		Fields.defuse(run,self)
