extends RefCounted

const Art = preload("res://ui/wing_art.gd")
const Craft = preload("res://ui/pursuit_craft.gd")
const NOZZLES = [Vector2(12,46),Vector2(20,25),Vector2(15,47)]
const EMITTERS = [Vector2(19,-30),Vector2(33,-5),Vector2(7,-47)]
const SPAN = [59,58,64]
const SHADOW = Color("010514aa")
const RED = Color("ff715f")
const MINT = Color("6dffc3")
const GOLD = Color("ffdb72")
const INK = Art.INK

static func exhaust(c,basis,index,speed,t,critical,quiet):
	c.draw_set_transform_matrix(basis)
	for side in [-1,1]:
		var port = NOZZLES[index]*Vector2(side,1)
		var thrust = 21+23*speed+3*sin(t*10+side)
		var color = Art.COLORS[index]
		if critical and side<0:
			color = RED
			thrust *= .39
		Craft.jet(c,port,Vector2.DOWN*thrust,7,color,Art.WHITE)
	if critical:
		# One damaged engine trails smoke. The light remains fixed when
		# motion is reduced and has no flicker when flashes are disabled.
		var port = NOZZLES[index]*Vector2(-1,1)
		for i in 6:
			var f = fposmod(t*1.2+i/6.,1.)
			var q = port+Vector2(11*sin(2.5*i)*f,19+57*f)
			c.halo(q,19+22*f,Color(INK,.79*(1-f)))
		c.halo(port,24,Color(RED,.63 if quiet else .71+.16*sin(t*6)))
	c.draw_set_transform(Vector2.ZERO)

static func cover(c,p,pilot,t,linked,depleted):
	if linked:
		c.draw_line(p,pilot,Color(c.AQUA,.23),10,true)
		c.draw_line(p,pilot,Color(MINT,.8),2,true)
		var point = pilot.lerp(p,fposmod(t*1.3+.51,1.))
		c.halo(point,16,Color(MINT,.72))
		# At close quarters both hulls can obscure the link. Keep its two
		# powered arcs visible on the exposed flanks of the smaller ship.
		for side in [-1,1]:
			var a = p.direction_to(pilot).angle()+side*PI*.5
			c.draw_arc(p,39,a-.34,a+.34,11,INK,4,true)
			c.draw_arc(p,39,a-.34,a+.34,11,c.AQUA,2.4,true)
	var ink = Color("a0b2c7") if depleted else MINT
	if not depleted:
		c.halo(p,49,Color(ink,.29))
	var gap = .28 if depleted else .06
	for i in 6:
		var a = TAU*i/6.
		c.draw_arc(p,34,a+gap,a+1.04-gap,12,Color(INK,.77),4,true)
		c.draw_arc(p,34,a+gap,a+1.04-gap,12,Color(ink,.68+.18*sin(t*4-a)),2,true)

static func bar_at(p,pilot):
	# A pilot flying down can be directly beneath a covering ship. Put
	# hull condition on whichever edge is farther from the player.
	var side = -1 if p.y<pilot.y else 1
	var gap = 39 if absf(p.x-pilot.x)>93 else maxf(39,61-absf(p.y-pilot.y))
	return Rect2((p+Vector2(-24,side*gap-4)).round(),Vector2(48,8))

static func status(c,p,pilot,hp,grade):
	var bar = bar_at(p,pilot)
	var alert = hp<=.4
	var tint = RED if alert else c.GREEN
	var x = bar.position.x
	var y = bar.position.y
	c.cut_panel(bar,INK,3)
	c.meter(x+2,y+2,44,hp,tint,4)
	for i in grade+1:
		var start = Vector2(x+50+5*i,y+1)
		c.draw_line(start+Vector2(0,6),start+Vector2(3,0),INK,5,true)
		c.draw_line(start+Vector2(0,6),start+Vector2(3,0),GOLD,2,true)
	if alert:
		var mark = Vector2(x-5,y+4)
		c.draw_circle(mark,6,INK,true,-1,true)
		c.draw_line(mark-Vector2(0,4),mark+Vector2(0,.4),RED,2.3,true)
		c.draw_circle(mark+Vector2(0,3),1.1,RED,true,-1,true)

