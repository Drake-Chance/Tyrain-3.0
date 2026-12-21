extends RefCounted

const Sector = preload("res://world/rogue_map.gd")
const Challenge = preload("res://world/difficulty.gd")
const Chips = preload("res://world/loadouts.gd")

# The names, not their array positions, identify a wreck across visits. Keep
# the entry lane, gate labels, civilian routes and the bridge itself clear.
const DECKS = {
	Sector.CINDER:[
		["intake-a","cell",Vector2(-1036,-177)],
		["intake-b","cell",Vector2(-1018,-13)],
		["crusher-a","cell",Vector2(-254,-766)],
		["crusher-b","cell",Vector2(-122,-690)],
		["hold-a","cell",Vector2(1008,580)],
		["hold-b","cell",Vector2(1040,740)],
		["hold-gun","sentry",Vector2(1040,885),1],
		["cargo-gun","sentry",Vector2(-1370,-810),0]
	],
	Sector.MERCY:[
		["triage","med",Vector2(-1329,-235)],
		["ward","med",Vector2(-1020,723)],
		["isolation","med",Vector2(211,-116)],
		["surgery","med",Vector2(1036,-123)],
		["checkpoint","sentry",Vector2(-213,184),3],
		["cargo-gun","sentry",Vector2(-1040,-806),2],
		["hold-gun","sentry",Vector2(1040,830),3]
	],
	Sector.COURT:[
		["reactor-a","cell",Vector2(-1030,-793)],
		["reactor-b","cell",Vector2(-975,-632)],
		["reactor-gun","sentry",Vector2(-1020,-478),2],
		["dispensary","med",Vector2(541,725)],
		["hold-gun","sentry",Vector2(1030,715),0]
	]
}
const SPECS = {
	"cell":{"hp":38,"radius":25,"reach":192,"pulse":330,"duration":.85},
	"med":{"hp":28,"radius":24,"reach":160,"pulse":160,"duration":4.0},
	"sentry":{"hp":180,"radius":33,"reach":520,"pulse":440,"duration":1.25}
}
const BEAM_HALF_WIDTH = 16
const LIVE_TIME = .18
const RECYCLE_TIME = 2.3

static func build(area,taken):
	var fixtures = []
	for row in DECKS.get(area,[]):
		var id = "%d/deck/%s"%[area,row[0]]
		var spec = SPECS[row[1]]
		var wreck = taken.has(id)
		fixtures.append({"id":id,"kind":row[1],"pos":row[2],"hp":0 if wreck else spec.hp,
			"max":spec.hp,"radius":spec.radius,"reach":spec.reach,"state":"spent" if wreck else "idle",
			"timer":0.0,"duration":spec.duration,"flash":0.0,"cooldown":.45,"focused":false,
			"aim":Vector2.UP,"end":row[2],"motion":Vector2.ZERO})
		if row[1]=="sentry":
			fixtures.back().chip = row[3]
	return fixtures

# Manual fire snaps to the item under the cursor. Passive weaponry may
# intercept an armed sentry, but it never seeks out a tank or a med kit.
static func focus(run,aim,other):
	var best = run.pos.distance_to(other.pos) if other else INF
	for s in run.scenery:
		s.focused = false
		if s.hp<=0:
			continue
		if aim!=Vector2.ZERO:
			if (run.pos+aim).distance_to(s.pos)<=s.radius+12 and run.map.clear_ray(run.pos,s.pos):
				s.focused = true
				other = s
		elif s.state=="charging":
			var dist = run.pos.distance_to(s.pos)
			if dist<minf(best,s.reach) and run.map.clear_ray(run.pos,s.pos):
				other = s
				best = dist
	return other

static func intersect(run,b):
	for s in run.scenery:
		if s.hp<=0 or (b.bad and s.kind!="cell"):
			continue
		var r = s.radius+4
		if b.pos.distance_squared_to(s.pos)<=r*r and not s.id in b.struck:
			return s
	return null

static func pulse(run,g):
	for s in run.scenery:
		if s.hp<=0 or run.pos.distance_to(s.pos)>SPECS[s.kind].pulse:
			continue
		if run.map.clear_ray(run.pos,s.pos):
			hit(run,g,s,run.stats[0]*3.2 if s.kind=="sentry" else s.hp)

static func consume(run,g,s,scrap):
	# A repair charge is spent upon release, even if the pilot leaves early.
	run.record.taken[s.id] = true
	run.gear.scrap += scrap
	run.save_reward(g)

static func hit(run,g,s,damage):
	if s.hp<=0:
		return
	s.hp = maxf(0,s.hp-maxf(1,roundf(damage)))
	s.flash = .1
	if s.hp>0:
		return
	s.focused = false
	s.timer = s.duration
	var pan = 720+s.pos.x-run.pos.x
	match s.kind:
		"cell":
			s.state = "primed"
			g.sfx("charge",pan)
		"med":
			s.state = "field"
			s.repaired = 0.0
			s.assisted = 0.0
			g.sfx("recover",pan)
			consume(run,g,s,0)
		"sentry":
			var interrupted = s.state=="charging"
			s.state = "spent"
			s.timer = 0
			run.burst(s.pos,69,"ff8855",.36,"",null,"blast")
			if interrupted:
				# Stock and wreck flag are saved in the same transaction. Nothing
				# enters Cargo, including when both storage bays are full.
				run.gear.builds.stock[s.chip] += 1
				var text = Chips.NAMES[s.chip]+" chip    +20 scrap"
				run.burst(s.pos,28,Chips.COLOR[s.chip],1.85,text,null,"chip")
				run.sparks.back().chip = s.chip
				g.sfx("loot",pan)
			else:
				run.burst(s.pos,16,"ffdb7c",.93,"+12")
			g.sfx("rupture",pan)
			consume(run,g,s,20 if interrupted else 12)

