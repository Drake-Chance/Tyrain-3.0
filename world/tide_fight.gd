extends RefCounted

const Tide = preload("res://world/tide.gd")
const Challenge = preload("res://world/difficulty.gd")
const Tactics = preload("res://world/rogue_tactics.gd")
const Fields = preload("res://world/tide_fields.gd")
const SPRAY_RANGE = 640.0
const GUNS = [
	[Vector2(-246,-166),Vector2(198,213)],
	[Vector2(-211,172),Vector2(241,-133)],
	[Vector2(-240,-125),Vector2(224,154)]
]
const PATROLS = [Vector2(-2400,-1160),Vector2(-453,-60),Vector2(1540,815)]
const SIGNATURE = ["Geyser","Shear","Bloom"]
const TIMES = {"Geyser":1.0,"Shear":1.1,"Bloom":1.2,"Breaker":1.15,"Backwash":1.15}
const FORCE = {"Geyser":30,"Shear":33,"Bloom":36,"Breaker":51,"Backwash":43}
const TIPS = {
	"Geyser":"Leave the marked row or Pulse",
	"Shear":"Dodge, then return to center",
	"Bloom":"Cut inside the fan or Pulse",
	"Breaker":"Cross the gap or dash through",
	"Backwash":"Turn into the second gap",
	"Rush":"Sidestep the ram"
}
const PUMPS = [
	["Geyser","Flak ring","Guard fan","Geyser","Broadside"],
	["Shear","Broadside","Guard fan","Shear","Crossfire"],
	["Bloom","Crossfire","Guard fan","Bloom","Barrage"]
]
const DREDGE = [
	["Breaker","Guard fan","Lift","Broadside","Breaker","Barrage"],
	["Breaker","Rush","Lift","Crossfire","Breaker","Barrage","Lift","Flak ring"]
]
var active = false
var screen = false
var index = -1
var target
var stage = 1
var power = -1
var cue = 0
var order = ""
var tip = ""
var counters = 0
var impacts = 0
var last_impact = ""
var exposed = 0.0
var _shutdown = false
var unpowered:
	get: return _shutdown and exposed>0
var fields = []
var crests = 0
var won = false
var wreck = Tide.DREDGE
var salvage
var sites = [null,null,null,null]
var escorts = []

static func battery_pos(i,j):
	return Tide.SITES[i]+GUNS[i][j]

static func battery_id(i,j):
	return "6/gun/%d.%d"%[i,j]

static func reinforce(run,e,hp):
	var scale = Challenge.HULL[run.level]/1.24*(1+.16*mini(10,run.record.cycle))
	e.max = roundi(hp*scale)
	e.hp = e.max

func deploy(run):
	# All persistent IDs live in the warrant's normal taken set. A pilot
	# who returns after an extraction gets exactly the surviving defenses.
	won = Tide.won(run.record)
	for i in 4:
		var e = run.spawn(Tide.id(i),Tide.position(i),3)
		sites[i] = e
		if e:
			e.tide = i
			e.title = Tide.name_of(i)
			e.radius = 102 if i==3 else 74
			e.elite = true
			e.aim = Vector2.LEFT
			reinforce(run,e,14000 if i==3 else 4700)
		if i==3:
			continue
		for j in 2:
			var gun = run.spawn(battery_id(i,j),battery_pos(i,j),1)
			if gun:
				gun.tide = 4
				gun.plant = i
				gun.radius = 29
				gun.dormant = e==null
				gun.aim = Tide.position(i).direction_to(gun.pos)
				gun.cd = .68 if j==0 else 1.43
				reinforce(run,gun,575)
	for side in [-1,1]:
		var p = Tide.DREDGE+Vector2(-255,201*side)
		var guard = run.spawn("6/watch/%d"%side,p,0 if side==1 else 1)
		if guard:
			escorts.append(guard)
	for i in PATROLS.size():
		for j in 2:
			var p = PATROLS[i]+Vector2(102,67)*(1 if j else -1)
			var kind = (i+j+run.record.cycle)%3
			run.spawn("6/coast/%d.%d"%[i,j],p,kind)
	refresh_power(run)

