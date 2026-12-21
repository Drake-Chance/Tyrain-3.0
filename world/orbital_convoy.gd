extends RefCounted

const Freight = preload("res://world/freight.gd")
const Difficulty = preload("res://world/difficulty.gd")
const Tactics = preload("res://world/rogue_tactics.gd")
const REAR = 1.13
const INNER = 48.0
const OUTER = 425.0
const RELEASE = 640.0
const BOARD_TIME = 1.6
const WAKE_TIME = .90
const WAKE_RADIUS = 40.0
const PATROL = 0
const CHASE = 1
const BOARD = 2
const CLAIMED = 3

var hauler
var escorts = []
var active = false
var claimed = false
var stage = PATROL
var cue = 0
var order = ""
var tip = ""
var range = 225.0
var tether = 144.0
var progress = 0.0
var exposed = false
var tracked = false
var distance = INF
var wake
var salvage

var hard = false
var armed = false
var left = Vector2.ZERO
var right = Vector2.ZERO
var bend = 0.0
var span = 0.0
var lap = 0.0
var travel = 0.0
var drive_hp = 0
var disabled = 0
var coast = 0.0
var wake_cd = 0.0
var grace = 0.0

# Two straights joined by semicircles. Arc length is world distance, so
# ships enter each bend without a speed discontinuity or a sharp turn.
func sample(s):
	var u = left.direction_to(right)
	var normal = u.orthogonal()
	var arc = PI*bend
	s = fposmod(s,lap)
	if s<span:
		return [left+normal*bend+u*s,u]
	s -= span
	if s<arc:
		return [right+normal.rotated(s/bend)*bend,u.rotated(s/bend)]
	s -= arc
	if s<span:
		return [right-normal*bend-u*s,-u]
	s -= span
	return [left-normal.rotated(s/bend)*bend,-u.rotated(s/bend)]

func deploy(run):
	var area = run.map.area
	if hauler or area not in [Freight.DRIFT,Freight.REACH]:
		return
	claimed = run.record.taken.has(Freight.id(area))
	if claimed:
		stage = CLAIMED
		return
	if not Freight.available(run.record,area):
		return
	hard = area==Freight.REACH
	armed = hard or run.level>=2 or run.record.cycle>0
	left = Vector2(-790,-630) if hard else Vector2(-1280,626)
	right = Vector2(-145,-640) if hard else Vector2(-1000,706)
	bend = 180.0 if hard else 135.0
	span = left.distance_to(right)
	lap = 2*span+TAU*bend
	travel = fposmod(span*.6+run.record.cycle*357,lap)
	var p = sample(travel)
	var scale = Difficulty.HULL[run.level]/1.24*(1+.16*mini(10,run.record.cycle))
	drive_hp = roundi((2940 if hard else 1680)*scale)
	hauler = run.spawn(Freight.id(area),p[0],3)
	hauler.freight = true
	hauler.title = Freight.name_of(area)
	hauler.radius = 62
	hauler.aim = p[1]
	hauler.dormant = true
	hauler.drives = [1.0,1.0]
	hauler.max = drive_hp*2
	hauler.hp = hauler.max
	for i in 2:
		var kind = [1,3][i] if hard else i
		var e = run.spawn("%s/%d"%[hauler.id,i],station(i),kind)
		if not e:
			continue
		e.guard_ship = true
		e.dormant = true
		e.station = i
		e.radius = 24
		e.aim = hauler.aim
		e.max = roundi((415 if hard else 215)*scale)
		e.hp = e.max
		escorts.append(e)
	distance = run.pos.distance_to(hauler.pos)

func station(index):
	return hauler.pos+hauler.aim*28+hauler.aim.orthogonal()*(89 if index else -89)

func reserve(e,player):
	if not active or e.elite or e.freight or e.guard_ship or e.escort>=0:
		return false
	# Leave the cargo and its actual escort visible. The patrol can still
	# return direct fire, but will not fly into the boarding circle.
	var d = e.pos.distance_squared_to(hauler.pos)
	return d<156*156 or (e.alert<=0 and (d<215*215 or e.pos.distance_squared_to(player)>170*170))

