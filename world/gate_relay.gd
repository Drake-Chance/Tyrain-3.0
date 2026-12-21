extends RefCounted

const FIELD = Rect2(0,80,1440,774)
const VOLLEY_INTERVAL = .108

# A contract stays at the gate. Only Expedition's successful departure
# arms a relay, so Practice and ordinary launches cannot earn service.
var pilot = -1
var rank = -1
var attack = false
var promoted = false
var credited = false
var calls = 0
var cooldown = 0.0
var settled = false
var record
var moving = false
var previous = Vector2.ZERO
var pending = false
var age = 0.0
var center = Vector2.ZERO
var radius = 0.0
var flanks = []
var aim = Vector2.ZERO
var volleys = 0
var contacts = []

func end():
	pilot = -1
	rank = -1
	attack = false
	promoted = false
	credited = false
	calls = 0
	cooldown = 0.0
	settled = false
	record = null
	moving = false
	previous = Vector2.ZERO
	pending = false
	age = 0.0
	center = Vector2.ZERO
	radius = 0.0
	flanks.clear()
	aim = Vector2.ZERO
	volleys = 0
	contacts.clear()

func begin(g,run):
	end()
	if not g.flying or g.drill.active or g.school.active or not run:
		return
	var state = run.record
	if not is_same(state,g.gear.arcade) or not state.enlisted() or state.lost(state.escort):
		return
	record = state
	pilot = state.escort
	rank = state.service.rank(pilot)
	attack = not run.guard

func present(g):
	return pilot>=0 and is_same(record,g.gear.arcade) and record.enlisted() and record.escort==pilot \
		and not record.lost(pilot) and not g.drill.active and not g.school.active

func complete(g,success):
	if settled:
		return
	settled = true
	if success and present(g):
		credited = true
		promoted = record.service.win(pilot)

# Suggest one dash through a live threat. Use the airframe's actual core
# and leave scripted hazard warnings / defensive interception alone.
func incoming(g):
	if not attack or cooldown>0 or g.dash>0 or g.immune>0 or not g.flying or g.dock or g.hull<=0:
		return null
	if g.fleet.ending or g.fleet.counter.kind>=0 or g.tide.active or g.siege.sweep.active or g.hive.choice or g.gauntlet.choice:
		return null
	if g.special.active==1 or g.strains.shells or g.signatures.screens.max()>0 or not present(g):
		return null
	if pilot==1 and g.hull>=g.stats[5] and g.shield>=g.fractures.cap(g):
		return null
	var best = .78
	var opening
	for b in g.shots:
		if not b.bad or b.has("passed") or b.get("dispelled",false) or not FIELD.has_point(b.pos):
			continue
		var offset = b.pos-g.pilot
		var distance = offset.length_squared()
		if distance<58*58 or distance>275*275:
			continue
		if offset.y>0 and b.v.y<0 and g.mastery.branch[10]==1 and g.mastery.guard<=0:
			continue
		var v = b.v*g.reactions.speed(b.pos) if g.reactions.zones else b.v
		var speed = v.length()
		if speed<70 or offset.dot(v-g.velocity)>=0 or distance>pow(208+speed*.12,2):
			continue
		var t = -offset.dot(v)/v.length_squared()
		if t<.10 or t>=best or b.age+t>5:
			continue
		if g.Hull.hit(g.gear.airframe,offset+v*t,19 if b.fx in ["torpedo","seeker"] else 17):
			best = t
			opening = b
	if opening and pilot!=1 and candidates(g).is_empty():
		return null
	return opening

# A dash must actually intercept a hit. A graze must be a new flyby
# during real displacement, not a held direction at the screen boundary.
# Only queue the signal here. The caller is still iterating live rounds.
func evade():
	if attack and moving and cooldown<=0:
		pending = true

# At dash speed the shot and the narrowest cockpit can trade places
# between frames. Check their relative segment in airframe coordinates.
func crossing(g,b,dt,pad):
	if not moving or pending or cooldown>0 or b.damage<=0:
		return
	if crosses_core(g,b.pos-b.v*dt-previous,b.pos-g.pilot,pad):
		evade()

func crosses_core(g,from,to,pad):
	var size = g.Hull.COMBAT[g.gear.airframe]
	return Geometry2D.get_closest_point_to_segment(Vector2.ZERO,from/size,to/size).length_squared()<pad*pad

