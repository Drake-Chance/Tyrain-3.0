extends "res://world/set_powers.gd"

# The gate effects use screen coordinates. A deck has bulkheads, so lock the
# sweep to the firing direction and require line of sight for every strike.
const Deck = preload("res://world/rogue_environment.gd")
var zone = -1
var axis = Vector2.UP

func release(run):
	if kind < 0:
		return
	end()
	zone = run.map.area
	origin = run.pos
	axis = run.face
	power = run.stats[0]
	if kind in [FIRE, ROOT]:
		var nearby = []
		var list = run.enemies + run.scenery if kind == FIRE else run.enemies
		for e in list:
			if e.hp <= 0 or e.get("dormant", false) or e.kind in ["med", "cell"]:
				continue
			if origin.distance_squared_to(e.pos) < 740*740 and run.map.clear_ray(origin, e.pos):
				nearby.append(e)
		if nearby.is_empty():
			return
		nearby.sort_custom(func(a,b): return origin.distance_squared_to(a.pos) < origin.distance_squared_to(b.pos))
		if kind == FIRE:
			for i in 3:
				var e = nearby[i%nearby.size()]
				targets.append({"lock":e, "point":e.pos})
		else:
			targets = nearby.slice(0, 3)
	calls += 1
	running = true
	run.burst(origin - Vector2(0, 84), 20, COLORS[kind], .76, NAMES[kind])

func advance(run, dt, g):
	if not running:
		return
	var was = age
	age += dt
	if run.map.area != zone or age > LENGTH[kind]:
		end()
		return
	if was == 0 and g:
		g.sfx(SOUNDS[kind], 720, .82)
	match kind:
		ICE: sweep(run, was)
		FIRE: strikes(run, g)
		TALONS: interceptors(run)
		ROOT: drain(run)

func sweep(run, was):
	var front = origin + axis*(25 + age*467)
	if not run.map.clear_ray(origin, front):
		end()
		return
	var width = ice_width(age)
	if age > .055*fired:
		fired += 1
		for side in [-1, 1]:
			var length = width
			var angle = axis.orthogonal()*side - axis*.22
			while length > 0 and not run.map.clear_ray(front, front + angle*length):
				length -= 28
			if length > 0:
				run.burst(front, 1, COLORS[ICE], .1, "", front + angle*length)
	for b in run.rounds:
		if not b.bad:
			continue
		var offset = b.pos - origin
		var span = absf(offset.cross(axis))
		var travel = offset.dot(axis) + span*.22
		if span <= width and travel >= 25 + was*467 - 22 and travel <= 25 + age*467 + 22 and run.map.clear_ray(front, b.pos):
			b.age = 10
			stops += 1
			run.burst(b.pos, 14, COLORS[ICE], .16, "", null, "shield")

func strikes(run, g):
	for i in range(fired, 3):
		var lock = targets[i]
		var time = .53 + i*.43
		if age < time-.26 and lock.lock.hp > 0 and run.map.clear_ray(origin, lock.lock.pos):
			lock.point = lock.lock.pos
		if age < time:
			continue
		fired += 1
		run.burst(lock.point, 147, COLORS[FIRE], .38, "", null, "blast")
		for unit in run.enemies + run.scenery:
			if unit.hp <= 0 or unit.kind in ["cell", "med"] or unit.get("dormant", false):
				continue
			if unit.pos.distance_to(lock.point) >= unit.radius+111 or not run.map.clear_ray(lock.point, unit.pos):
				continue
			if unit.kind == "sentry":
				if g:
					Deck.hit(run, g, unit, power*3.8)
			else:
				run.hit(unit, power*3.8)

func interceptors(run):
	if age < .16 + .31*fired:
		return
	fired += 1
	for side in [-1, 1]:
		var p = run.pos + run.face.orthogonal()*side*(128 + 62*sin(age*3.5))
		if not run.map.clear_ray(run.pos, p):
			p = run.pos
		var target = run.nearest(p, 555)
		var ray = p.direction_to(target.pos) if target else run.face
		run.fire(p, ray, 1134, power*.69, "drone")
		run.burst(p, 16, COLORS[TALONS], .28, "", null, "shield")

func drain(run):
	if fired >= 4 or age < .22 + .51*fired:
		return
	fired += 1
	for target in targets:
		if target.hp <= 0 or target.get("dormant", false) or target.pos.distance_squared_to(run.pos) >= 740*740:
			continue
		if not run.map.clear_ray(run.pos, target.pos):
			continue
		run.hit(target, power*1.23)
		run.burst(target.pos, 1, COLORS[ROOT], .32, "", run.pos)
		if run.hull > 0:
			var before = run.hull
			run.hull = minf(run.stats[5], before+2)
			healed += run.hull-before