static func paint(c,d):
	var run = c.run
	if not run.record.enlisted():
		return
	var id = run.record.escort
	var grade = run.record.service.rank(id)
	var p = run.wing+d
	var hero = run.pos+d
	var hp = run.wing_hp/float(run.record.ROSTER[id][3])
	var at_port = not run.map.area
	var still = c.options.values.reduced_motion
	var quiet = c.options.values.low_flash
	var t = 0.0 if still else c.clock
	var angle = Vector2.UP.angle_to(run.wing_face)
	var span = SPAN[id]-(6 if run.guard else 0)
	var basis = Transform2D(angle,p).scaled_local(Vector2.ONE*(span*.01))
	var speed = 0.0 if still else clampf(run.speed.length()/310,0,1.3)
	if run.formation.crossing() and not still:
		speed = 1.53
	var tint = Color.WHITE if hp>.4 else Color("ffb397")
	c.halo(p,52,Color(INK,.87))
	var sheltered = run.guard and run.wing.distance_to(run.pos)<98
	if not at_port and (sheltered or run.wing_guard>0):
		cover(c,p,hero,t,sheltered and run.shield>0,run.wing_guard<=0 and run.shield<=0)
	Art.chassis(c,basis.translated(Vector2(5,8)),id,grade,SHADOW)
	exhaust(c,basis,id,speed,t,hp<=.4,quiet)
	Art.chassis(c,basis,id,grade,tint)
	var h = run.formation
	for sx in [-1,1]:
		var socket = NOZZLES[id]*Vector2(sx,1)
		var accent = RED if hp<=.4 and sx<0 else Art.COLORS[id]
		c.halo(socket,18,Color(accent,.81))
		c.draw_circle(socket,3.2,Art.WHITE,true,-1,true)
		# The ship can already be moving away from its firing position.
		# Leave a matching glow on the barrels or the two medical pods.
		if h.clock>0 and h.pilot==id and not run.guard:
			var tip = EMITTERS[id]*Vector2(sx,1)
			if id==0:
				tip.y -= grade*2.5
			var light = smoothstep(0,.81,h.clock/h.duration)*(.55 if quiet else 1.)
			c.halo(tip,24,Color(Art.COLORS[id],light))
			c.draw_circle(tip,4,Color(Art.WHITE,light),true,-1,true)
	c.draw_set_transform(Vector2.ZERO)
	if not at_port and p.distance_squared_to(hero)>32*32:
		status(c,p,hero,hp,grade)

static func promotion(c,s,f,still,quiet,d):
	var run = c.run
	if not run.record.enlisted() or run.record.escort!=s.wingmate:
		return
	var p = run.wing+d
	var amount = smoothstep(0,.26,f)
	var radius = 47 if still else 40+22*(1-f)
	for i in 4:
		var a = i*PI*.5
		c.draw_arc(p,radius,a+.12,a+1.41,17,Color(GOLD,amount*.72),2.3,true)
	var side = -1 if p.x<run.pos.x+d.x else 1
	for i in s.grade+1:
		var q = p+Vector2(side*(radius+6),s.grade*5-i*11)
		var points = PackedVector2Array([q+Vector2(-10,5),q-Vector2(0,2),q+Vector2(10,5)])
		c.draw_polyline(points,Color(INK,amount),6,true)
		c.draw_polyline(points,Color(GOLD,amount),3,true)
		if not quiet:
			c.halo(q,27,Color(GOLD,.39*amount))

static func breakup(c,p,s,f,quiet):
	var id = s.wingmate
	var basis = Transform2D(Vector2.UP.angle_to(s.axis),p).scaled_local(Vector2.ONE*(SPAN[id]*.01))
	var u = 1-f*f
	var tint = Color("ffd1a2").lerp(Color("542d35"),u)
	tint.a = smoothstep(0,.64,f)
	for side in [-1,1]:
		var plate = basis.translated_local(Vector2(48*side,-61)*u).rotated_local(-1.65*u*side)
		c.draw_set_transform_matrix(plate)
		c.draw_mesh(Art.Panels.plate(id,s.grade,side),null,Transform2D.IDENTITY,tint)
		var port = NOZZLES[id]*Vector2(side,1)
		var piece = basis.translated_local(port+Vector2(73*side,51)*u).rotated_local(u*side*4)
		Art.piece(c,piece,Art.DRIVE,Vector2(42,52),tint)
		var heat = (.39 if quiet else .84)*f
		c.halo(Vector2.ZERO,36,Color(GOLD,heat))
		c.draw_line(Vector2(-7,2),Vector2(6,3),Color(Art.WHITE,heat),2,true)
	c.draw_set_transform(Vector2.ZERO)