func refresh_power(run):
	var sealed = not Tide.open(run.record)
	var ship = sites[3]
	power = -1
	if ship:
		ship.locked = sealed
		ship.dormant = sealed
		if not sealed:
			for i in 3:
				if sites[i]:
					power = i
	for guard in escorts:
		guard.dormant = sealed

func engage(_run,e):
	if active or not e or e.dormant or e.hp<=0:
		return
	index = e.tide
	target = e
	stage = 2 if e.enraged else 1
	active = true
	e.engaged = true
	e.cd = .31

func clear_order():
	screen = false
	_shutdown = false
	fields.clear()
	order = ""
	tip = ""
	Tactics.clear(target)
	target.rush = 0

static func disarm(run,e):
	run.rounds = run.rounds.filter(func(b):return b.get("coast","")!=e.id)

func cease(run):
	clear_order()
	disarm(run,target)

func withdraw(run):
	cease(run)
	target.engaged = false
	target.stun = 0
	exposed = 0
	index = -1
	target = null
	active = false

func complete(run,g,e):
	if is_same(target,e):
		withdraw(run)
	sites[e.tide] = null
	refresh_power(run)
	run.burst(e.pos,e.radius*1.72,"ff9845",.97,"",null,"tide",e.aim)
	run.sparks.back().ace = e.tide
	g.sfx("rupture",720+e.pos.x-run.pos.x)
	if e.tide==3:
		won = true
		wreck = e.pos
		salvage = Tide.reward(run,g)
		return
	# Pilot choice: take out each emplacement for its own salvage, or
	# race the guns to bring down their station and cut power to both.
	for gun in run.enemies:
		if gun.tide==4 and gun.plant==e.tide and gun.hp>0:
			Tactics.clear(gun)
			gun.engaged = false
			gun.dormant = true
			disarm(run,gun)
			run.burst(gun.pos,38,"74adcc",.28,"",null,"breach",gun.aim)
	run.gear.scrap += 45
	var part = run.gear.roll(run.gear.priority_slot,2)
	part.level = mini(10,run.record.parts_level()+1)
	run.loot(g,part,e.pos,run.Salvage.OFFICER)
	run.burst(e.pos+Vector2(0,46),6,"ffd28c",1.2,"+45",null,"bounty")

func expose(run,seconds):
	clear_order()
	target.stun = seconds
	exposed = seconds
	target.cd = .41
	run.burst(target.pos,target.radius*1.45,"8bffda",.53,"",null,"breach",target.aim)

func counter(run,seconds):
	if target.windup>0:
		target.phase += 1
	counters += 1
	expose(run,seconds)

func pulse(run):
	if active and target.windup>0 and order in SIGNATURE and run.pos.distance_to(target.pos)<=360:
		counter(run,1.25)

func select_order(dist):
	if index!=3:
		var queue = PUMPS[index]
		return queue[target.phase%queue.size()]
	var queue = DREDGE[stage-1]
	var action = queue[target.phase%queue.size()]
	if action=="Lift":
		# A remaining pump lends its signature attack to Dredge Nine.
		# Shutting all three down instead gives a visible cooling window.
		return SIGNATURE[power] if power!=-1 else ""
	if action=="Rush" and (dist>325 or target.pos.distance_to(target.home)>250):
		return "Guard fan"
	return action

func arm(run,action=""):
	var e = target
	if e.pos!=run.pos:
		e.aim = e.pos.direction_to(run.pos)
	if not action:
		action = select_order(e.pos.distance_to(run.pos))
		if not action:
			e.phase += 1
			expose(run,2.05)
			_shutdown = true
			tip = "Pumps offline    /    Hull exposed"
			return
	order = action
	tip = TIPS.get(action,"")
	screen = index==3 and TIMES.has(action)
	cue += 1
	var pressure = Challenge.DAMAGE[run.level]*(1+.055*mini(10,run.record.cycle))
	if not TIMES.has(action):
		Tactics.arm(e,(19 if index==3 else 15)*pressure,action)
		if action=="Rush":
			e.duration = .83
			e.windup = e.duration
			e.power *= 1.5
		return
	e.hint = action
	e.duration = TIMES[action]
	e.windup = e.duration
	e.power = FORCE[action]*pressure
	match action:
		"Geyser": Fields.geyser(run,self)
		"Shear": Fields.shear(self)
		"Bloom": Fields.bloom(run,self)
		"Breaker","Backwash": Fields.breaker(run,self)

