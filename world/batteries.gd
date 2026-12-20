extends RefCounted

# The crew aims, commits to a spot, then launches. A shell carries its own
# origin after launch so it can outlive the launcher. Shadows mark altitude.
const WARN = .94
const AIR = .82
const RADIUS = 112.0
const TINT = Color("ffb647")
const HOT = Color("ff7044")
const FRAG = Color("fff6af")
var shells = []
var launched = 0
var broken = 0
var caught = 0
var hits = 0
var lured = 0
var hinted = false

func reset():
	shells.clear()
	launched = 0
	broken = 0
	caught = 0
	hits = 0
	lured = 0
	hinted = false

func acquire(g,gun):
	var level = 3 if g.command.rank else g.difficulty
	var velocity = g.velocity.limit_length(410.0)
	var aim = g.pilot+velocity*[0.0,0.0,.18,.32][level]
	aim = aim.clamp(Vector2(72,150),Vector2(1368,775))
	var offsets = [0]
	if level>=3:
		var side = 1 if aim.x<720 else -1
		offsets.append(side*202)
		if g.command.rank>=4:
			offsets.append(-side*202)
	for offset in offsets:
		var point = aim+Vector2(offset,0)
		if point.x>45 and point.x<1395:
			shells.append({"gun":gun,"pos":point,"age":-WARN,"offset":offset,"from":Vector2.ZERO,"level":level,"hint":not hinted and offset==0})
	gun.mark = aim
	hinted = true
	g.sfx("lock",gun.pos.x,.81)

func track(g,gun,dt):
	if g.tide.active and not gun.has("mark"):
		return
	gun.cd -= dt
	if not gun.has("mark") and gun.cd<=WARN:
		acquire(g,gun)
	var goal = gun.get("mark",g.pilot)
	gun.aim = Vector2.DOWN.angle_to(gun.pos.direction_to(goal))
	if gun.cd<=0:
		gun.erase("mark")
		gun.cd = 2.35

func silence(g,gun):
	for i in range(shells.size()-1,-1,-1):
		if is_same(shells[i].gun,gun) and shells[i].age<0:
			if not shells[i].offset:
				broken += 1
				g.score += 750
				g.popup(gun.pos,"+750   BATTERY DOWN",g.GREEN)
			shells.remove_at(i)
	gun.erase("mark")

func pulse(g):
	for i in range(shells.size()-1,-1,-1):
		var s = shells[i]
		if s.age>=0:
			g.burst(point_at(s,s.age/AIR),g.AQUA,5)
			shells.remove_at(i)
			caught += 1

func tick(g,dt):
	if shells.is_empty():
		return
	# A blast can destroy another gun and cancel its pending volley.
	for s in shells.duplicate():
		if not shells.has(s):
			continue
		var charging = s.age<0
		if charging and (s.gun.hp<=0 or s.gun.pos.y>825):
			shells.erase(s)
			continue
		s.age += dt
		if charging and s.age>=0:
			s.from = s.gun.pos+Vector2.DOWN.rotated(s.gun.aim)*62
			if not s.offset:
				g.sfx("turret",s.from.x,.74)
			launched += 1
			s.gun = null
		if s.age>=AIR:
			shells.erase(s)
			burst(g,s)

func burst(g,s):
	g.impacts.detonate(s.pos,RADIUS*1.95)
	g.sfx("detonate",s.pos.x,.96)
	var ray = s.pos-g.pilot
	if ray.length_squared()<RADIUS*RADIUS and g.immune<=0:
		hits += 1
		g.damage(34,ray.normalized() if ray else Vector2.UP)
	var victims = 0
	for unit in g.enemies.duplicate():
		if unit.kind in ["dart","weaver","dive","rail","heavy","bomber","guard","lancer"] and unit.hp>0 and unit.pos.distance_squared_to(s.pos)<RADIUS*RADIUS:
			g.strike(unit,180,g.Logbook.SURFACE)
			victims += 1
	for site in g.field.targets.duplicate():
		if site.kind in ["gun","cache","relay","fuel"] and site.hp>0 and site.pos.distance_squared_to(s.pos)<RADIUS*RADIUS:
			g.field.strike(g,site,180,g.Logbook.SURFACE)
			victims += 1
	if victims>0:
		lured += 1
		g.popup(s.pos,"FRIENDLY FIRE    ×%d"%victims,g.GREEN)
	var count = 5 if s.offset else [0,6,10,12][s.level]
	var theta = PI/count+float(s.pos.x)*.003
	for i in count:
		g.shoot(s.pos,Vector2.from_angle(theta+TAU*i/count)*264,10,true,false,"flak")

static func point_at(s,t):
	return s.from.lerp(s.pos,t)+Vector2.UP*(4*t*(1-t)*164.0)

func draw(g):
	for s in shells:
		var t = s.age/AIR
		var k = (s.age+WARN)/(WARN+AIR)
		var center = s.pos
		var color = TINT if t<0 else HOT
		var alpha = .055 if g.options.values.low_flash else .095
		g.draw_circle(center,RADIUS,Color(color,alpha))
		g.ring(center.x,center.y,RADIUS,Color(g.INK,.8),4)
		g.ring(center.x,center.y,RADIUS,Color(color,.7),1.5)
		g.draw_arc(center,RADIUS-5,-PI*.5,-PI*.5+TAU*k,64,color,3,true)
		for i in 8:
			var v = Vector2.from_angle(i*PI*.25)
			var start = center+v*(RADIUS+2)
			var end = start+v*11
			g.draw_line(start,end,g.INK,5,true)
			g.draw_line(start,end,color,2,true)
		g.line(center.x-9,center.y,center.x+9,center.y,color,1.8)
		g.line(center.x,center.y-9,center.x,center.y+9,color,1.8)
		if s.hint:
			var x = clampf(center.x,143,1297)
			var y = center.y+RADIUS+31 if center.y<694 else center.y-RADIUS-18
			g.frame(Rect2(x-121,y-20,242,28),g.INK,Color(color,.64))
			g.middle(x,y,"Flak cannon    /    Move clear" if t<0 else "Shell inbound    /    Pulse or dodge",14,color,true)
		if t<0:
			g.draw_dashed_line(s.gun.pos,center,Color(TINT,.66),1.4,10)
			continue
		flight(g,s,t)

func flight(g,s,t):
	var p = point_at(s,t)
	var flat = s.from.lerp(s.pos,t)
	var scale_factor = 1.0 if g.options.values.reduced_motion else 1.0+.42*sin(t*PI)
	var direction = s.pos-s.from+Vector2.UP*(656-1312*t)
	g.draw_circle(flat,8,Color("04091e75"))
	if not g.options.values.reduced_motion:
		var prev = p
		for i in range(1,9):
			var q = point_at(s,maxf(0,t-i*.019))
			g.draw_line(q,prev,Color(TINT,.8-i*.09),6-i*.6,true)
			prev = q
	g.draw_set_transform(p,Vector2.UP.angle_to(direction),Vector2.ONE*scale_factor)
	g.poly([-6,13,-6,-6,0,-17,6,-6,6,13,0,9],g.INK)
	g.poly([-4,10,-4,-6,0,-13,4,-6,4,10],TINT)
	g.poly([0,-12,3,-5,3,8,0,8],Color("a14d20"))
	g.box(-4,3,8,3,FRAG)
	g.line(-2,-4,-2,6,g.ICE,1.4)
	g.halo(Vector2(0,12),14,Color(HOT,.74))
	g.draw_set_transform(Vector2.ZERO)