static func inside(run,s,p):
	return s.pos.distance_squared_to(p)<=s.reach*s.reach and run.map.clear_ray(s.pos,p)

static func detonate(run,g,s):
	s.state = "spent"
	run.burst(s.pos,s.reach,"ff9c35",.36,"",null,"blast")
	run.burst(s.pos,16,"ffcf72",.86,"+6")
	g.sfx("blast",720+s.pos.x-run.pos.x)
	# A bad shot can hurt, but a friendly chain never kills a pilot or crew.
	if inside(run,s,run.pos):
		var risk = minf(18,run.hull+run.shield-1)
		if risk>0:
			run.slip(g)
			run.hurt(g,risk,run.pos-s.pos)
	for e in run.enemies:
		if e.hp>0 and inside(run,s,e.pos):
			run.hit(e,300)
	for other in run.scenery:
		if other.hp>0 and other.kind!="med" and inside(run,s,other.pos):
			hit(run,g,other,300)
	consume(run,g,s,6)

static func repair(run,s,dt):
	# One pool of repair power. Hull first, then any surplus goes to shields.
	if run.hull>0 and inside(run,s,run.pos):
		var repair_hull = minf(12*dt,run.stats[5]-run.hull)
		var repair_shield = minf(12*dt-repair_hull,run.stats[4]-run.shield)
		run.hull += repair_hull
		run.shield += repair_shield
		s.repaired += repair_hull+repair_shield
	if run.record.enlisted() and run.wing_hp>0 and inside(run,s,run.wing):
		var capacity = run.record.ROSTER[run.record.escort][3]
		var amount = minf(capacity-run.wing_hp,8*dt)
		run.wing_hp += amount
		s.assisted += amount
	if ceili(s.timer-dt)<ceili(s.timer):
		if roundi(s.repaired)>0:
			run.burst(run.pos+Vector2(0,-24),18,"76ffbf",.65,"+%d"%roundi(s.repaired))
		if roundi(s.assisted)>0:
			run.burst(run.wing+Vector2(0,-24),15,"76ffbf",.65,"+%d"%roundi(s.assisted))
		s.repaired = 0
		s.assisted = 0

static func beam_end(map,s):
	# Find the first bulkhead, including glancing hits on thin hatch corners.
	var tip = s.pos+s.aim*s.reach
	if map.passable(tip) and map.clear_ray(s.pos,tip):
		return tip
	var start = s.pos
	for i in 10:
		var p = (start+tip)*.5
		if map.passable(p) and map.clear_ray(s.pos,p):
			start = p
		else:
			tip = p
	return start

static func sentry(run,g,s,dt):
	var pan = 720+s.pos.x-run.pos.x
	if s.state=="idle":
		s.cooldown -= dt
		if absf(run.pos.y-s.pos.y)>300 or not inside(run,s,run.pos):
			return
		if run.pos!=s.pos:
			s.aim = s.pos.direction_to(run.pos)
		if s.cooldown>0 or run.invincible>.5:
			return
		# Both the beacon and the shot use this exact, stationary segment.
		s.end = beam_end(run.map,s)
		s.state = "charging"
		s.duration = SPECS.sentry.duration
		s.timer = s.duration
		g.sfx("lock",pan)
	elif s.state=="charging" and s.timer<=0:
		s.state = "live"
		s.duration = LIVE_TIME
		s.timer = LIVE_TIME
		g.sfx("laser",pan)
	if s.state=="live":
		if s.timer<=0:
			s.state = "idle"
			s.cooldown = RECYCLE_TIME
			return
		var closest = Geometry2D.get_closest_point_to_segment(run.pos,s.pos,s.end)
		if run.pos.distance_to(closest)<BEAM_HALF_WIDTH and run.map.clear_ray(s.pos,run.pos):
			run.slip(g)
			run.hurt(g,16*Challenge.DAMAGE[run.level],s.aim)

static func tick(run,g,dt):
	var ready = []
	for s in run.scenery:
		if s.state=="spent":
			continue
		s.flash = maxf(0,s.flash-dt)
		if s.state=="field":
			repair(run,s,minf(dt,s.timer))
		s.timer = maxf(0,s.timer-dt)
		if s.kind=="sentry":
			sentry(run,g,s,dt)
		elif s.state=="primed" and s.timer<=0:
			ready.append(s)
		elif s.state=="field" and s.timer<=0:
			s.state = "spent"
	# No cell loses a frame of warning just because its neighbour came first.
	for s in ready:
		detonate(run,g,s)