func release(run,g):
	var e = target
	screen = false
	if TIMES.has(order):
		if order!="Backwash":
			e.phase += 1
		Tactics.clear(e)
	else:
		run.attack(g,e)
	var pause = (1.06 if index!=3 else .82 if stage==1 else .63)
	e.cd = pause*1.18/Challenge.RATE[run.level]

static func age(e,dt):
	e.flash -= dt
	e.touch -= dt
	e.alert -= dt
	e.age += dt
	e.motion = Vector2.ZERO

static func track(e,p,dt):
	if e.pos==p:
		return
	var aim = e.pos.direction_to(p)
	var angle = e.aim.angle_to(aim)
	var step = dt*(10.8 if e.tide==4 else 7.3)
	if e.cd<=dt or absf(angle)<=step:
		e.aim = aim
	else:
		# Give a fast crossing enough turn rate to reach the same bearing
		# and the same windup tick as a target already on the bow.
		step = maxf(step,absf(angle)*dt/e.cd)
		e.aim = e.aim.rotated(signf(angle)*step)

static func battery(run,g,e,dt):
	age(e,dt)
	if e.dormant:
		return
	var dist = e.pos.distance_to(run.pos)
	if dist>565 and (e.alert<=0 or dist>780):
		if e.engaged:
			e.engaged = false
			Tactics.clear(e)
			e.cd = .58
		return
	e.engaged = true
	if e.windup>0:
		e.windup -= dt
		if e.windup<=0:
			run.attack(g,e)
			e.cd = 2.1*1.18/Challenge.RATE[run.level]
		return
	track(e,run.pos,dt)
	e.cd -= dt
	if e.cd<=0:
		var power = 12*Challenge.DAMAGE[run.level]*(1+.055*mini(10,run.record.cycle))
		Tactics.arm(e,power,"Guard fan")
		e.duration = .56
		e.windup = e.duration

func tick(run,g,dt):
	for e in sites:
		if not e or e.hp<=0:
			continue
		age(e,dt)
		if e.dormant:
			continue
		if not e.engaged and e.pos!=e.home:
			e.pos = e.pos.move_toward(e.home,dt*100)
		if not active and e.home.distance_to(run.pos)<=860 and (e.alert>0 or e.pos.distance_to(run.pos)<=640):
			engage(run,e)
	if not active or target.hp<=0:
		return
	var e = target
	if run.pos.distance_to(e.home)>860:
		withdraw(run)
		return
	if e.stun>0:
		exposed = maxf(0,e.stun-dt)
		e.stun = exposed
		return
	if index==3 and stage==1 and e.hp<=e.max*.5:
		cease(run)
		stage = 2
		run.phase_change(g,e)
	if e.rush>0:
		run.rush(g,e,dt)
		return
	if fields:
		Fields.tick(run,g,self,dt)
		if exposed>0:
			return
	if e.windup>0:
		e.windup -= dt
		if e.windup<=0:
			release(run,g)
		return
	if fields:
		return
	tip = ""
	var dist = run.pos.distance_to(e.pos)
	if index==3:
		var old = e.pos
		if e.pos.distance_to(e.home)>245:
			e.pos = e.pos.move_toward(e.home,dt*108)
		else:
			run.maneuver(e,dist,dt)
		e.motion = (e.pos-old)/dt
	track(e,run.pos,dt)
	e.cd -= dt
	if e.cd<=0 and (dist<=640 or e.alert>0):
		# Crossing the first opening vents the drive. Only a missed
		# opening in overdrive allows a second wave from the flank.
		if dist>640:
			arm(run,"Barrage")
		elif index==3 and stage==2 and order=="Breaker":
			arm(run,"Backwash")
		else:
			arm(run)
