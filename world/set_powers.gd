extends RefCounted

# The six mechanical sockets can form a matched set. A living set can
# span weapons and supports too. Eleven ports allow only one full set.
const Bio = preload("res://world/biology.gd")
const NEED = 6
const LEVEL = 7
const NAMES = ["Ice wall","Starfall","Talon pair","Bloodroot"]
const EFFECTS = ["Launch a wall that sweeps hostile rounds away.","Call down three blasts on ships and ground targets.","Two interceptors attack for five seconds.","Drain up to three enemies to repair your hull."]
const COLORS = [Color("6aeeff"),Color("ff953e"),Color("ff6959"),Color("cbff64")]
const SOUNDS = ["reform","rocket","drone","swarm"]
const LENGTH = [2.0,1.7,5.0,2.2]
enum { ICE, FIRE, TALONS, ROOT }
var kind = -1
var age = 0.0
var running = false
var power = 0
var origin = Vector2.ZERO
var targets = []
var wings = []
var fired = 0
var calls = 0
var stops = 0
var healed = 0.0

static func tally(parts):
	var counts = [0,0,0,0]
	for item in parts:
		if item and item.get("level",0)>=LEVEL:
			var i = Bio.family(item)
			if i>=0:
				counts[i] += 1
	return counts

static func full(parts):
	var counts = tally(parts)
	for i in 4:
		if counts[i]>=NEED:
			return i
	return -1

func fit(parts):
	var equipped = full(parts)
	if kind!=equipped:
		end()
	kind = equipped

func end():
	running = false
	wings.clear()
	targets.clear()
	age = 0.0
	fired = 0

func reset():
	end()
	calls = 0
	stops = 0
	healed = 0

func valid(g,e):
	return e.hp>0 and e.pos.y>80 and e.pos.y<853 and e.kind!="rival" and not (g.hive.eyes and is_same(e,g.hive.heart)) and not (g.vault.seals and is_same(e,g.vault.core))

func closest(g,p,ground=false):
	var list = []
	for e in g.enemies:
		if valid(g,e):
			list.append(e)
	if ground:
		for site in g.field.targets:
			if site.hp>0:
				list.append(site)
	list.sort_custom(func(a,b):return a.pos.distance_squared_to(p)<b.pos.distance_squared_to(p))
	return list.slice(0,3)

func activate(g):
	if kind<0 or g.fleet.ending:
		return
	end()
	calls += 1
	running = true
	origin = g.pilot
	power = g.stats[0]
	g.sfx(SOUNDS[kind],origin.x,.82)
	match kind:
		FIRE:
			var aim = closest(g,origin,true)
			for i in 3:
				var fallback = Vector2(clampf(origin.x+159*(i-1),42,1398),maxf(150,origin.y-343))
				var target = aim[i%aim.size()] if aim else null
				targets.append({"lock":target,"point":target.pos if target else fallback})
		TALONS:
			wings = [origin,origin]
		ROOT:
			targets = closest(g,origin)

func ice_front(t):
	return origin+Vector2.UP*(25+t*467)

func ice_width(t):
	return 52+192*smoothstep(0,.29,t)

func tick(g,dt):
	if not running:
		return
	var was = age
	age += dt
	if age>LENGTH[kind] or g.fleet.ending:
		end()
		return
	match kind:
		ICE:
			var front = ice_front(age)
			if front.y<18:
				end()
				return
			for i in range(g.shots.size()-1,-1,-1):
				var b = g.shots[i]
				if not b.bad:
					continue
				var dx = absf(b.pos.x-front.x)
				if dx<=ice_width(age) and b.pos.y>=front.y+dx*.22-22 and b.pos.y<=ice_front(was).y+dx*.22+22:
					g.shots.remove_at(i)
					g.impacts.impact(b.pos,Vector2.UP,false)
					stops += 1
					g.defense.clear_rounds("Ice wall")
		FIRE:
			for i in range(fired,3):
				var target = targets[i]
				var time = .53+i*.43
				if age<time-.26 and target.lock and target.lock.hp>0:
					target.point = target.lock.pos
				if age>=time:
					explode(g,target.point)
					fired += 1
					if g.fleet.ending:
						return
		TALONS:
			for i in 2:
				var p = g.pilot+Vector2((1 if i else -1)*(128+62*sin(age*3.5)), -121+sin(age*4+i*PI)*87)
				wings[i] = wings[i].move_toward(p.clamp(Vector2(42,119),Vector2(1398,810)),dt*1030)
			if age>=.16+.31*fired:
				fired += 1
				for p in wings:
					var victim = g.nearest(p)
					var ray = p.direction_to(victim.pos) if victim else Vector2.UP
					g.shoot(p,ray*1134,power*.69,false,false,"needle",g.Logbook.POWERS)
				if fired%3==1:
					g.sfx("wing",wings[0].x,.96)
		ROOT:
			targets = targets.filter(func(e):return valid(g,e) and e in g.enemies and e.pos.distance_squared_to(g.pilot)<740*740)
			if age>=.22+fired*.51 and fired<4:
				fired += 1
				for target in targets:
					if not valid(g,target) or g.fleet.ending:
						continue
					var before = target.hp
					g.strike(target,power*1.23,g.Logbook.LIVING)
					if target.hp<before and g.hive.corrosion<=0:
						var hp = g.hull
						g.restore_hull("Bloodroot",minf(g.stats[5],hp+2))
						healed += g.hull-hp
			if targets.is_empty():
				end()