func give_way(run,e,dt):
	var center = hauler.pos+hauler.motion*.27
	var spacing = 224+e.radius
	if e.pos.distance_to(center)>spacing and e.home.distance_to(center)>spacing:
		return false
	var away = center.direction_to(e.pos)
	# At the flight boundary peel sideways rather than bunch at the edge.
	var edge = run.map.bounds.grow(-e.radius-2)
	var y = clampf(center.y+away.y*spacing,edge.position.y,edge.end.y)-center.y
	var x = sqrt(maxf(0,spacing*spacing-y*y))*(-1 if away.x<0 else 1)
	var point = center+Vector2(x,y)
	var old = e.pos
	e.pos = old.move_toward(point,dt*280)
	e.motion = (e.pos-old)/dt
	if e.motion.length_squared()>49:
		e.aim = e.motion.normalized()
		e.tilt = Vector2.DOWN.angle_to(e.aim)
	return true

func signal_event(name):
	order = name
	cue += 1

static func in_cone(p,e):
	var delta = p-e.pos
	var r = delta.length_squared()
	return r>=INNER*INNER and r<=OUTER*OUTER and absf((-e.aim).angle_to(delta))<=REAR

func engage(run):
	active = true
	stage = BOARD if disabled==2 else CHASE
	hauler.dormant = stage==BOARD
	hauler.engaged = stage==CHASE
	for e in escorts:
		e.engaged = true
		e.dormant = false
		e.cd = .91+e.station*.46
	wake_cd = 1.75 if hard else 2.15
	signal_event("Board" if stage==BOARD else "Intercept")
	run.burst(hauler.pos,84,"ffc055",.66,"",null,"convoy",hauler.aim)

func cease(run):
	active = false
	exposed = false
	tip = ""
	wake = null
	hauler.dormant = true
	hauler.engaged = false
	for e in escorts:
		Tactics.clear(e)
		e.engaged = false
		e.dormant = true
	run.rounds = run.rounds.filter(func(b):return not b.get("convoy",false))

func withdraw(run):
	cease(run)
	stage = PATROL
	progress = 0.0
	signal_event("Break")

func claim(run,g):
	if claimed or stage!=BOARD or run.hull<=0 or run.record.taken.has(hauler.id):
		return
	cease(run)
	claimed = true
	stage = CLAIMED
	tracked = false
	run.record.taken[hauler.id] = true
	run.enemies.erase(hauler)
	for e in escorts:
		run.burst(e.pos,42,"d8e8ff",.29,"",null,"dash",run.pos.direction_to(e.pos))
		run.enemies.erase(e)
	escorts.clear()
	run.target = null
	run.burst(hauler.pos,112,"65fee1",.84,"",null,"freight",hauler.aim)
	salvage = Freight.reward(run,g,hauler.pos)
	if run.map.check_descent():
		run.tell("New descent    /    Saltglass    /    Northeast of the Rift")
	signal_event("Claim")
	run.save_reward(g)

func board(run,g,dt):
	if stage!=BOARD or run.hull<=0:
		return
	if distance<=tether:
		grace = .45
		progress = minf(1,progress+dt/BOARD_TIME)
		if progress>=.99999:
			progress = 1.0
			claim(run,g)
	else:
		grace -= dt
		if grace<=0:
			progress = maxf(0,progress-dt*.45)

func damage(run,amount):
	if not exposed or stage!=CHASE:
		return 0
	# One impact can disable one drive. Excess damage never spills through
	# the cargo deck or kills the freighter before boarding.
	var index = disabled
	var hp = roundi(hauler.drives[index]*drive_hp)
	var dealt = mini(hp,maxi(1,roundi(amount)))
	hp -= dealt
	hauler.hp = maxi(1,hauler.hp-dealt)
	hauler.drives[index] = hp/float(drive_hp)
	hauler.flash = .07
	if hp==0:
		var socket = Vector2(36 if index else -36,-53).rotated(Vector2.DOWN.angle_to(hauler.aim))
		run.burst(hauler.pos+socket,65,"ff9a53",.49,"",null,"drive",hauler.aim)
		disabled += 1
		wake = null
		wake_cd = 1.45 if hard else 1.85
		coast = .55
		if disabled==2:
			stage = BOARD
			hauler.motion = Vector2.ZERO
			hauler.dormant = true
			hauler.engaged = false
			exposed = false
			signal_event("Board")
		else:
			signal_event("Drive")
	return dealt

