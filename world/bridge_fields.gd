extends RefCounted

const Deck = preload("res://world/rogue_environment.gd")
const REACH = 740.0
const ECHO_INTERVAL = .45

# Every shape has one lock point and one clock, shared with the display.
static func mark(kind,p,axis,radius,delay,duration,power):
	return {"kind":kind,"pos":p,"end":p,"axis":axis,"radius":radius,"delay":delay,
		"timer":delay,"duration":duration,"power":power,"live":false,"hit":false}

static func tip(map,h):
	return Deck.beam_end(map,{"pos":h.pos,"aim":h.axis,"reach":REACH})

static func strip(run,scene,kind,dir,width,lag):
	var e = scene.boss
	var h = mark(kind,e.pos,dir,width,e.duration+lag,.21,e.power)
	h.end = tip(run.map,h)
	scene.fields.append(h)

static func press(run,scene):
	var e = scene.boss
	strip(run,scene,"press",e.aim,71,0)
	if e.enraged:
		# The return stroke closes one flank. The other remains a clear exit.
		var side = 1 if (e.phase+run.record.cycle)%2 else -1
		strip(run,scene,"press",e.aim.rotated(side*.68),55,.41)

static func serum(run,scene):
	var e = scene.boss
	# Present a reachable interception. Try the pilot's left and right,
	# then angle into the aisle if a bulkhead blocks both supply routes.
	var best = 0.0
	var origin = run.pos
	for angle in [PI*.5,PI*.33,PI*.17,0.0]:
		for side in [1,-1]:
			var axis = (-e.aim).rotated(angle*side)
			for n in [161,119,78]:
				var p = run.pos+axis*n
				if not run.map.passable(p,24) or not run.map.clear_ray(p,e.pos,18) or not run.map.clear_ray(p,run.pos,20):
					continue
				if e.pos.distance_to(p)>best:
					origin = p
					best = e.pos.distance_to(p)
				break
		if best>0:
			break
	var h = mark("serum",origin,origin.direction_to(e.pos),45,e.duration,.0,0)
	h.start = origin
	h.end = e.pos
	scene.fields.append(h)

static func scalpel(run,scene):
	var e = scene.boss
	strip(run,scene,"scalpel",e.aim,39,0)
	for side in [-1,1]:
		strip(run,scene,"scalpel",e.aim.rotated(side*.53),29,.39)

static func imprint(run,scene):
	var e = scene.boss
	var echo = scene.order=="Echo"
	# Ives contaminates a patch of the deck long enough to make pilots
	# choose a fresh line instead of looping back across their own wake.
	var h = mark("echo" if echo else "pool",run.pos,e.aim,82 if echo else 103,
		e.duration,.19 if echo else 1.49,e.power)
	scene.fields.append(h)
	scene.next = ECHO_INTERVAL if echo else .64

static func sweep(run,scene):
	var e = scene.boss
	var side = 1 if (run.record.cycle%2==0)!=e.enraged else -1
	# Narrow the angle at long range so the nearest flank is always within
	# normal flight distance. The white-hot emitter itself has a safe eye.
	var half = minf(.69,116.0/maxf(1,e.pos.distance_to(run.pos)))
	var dir = e.aim.rotated(-side*half)
	var h = mark("sweep",e.pos,dir,23,e.duration,1.0,e.power)
	h.first = dir
	h.turn = side*half*2
	h.hole = 100
	h.reach = REACH
	h.end = tip(run.map,h)
	scene.fields.append(h)
	if e.enraged:
		var other = h.duplicate()
		other.first = -dir
		other.axis = -dir
		other.end = tip(run.map,other)
		scene.fields.append(other)

static func touches(run,h):
	var delta = run.pos-h.pos
	if h.kind in ["echo","pool","serum"]:
		return delta.length_squared()<=h.radius*h.radius and run.map.clear_ray(h.pos,run.pos)
	if h.kind=="sweep" and delta.length_squared()<h.hole*h.hole:
		return false
	var along = delta.dot(h.axis)
	return along>=0 and along<=h.pos.distance_to(h.end) and absf(delta.cross(h.axis))<=h.radius and run.map.clear_ray(h.pos,run.pos)

static func capture(run,scene):
	var gain = minf(24,run.stats[4]-run.shield)
	run.shield += gain
	run.burst(run.pos,48,"6dffce",.64,"+%d"%ceili(gain) if gain>0 else "",null,"serum")
	scene.counter(run,1.28)

static func tick(run,g,scene,dt):
	if scene.remaining>0:
		scene.next -= dt
		if scene.next<=0:
			if run.map.clear_ray(scene.boss.pos,run.pos):
				imprint(run,scene)
				scene.remaining -= 1
			else:
				scene.remaining = 0
	for i in range(scene.fields.size()-1,-1,-1):
		var h = scene.fields[i]
		h.timer -= dt
		if h.kind=="serum":
			h.pos = h.start.lerp(h.end,1-clampf(h.timer/h.delay,0,1))
			if touches(run,h):
				capture(run,scene)
				return
			if h.timer<=0:
				scene.fields.remove_at(i)
			continue
		if h.timer<=0:
			if h.live:
				scene.fields.remove_at(i)
				continue
			h.live = true
			h.timer = h.duration
			scene.impacts += 1
			scene.last_impact = h.kind
		if not h.live:
			continue
		if h.kind=="sweep":
			h.axis = h.first.rotated(h.turn*(1-h.timer/h.duration))
			h.end = tip(run.map,h)
		if h.hit:
			continue
		var contact = touches(run,h)
		if h.kind=="echo" and h.pos.distance_to(scene.boss.pos)<=h.radius and (not contact or run.blink>0):
			if contact:
				run.slip(g)
			scene.counter(run,1.22)
			return
		if contact:
			h.hit = true
			run.slip(g)
			run.hurt(g,h.power,h.axis if h.kind not in ["echo","pool"] else run.pos-h.pos)