func explode(g,point):
	g.sfx("detonate",point.x,1.05)
	g.impacts.detonate(point,147)
	for site in g.field.targets.duplicate():
		if site.hp>0 and site.pos.distance_squared_to(point)<pow(site.radius+111,2):
			g.field.strike(g,site,power*3.8,g.Logbook.POWERS)
	for unit in g.enemies.duplicate():
		if valid(g,unit) and unit.pos.distance_squared_to(point)<pow(unit.radius+111,2):
			g.strike(unit,power*3.8,g.Logbook.POWERS)

func draw(g):
	if not running:
		return
	var c = COLORS[kind]
	var motion = not g.options.values.reduced_motion
	match kind:
		ICE:
			var p = ice_front(age)
			var w = ice_width(age)
			for i in range(-6,7):
				var x = i*w/6.5
				var tip = p+Vector2(x,absf(x)*.22)
				var scale = w/236
				g.draw_set_transform(tip,.215*signf(x),Vector2.ONE*scale)
				g.poly([-19,0,-16,-10,0,-20,16,-10,19,0,16,11,0,19,-16,11],Color("194f84c4"))
				g.poly([-18,0,0,-18,18,0,0,15],Color("37cde995"))
				g.poly([-17,0,0,-18,0,5],Color("e9fffbcd"))
				g.poly([0,-18,18,0,0,5],Color("52e4ffac"))
				g.line(-15,1,0,13,c,2)
				g.line(0,13,15,1,c,2)
				if motion:
					g.poly([-7,18,0,39+(i%3)*7,7,18],Color(c,.28))
			g.draw_set_transform(Vector2.ZERO)
		FIRE:
			for i in range(fired,targets.size()):
				var p = targets[i].point
				var left = .53+i*.43-age
				if left>.58:
					continue
				var t = 1-clampf(left/.58,0,1)
				g.ring(p.x,p.y,98,Color(c,.55),2)
				g.draw_arc(p,85,0,TAU*t,40,c,3,true)
				if t<.14:
					continue
				var vector = Vector2((1 if i%2 else -1)*117,-352)
				var core = p+vector*(1-t*t)
				var back = vector.normalized()
				var side = back.orthogonal()
				var trail = back*(35 if not motion else 171*t)
				g.draw_colored_polygon(PackedVector2Array([core+side*19,core+trail,core-side*19]),Color("ff472993"))
				g.draw_line(core,core+trail*.52,c,12,true)
				g.halo(core,54,Color(c,.75))
				g.draw_circle(core,15,c)
				g.draw_circle(core,10,g.ICE)
		TALONS:
			for i in wings.size():
				var p = wings[i]
				var target = g.nearest(p)
				var delta = p.direction_to(target.pos) if target else Vector2.UP
				var a = Vector2.UP.angle_to(delta)
				g.draw_line(g.pilot,p,Color(c,.22),1.2,true)
				g.draw_set_transform(p,a)
				for side in [-1,1]:
					g.poly([0,-23,side*6,-6,side*15,6,side*20,18,side*4,12,0,15],g.INK)
					g.poly([0,-20,side*5,-5,side*14,7,side*17,15,side*4,9,0,13],c)
					g.poly([0,-17,side*5,-1,side*4,12,0,8],g.ICE)
					g.poly([side*9,5,side*15,13,side*8,10],Color("62234a"))
				g.draw_circle(Vector2(0,1),4,g.INK)
				g.draw_circle(Vector2(0,0),2.5,g.AQUA)
				g.halo(Vector2(0,13),17,c)
				g.poly([-3,12,0,33+(5*sin(age*26) if motion else 0),3,12],g.AQUA)
				g.draw_set_transform(Vector2.ZERO)
		ROOT:
			for enemy in targets:
				var p = g.pilot
				var normal = p.direction_to(enemy.pos).orthogonal()
				var path = PackedVector2Array()
				for i in 26:
					var t = i/25.0
					var twist = sin(PI*t)*sin(t*16+enemy.pos.x+(age*9 if motion else 0))
					path.append(p.lerp(enemy.pos,t)+normal*twist*23)
				g.draw_polyline(path,Color("1b1626ed"),8,true)
				g.draw_polyline(path,Color("569a49"),5,true)
				g.draw_polyline(path,c,1.5,true)
				for n in 3:
					var point = path[24-posmod((int(age*45) if motion else 1)+n*8,24)]
					g.draw_circle(point,5.8,Color("29502f"))
					g.draw_circle(point,3.8,c)
					g.draw_circle(point-Vector2.ONE,1.6,g.ICE)
				g.ring(enemy.pos.x,enemy.pos.y,enemy.radius+6,c,2)
