extends RefCounted

# The sea is open water. Each lock has one footprint and one clock shared
# between the threat display and hit tests. Distances refer to pilot center.
static func mark(e,kind,p,radius,duration,lag=0.0):
	var delay = e.duration+lag
	return {"kind":kind,"pos":p,"axis":e.aim,"end":p,"radius":radius,
		"delay":delay,"timer":delay,"duration":duration,"live":false,"hit":false,"power":e.power}

static func geyser(run,fight):
	var e = fight.target
	# The locks stay on the original line even if the pilot turns back.
	for i in 3:
		var lateral = [0,-178,178][i]
		var p = run.pos+e.aim.orthogonal()*lateral
		fight.fields.append(mark(e,"geyser",p,85,.26,.14*i))

static func shear(fight):
	var e = fight.target
	for side in [0,-1,1]:
		var across = e.aim.orthogonal()*side
		var h = mark(e,"cut",e.pos+across*188,34,.23 if side==0 else .94,.37 if side else 0.0)
		h.start = h.pos
		h.finish = e.pos+across*72
		h.end = h.pos+h.axis*725
		fight.fields.append(h)

static func bloom(run,fight):
	var e = fight.target
	var h = mark(e,"fan",e.pos,610,.91)
	# A long-range shot limits its angle. The nearest edge is always
	# reachable by ordinary flight, even on a slow freighter build.
	h.angle = minf(.52,140.0/maxf(1,e.pos.distance_to(run.pos)))
	h.hole = 108
	h.end = h.pos+h.axis*h.radius
	fight.fields.append(h)

static func breaker(run,fight):
	var e = fight.target
	var h = mark(e,"wave",e.pos-e.aim*168,22,1.8)
	h.flank = fight.order=="Backwash"
	h.width = 460
	h.slot = 132 if (fight.crests+run.record.cycle)%2==0 else -132
	h.gap = 82
	h.end = e.pos+e.aim*690
	if h.flank:
		# Cut across the pilot's strafe. This locks once, from the
		# approaching side, with an escape lane toward the dredge.
		h.axis = e.aim.orthogonal()
		if run.speed.dot(h.axis)>0:
			h.axis = -h.axis
		h.pos = run.pos-h.axis*356
		h.end = run.pos+h.axis*356
		h.slot = 132 if (e.pos-run.pos).dot(h.axis.orthogonal())>0 else -132
	else:
		fight.crests += 1
	h.start = h.pos
	h.last = run.pos
	fight.fields.append(h)

static func touches(pos,h):
	var delta = pos-h.pos
	match h.kind:
		"geyser":
			return delta.length_squared()<=h.radius*h.radius
		"fan":
			return delta.length_squared()>=h.hole*h.hole and delta.length_squared()<=h.radius*h.radius and absf(h.axis.angle_to(delta))<=h.angle
		"cut":
			var depth = delta.dot(h.axis)
			return depth>=0 and depth<=h.pos.distance_to(h.end) and absf(h.axis.cross(delta))<=h.radius
		"wave":
			var across = delta.dot(h.axis.orthogonal())
			return absf(delta.dot(h.axis))<=h.radius and absf(across)<=h.width and absf(across-h.slot)>h.gap
	return false

static func wave(run,g,fight,h,f):
	# Swept encounter between the moving crest and the ship. A boost can
	# otherwise jump completely over a thin wave on a long simulation tick.
	var before = h.last-h.pos
	h.pos = h.start.lerp(h.end,f)
	h.last = run.pos
	var delta = run.pos-h.pos
	var a = before.dot(h.axis)
	var b = delta.dot(h.axis)
	if h.hit or minf(a,b)>h.radius or maxf(a,b)<-h.radius:
		return
	var t = clampf(a/(a-b),0,1) if a!=b else 1.0
	var across = before.lerp(delta,t).dot(h.axis.orthogonal())
	if absf(across)>h.width:
		return
	if absf(across-h.slot)<=h.gap:
		# Brushing along the friendly edge does not count as crossing it.
		if a*b<=0:
			fight.counter(run,1.52)
		return
	h.hit = true
	if run.blink>0:
		run.slip(g)
		fight.counter(run,1.52)
	else:
		run.hurt(g,h.power,h.axis)

static func tick(run,g,fight,dt):
	for i in range(fight.fields.size()-1,-1,-1):
		var h = fight.fields[i]
		h.timer -= dt
		if h.timer<=0 and not h.live:
			h.live = true
			h.timer += h.duration
			fight.impacts += 1
			fight.last_impact = h.kind
		if not h.live:
			if h.kind=="wave":
				h.last = run.pos
			continue
		var f = 1-clampf(h.timer/h.duration,0,1)
		if h.kind=="wave":
			wave(run,g,fight,h,f)
			if fight.exposed>0:
				return
		else:
			if h.kind=="cut":
				h.pos = h.start.lerp(h.finish,f)
				h.end = h.pos+h.axis*725
			if not h.hit and touches(run.pos,h):
				h.hit = true
				run.slip(g)
				run.hurt(g,h.power,run.pos-h.pos if h.kind=="geyser" else h.axis)
		if h.timer<=0:
			fight.fields.remove_at(i)
