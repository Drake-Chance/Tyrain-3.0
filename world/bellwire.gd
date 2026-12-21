extends RefCounted

const Loot = preload("res://world/foundry_loot.gd")
const Art = preload("res://ui/bellwire_art.gd")
const JUMP = 235
const VIEW = Rect2(0,80,1440,774)
const FIELD = Rect2(0,80,1440,728)
var age = 0.0
var links = []

# Retract the emitter against the hull on narrow decks. Both the ship
# renderer and the discharge use this same airframe-local position.
static func mount(run,wing):
	var offset = Vector2(-62 if not wing else 62,22)
	var angle = Vector2.UP.angle_to(run.heading)
	for scale in [1.0,.63,.32]:
		var p = run.pos+offset.rotated(angle)*scale
		if run.map.passable(p,14) and run.map.clear_ray(run.pos,p,9):
			return offset*scale
	return Vector2.ZERO

static func emitter(run,wing):
	return run.pos+mount(run,wing).rotated(Vector2.UP.angle_to(run.heading))

static func eligible(g,run,e,offset,origin):
	if e.hp<=0:
		return false
	if run:
		if e.dormant or e.locked or run.on_station(e) or (e.freight and not run.convoy.exposed):
			return false
		if not FIELD.grow(e.radius).has_point(e.pos+offset):
			return false
		# Pilot and cable must both see the target, even on later jumps.
		return run.map.clear_ray(run.pos,e.pos,6) and run.map.clear_ray(origin,e.pos,9)
	if not VIEW.has_point(e.pos) or g.frontier.armored(e):
		return false
	if (g.vault.seals and is_same(g.vault.core,e)) or (g.hive.eyes and is_same(e,g.hive.heart)):
		return false
	return e.kind!="hive" or e.species!=g.hive.CLAW

static func field_offset(g,run):
	return g.arcade.offset() if g and "arcade" in g and g.arcade else FIELD.get_center()-run.pos

# The two prongs light up only when the next dash can connect. The probe
# scans the real pool without copying it and returns at the first valid hit.
static func pick(g,run,pool,origin,from,reach,offset,probe=false):
	var best = -1
	var distance = reach*reach
	for i in pool.size():
		var e = pool[i]
		var d = from.distance_squared_to(e.pos)
		if d>distance or not eligible(g,run,e,offset,origin):
			continue
		if probe:
			return i
		distance = d
		best = i
	return best

static func ready(g,run=null):
	if run:
		if run.dash>0 or run.safe_entry or not run.map.area:
			return -1
	elif not g.flying or g.dock or g.fleet.ending or g.dash>0 or g.hive.choice or g.gauntlet.choice:
		return -1
	var gear = run.gear if run else g.gear
	var wing = Loot.source(gear)
	if wing<0:
		return -1
	var reach = Loot.reach(gear,gear.supports[wing])
	var start = emitter(run,wing) if run else g.support.position[wing]
	var from = run.pos if run else g.pilot
	var pool = run.enemies if run else g.enemies
	var offset = field_offset(g,run) if run else Vector2.ZERO
	return wing if pick(g,run,pool,start,from,reach,offset,true)>=0 else -1

static func discharge(g,run,wing,origin,segments):
	var gear = run.gear if run else g.gear
	var part = gear.supports[wing]
	var from = run.pos if run else g.pilot
	var offset = field_offset(g,run) if run else Vector2.ZERO
	# Remove each hit from a snapshot so a lone boss takes only one strike.
	var active = (run.enemies if run else g.enemies).duplicate()
	var reach = Loot.reach(gear,part)
	var sound_x = origin.x+offset.x
	for i in 3:
		var target_index = pick(g,run,active,origin,from,reach,offset)
		if target_index<0:
			break
		var e = active.pop_at(target_index)
		var power = Loot.damage(gear,part,i)
		var target = e.pos
		if run:
			if run.hit(e,power)<=0:
				break
			run.burst(origin,12,Loot.TINT,Art.LIFE,"",target,"bellwire")
		else:
			if g.fleet.ending or e not in g.enemies:
				break
			if e.kind=="rival":
				power = g.rivals.adjust(g,e,power,target.x,origin.direction_to(target),false)
			g.strike(e,power,g.Logbook.LEFT+wing,-1)
			segments.append([origin,target])
		if not i and g and "arcade" in g and g.arcade:
			g.arcade.ambience.bellwire(sound_x,run==null)
		origin = target
		from = target
		reach = JUMP

static func explore(run,g):
	var wing = Loot.source(run.gear)
	if wing<0 or run.safe_entry or not run.map.area:
		return
	discharge(g,run,wing,emitter(run,wing),null)

func reset():
	links.clear()
	age = 0

func flight(g):
	var wing = Loot.source(g.gear)
	if wing<0 or g.fleet.ending:
		return
	reset()
	discharge(g,null,wing,g.support.position[wing],links)

func tick(dt):
	age += dt
	if age>=Art.LIFE:
		reset()

func illuminate(g):
	var wing = ready(g)
	if wing>=0:
		Art.glow(g,g.support.position[wing],41,g.elapsed,g.options.values)

func draw(g):
	for pair in links:
		Art.arc(g,pair[0],pair[1],age,g.options.values.low_flash,g.options.values.reduced_motion)