# Razor converts a round before ordinary collisions run. Credit only a
# head-on intercept along the actual remaining dash, not the catch radius.
func razor_catch(g,b,dt):
	if not moving or pending or cooldown>0 or b.damage<=0 or b.has("passed") or dt<=0:
		return
	var travel = g.pilot-previous
	var offset = b.pos-previous
	if offset.dot(travel)<=0 or offset.dot(b.v)>=0:
		return
	var v = b.v*g.reactions.speed(b.pos) if g.reactions.zones else b.v
	var pad = 19 if b.fx in ["torpedo","seeker"] else 17
	# A diagonal dash can reach an edge and slide along it. A pointer
	# dash ends at the cursor, even with time left on the boost.
	var pos = previous
	for i in ceili(g.burst_time/dt):
		var next = pos.move_toward(g.destination,travel.length()) if g.following else (pos+g.velocity*dt).clamp(g.MIN_POS,g.MAX_POS)
		if next==pos:
			break
		var end_offset = b.pos+v*dt*(i+1)-next
		if crosses_core(g,offset,end_offset,pad):
			evade()
			return
		pos = next
		offset = end_offset

func tick(g,dt):
	if not attack or settled or not g.flying or g.fleet.ending or g.hull<=0 or not present(g):
		pending = false
		return
	cooldown = maxf(0,cooldown-dt)
	age += dt
	if volleys>0 and volleys<3 and age>=volleys*VOLLEY_INTERVAL:
		crossfire(g)
	if not pending:
		return
	pending = false
	# Losing the graze to another hit in the same frame cancels the call.
	if g.immune>0 and g.burst_time<=0:
		return
	contacts.clear()
	if pilot==1:
		if not patch(g):
			return
	else:
		var targets = candidates(g)
		if targets.is_empty():
			return
		if pilot==0:
			center = closest(targets,g.pilot)
			var y = minf(center.y+135,811)
			flanks = [Vector2(maxf(33,center.x-144),y),Vector2(minf(1407,center.x+144),y)]
			volleys = 0
			crossfire(g)
		else:
			rail(g,targets)
	calls += 1
	cooldown = 17.0-rank
	age = 0.0
	if "arcade" in g and g.arcade:
		g.arcade.ambience.wing_action(pilot,rank,center.x,true)

func candidates(g):
	var targets = []
	for e in g.enemies+g.field.targets:
		if e.hp<=0 or not FIELD.has_point(e.pos):
			continue
		if (g.vault.seals and is_same(e,g.vault.core)) or (g.hive.eyes and is_same(e,g.hive.heart)):
			continue
		if e.kind=="hive" and e.species==g.hive.CLAW:
			continue
		if e.has("freighter") and not g.field.dread.exposed(e.freighter):
			continue
		if pilot==2 and g.frontier.armored(e):
			continue
		targets.append(e)
	return targets

func closest(targets,point):
	var nearest = point
	var best = INF
	for e in targets:
		var d = point.distance_squared_to(e.pos)
		if d<best:
			nearest = e.pos
			best = d
	return nearest

# Twin gates open across the nearest threat. Subsequent volleys acquire
# surviving targets independently, including ground installations.
func crossfire(g):
	aim = center if volleys==0 else closest(candidates(g),center)
	aim.y += 13
	for p in flanks:
		var ray = p.direction_to(aim)
		g.shoot(p,(Vector2.UP if ray==Vector2.ZERO else ray)*1280,20+rank*6+g.stats[0]*.25,false,false,"slug",g.Logbook.POWERS)
	volleys += 1

func patch(g):
	center = g.pilot
	radius = 164+30*rank
	var source = record.ROSTER[pilot][0]
	for b in g.shots.duplicate():
		if b.bad and b.pos.distance_squared_to(center)<=radius*radius:
			g.shots.erase(b)
			contacts.append(b.pos)
	g.defense.clear_rounds(source,contacts.size())
	var repair = g.Challenge.REPAIR[g.difficulty]
	var shield = g.shield
	var hull = g.hull
	g.restore_shield(source,minf(g.stats[4],shield+(14+6*rank)*repair))
	g.restore_hull(source,minf(g.stats[5],hull+(7+3*rank)*repair))
	return not contacts.is_empty() or g.shield>shield or g.hull>hull

# The best overlap starts on some target's left edge. Center the rail
# inside that shared corridor, even if neither ship's center hits both.
func rail(g,targets):
	var power = 85+rank*26+g.stats[0]*.65
	radius = 23+rank*6
	var best = -INF
	for candidate in targets:
		var left = maxf(0,candidate.pos.x-candidate.radius-radius)
		var right = FIELD.end.x
		var score = 0.0
		for e in targets:
			if left>=e.pos.x-e.radius-radius and left<=e.pos.x+e.radius+radius:
				score += minf(power,e.hp)
				right = minf(right,e.pos.x+e.radius+radius)
		var x = (left+right)*.5
		score -= absf(g.pilot.x-x)*.001
		if score>best:
			best = score
			center = Vector2(x,827)
	for e in targets:
		if g.fleet.ending or e.hp<=0 or absf(e.pos.x-center.x)>radius+e.radius:
			continue
		var damage = power
		if e.kind=="rival":
			damage = g.rivals.adjust(g,e,power,center.x,Vector2.UP,false)
		contacts.append(e.pos)
		g.arsenal.apply_hit(g,e,damage,g.Logbook.POWERS)
