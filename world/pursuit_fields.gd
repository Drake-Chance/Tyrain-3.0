extends RefCounted

const Deck = preload("res://world/rogue_environment.gd")
const RING_START = 56.0
const RING_END = 570.0

# Capture the geometry once on lock. The renderer consumes this same data.
static func field(kind,point,axis,delay,duration,power):
	return {"kind":kind,"pos":point,"axis":axis,"delay":delay,"timer":delay,
		"duration":duration,"live":false,"power":power,"hit":false}

static func mines(run,squad):
	var e = squad.leader
	var spread = e.aim.orthogonal().rotated(.24*squad.variant)
	var count = (5 if squad.variant else 4) if e.enraged else 3
	for i in count:
		var p = run.pos
		if i>0:
			p += spread.rotated((i-1)*TAU/(count-1))*148
		if not run.map.passable(p,9) or not run.map.clear_ray(e.pos,p):
			continue
		var h = field("mine",p,e.aim,e.duration+i*.08,.22,e.power)
		h.radius = 86
		squad.hazards.append(h)

static func wave(squad):
	var e = squad.leader
	var side = 1 if (e.phase+squad.variant)%3 else -1
	var notch = e.aim.rotated(side*(.83+.13*squad.variant))
	var h = field("ring",e.pos,notch,e.duration,1.65,e.power)
	h.radius = RING_START
	h.band = 16
	h.gap = .32 if e.enraged else .41
	squad.hazards.append(h)

static func crosshairs(run,squad):
	var e = squad.leader
	var count = 3 if e.enraged else 2
	var turn = (e.phase+squad.variant)*PI/4
	for i in count:
		var axis = Vector2.RIGHT.rotated(turn+i*PI/count)
		var h = field("cross",run.pos,axis,e.duration+.18*i,.22,e.power)
		h.a = Deck.beam_end(run.map,{"pos":run.pos,"aim":axis,"reach":670.0})
		h.b = Deck.beam_end(run.map,{"pos":run.pos,"aim":-axis,"reach":670.0})
		h.band = 18
		squad.hazards.append(h)

static func touches(run,h):
	match h.kind:
		"cross":
			var p = Geometry2D.get_closest_point_to_segment(run.pos,h.a,h.b)
			return run.pos.distance_to(p)<h.band and run.map.clear_ray(h.pos,run.pos)
		"mine":
			return run.pos.distance_to(h.pos)<=h.radius and run.map.clear_ray(h.pos,run.pos)
		"ring":
			# A boost and the moving rim can cross in one simulation tick.
			var delta = run.pos-h.pos
			var distance = delta.length()-h.radius
			var crossed = h.has("last") and distance*h.last<0
			h.last = distance
			return (crossed or absf(distance)<=h.band) and absf(h.axis.angle_to(delta))>h.gap
	return false

static func tick(run,g,squad,dt):
	for i in range(squad.hazards.size()-1,-1,-1):
		var h = squad.hazards[i]
		h.timer -= dt
		if h.timer<=0:
			if h.live:
				squad.hazards.remove_at(i)
				continue
			h.live = true
			h.timer = h.duration
		if not h.live:
			continue
		if h.kind=="ring":
			h.radius = lerpf(RING_END,RING_START,h.timer/h.duration)
		if h.hit or not touches(run,h):
			continue
		h.hit = true
		if run.blink>0:
			run.slip(g)
			if h.kind!="mine":
				squad.counter(run,1.05)
				squad.hazards.clear()
				return
		else:
			run.hurt(g,h.power,h.axis if h.kind=="cross" else run.pos-h.pos)

static func defuse(run,squad):
	var before = squad.hazards.size()
	for i in range(before-1,-1,-1):
		var h = squad.hazards[i]
		if h.kind=="mine" and not h.live and run.pos.distance_to(h.pos)<=440 and run.map.clear_ray(run.pos,h.pos):
			run.burst(h.pos,28,"8dfada",.27,"",null,"guard")
			squad.hazards.remove_at(i)
	if before>squad.hazards.size():
		squad.counter(run,1.25)