func speed():
	var pace = (208 if hard else 173) if active else (126 if hard else 105)
	if disabled==1:
		pace *= .64
	return pace*(.25 if coast>0 else 1.0)

func navigate(dt):
	var e = hauler
	e.flash -= dt
	e.age += dt
	coast = maxf(0,coast-dt)
	if disabled==2:
		return
	travel = fposmod(travel+speed()*dt,lap)
	var p = sample(travel)
	e.motion = (p[0]-e.pos)/dt
	e.pos = p[0]
	e.aim = p[1]
	e.tilt = Vector2.DOWN.angle_to(e.aim)

func escort(run,g,e,dt):
	e.age += dt
	e.flash -= dt
	e.motion = Vector2.ZERO
	if e.windup>0:
		e.windup -= dt
		if e.windup<=0:
			run.attack(g,e)
		return
	var next = e.pos.move_toward(station(e.station),dt*425)
	e.motion = (next-e.pos)/dt
	e.pos = next
	e.aim = e.pos.direction_to(run.pos) if active and run.pos!=e.pos else hauler.aim
	e.tilt = Vector2.DOWN.angle_to(e.aim)
	if active:
		e.cd -= dt
		if e.cd<=0 and e.pos.distance_to(run.pos)<560 and absf(run.pos.y-e.pos.y)<302:
			run.charge_attack(g,e)

func prime(run):
	# Predict the exit bearing once, including a turn through the hairpin.
	# The marked area never follows the pilot. Breaking a drive cancels it.
	var future = sample(travel+speed()*WAKE_TIME)
	var a = future[0]
	var axis = -future[1]
	var length = OUTER
	var bounds = run.map.bounds.grow(-WAKE_RADIUS)
	for i in 2:
		if axis[i]>0:
			length = minf(length,(bounds.end[i]-a[i])/axis[i])
		elif axis[i]<0:
			length = minf(length,(bounds.position[i]-a[i])/axis[i])
	wake = {"pos":a,"end":a+axis*length,"axis":axis,"radius":WAKE_RADIUS,
		"timer":WAKE_TIME,"delay":WAKE_TIME,"duration":.20,"live":false,"hit":false}
	signal_event("Wake")

func discharge(run,g,dt):
	if not wake:
		wake_cd -= dt
		if wake_cd<=0 and exposed:
			prime(run)
		return
	wake.timer -= dt
	if wake.timer<=0:
		if wake.live:
			wake = null
			wake_cd = 2.55 if hard else 3.1
			return
		wake.live = true
		wake.timer = wake.duration
	if wake.live and not wake.hit:
		var delta = run.pos-wake.pos
		var along = delta.dot(wake.axis)
		if along>=0 and along<=wake.pos.distance_to(wake.end) and absf(delta.cross(wake.axis))<=wake.radius:
			wake.hit = true
			# The answering rail shot can disable a drive and cancel the wake.
			var axis = wake.axis
			run.slip(g)
			run.hurt(g,(29 if hard else 18)*Difficulty.DAMAGE[run.level],axis)

func approach(run,aim):
	if run.safe_entry or run.pursuit.active:
		return false
	if distance<=range or (tracked and distance<=390):
		return true
	if aim==Vector2.ZERO or distance>555:
		return false
	for e in [hauler]+escorts:
		if (run.pos+aim).distance_to(e.pos)<=e.radius+18:
			return true
	return false

func tick(run,g,dt,aim):
	if not hauler or claimed or not run.enemies.has(hauler):
		return
	navigate(dt)
	distance = run.pos.distance_to(hauler.pos)
	if active:
		if distance>RELEASE or run.pursuit.active:
			withdraw(run)
	elif approach(run,aim):
		engage(run)
	exposed = stage==CHASE and in_cone(run.pos,hauler)
	for e in escorts:
		if e.hp>0:
			escort(run,g,e,dt)
	if armed and stage==CHASE:
		discharge(run,g,dt)
	if stage==BOARD:
		tip = "Hold alongside to transfer" if distance<=tether else "Close in to board"
	elif stage==CHASE:
		if wake:
			tip = "Evade the marked wake"
		elif exposed:
			tip = "Fire on the exposed drive"
		else:
			tip = "Get behind the freighter"
