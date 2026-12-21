extends RefCounted

const Art = preload("res://ui/bridge_art.gd")
const Craft = preload("res://ui/pursuit_craft.gd")
const Signals = preload("res://ui/pursuit_signals.gd")
const Sector = Art.Sector
const Bridge = preload("res://world/bridge.gd")
const MINT = Art.MINT
const INK = Art.INK

static func vent(area):
	return Vector2(0,-44) if area==Sector.CINDER else Vector2.ZERO

static func exhaust(c,area,basis,e,still,exposed):
	var span = 21 if area==Sector.CINDER else 17
	var color = Art.GLOW[area].lerp(c.ORANGE,.56 if e.enraged else 0.0)
	var power = 23 if still else 37+sin(e.age*26)*3
	if exposed:
		power = 8
	elif e.rush>0:
		power = 47 if still else 131
	c.draw_set_transform_matrix(basis)
	for side in [-1,1]:
		var outlet = Vector2(span*side,-70)
		Craft.jet(c,outlet,Vector2.UP*power,9,color,c.ICE)
	if e.enraged and not exposed:
		for side in [-1,1]:
			Craft.jet(c,Vector2(50*side,-23),Vector2(side*12,-power*.83),7,c.ORANGE,c.ICE)

static func armored(c,e,k,t):
	# The edge ticks mark the actual rear cone. The mint wedge starts
	# outside the collision test's central hub, even if a ship is under him.
	var flank = Bridge.vulnerable(c.run.pos,e)
	var strength = 1.0 if flank else .79
	var fire = vent(Sector.CINDER)
	var a = -PI*.5+Bridge.VENT
	var b = PI*1.5-Bridge.VENT
	c.draw_arc(Vector2.ZERO,89,a,b,72,INK,8,true)
	c.draw_arc(Vector2.ZERO,89,a,b,72,Art.BRASS,3,true)
	c.draw_arc(Vector2.ZERO,86,a,b,72,Color(c.ORANGE,.31),12)
	for angle in [a,b]:
		var ray = Vector2.from_angle(angle)
		c.draw_line(ray*Bridge.HUB,ray*119,Color(MINT,.68),2,true)
		c.draw_line(ray*83,ray*94,c.ICE,5,true)
	var arc = 1.5+.74*sin(t*3.7)
	c.draw_arc(Vector2.ZERO,89,arc-.34,arc+.34,17,c.ICE,2.4,true)
	c.draw_arc(Vector2.ZERO,89,b,TAU+a,36,Color(MINT,.85*strength),2,true)
	var depth = 111-Bridge.HUB
	c.draw_arc(Vector2.ZERO,111-depth*.5,b,TAU+a,33,Color(MINT,.23 if flank else .096),depth)
	c.halo(fire,58,Color(MINT,.38+.39*k))
	c.draw_arc(fire,28,0,TAU,42,INK,5,true)
	c.draw_arc(fire,28,0,TAU,42,MINT,2.9,true)
	for i in 3:
		var axis = Vector2.UP.rotated((i-1)*.61)
		var r = (95 if flank else 103)+sin(t*4)*4
		Signals.chevron(c,axis*r,-axis,8,Color(MINT,strength))

static func shield(c,t):
	# Blue glass reads differently from Krail's solid brass bow and
	# the green opening inside Voss's sweep.
	var p = Vector2.ZERO
	c.draw_circle(p,84,Color(c.AQUA,.094))
	c.draw_arc(p,84,0,TAU,64,Color(INK,.68),4)
	for i in 8:
		var a = PI*.25*i
		var strength = .79+.16*sin(t*3-i*.785)
		c.draw_arc(p,84,a+.027,a+.759,14,Color(c.AQUA,strength),2.5,true)
		c.draw_arc(p,80,a+.038,a+.748,14,Color(c.AQUA,.17),7)
		c.draw_arc(p,84,a+.028,a+.15,4,c.ICE,2,true)

static func breach(c,area,remaining,t):
	var p = vent(area)
	c.halo(p,74,Color(MINT,.82))
	var span = 28 if area==Sector.CINDER else 33
	c.draw_circle(p,span,Color(INK,.56),true,-1,true)
	c.draw_circle(p,9+2*sin(13*t),c.ICE,true,-1,true)
	c.draw_arc(p,span,0,TAU,54,MINT,3,true)
	for i in 4:
		var axis = Vector2.from_angle(t*.49+i*PI*.5)
		Signals.chevron(c,p+axis*(span-6),-axis,7,MINT)
		var a = i*PI*.5
		c.draw_arc(Vector2.ZERO,87,a+.14,a+1.43,27,INK,6,true)
		c.draw_arc(Vector2.ZERO,87,a+.14,a+1.43,27,Color(MINT,.89),2.6,true)
	if remaining<.3:
		c.draw_arc(p,span+5,0,TAU*remaining/.3,49,c.ICE,2.1,true)

static func gun(c,area,k,t,frame,still):
	# Voss's lenses traverse on separate mountings. The chassis keeps
	# its bearing as each lens tracks the ray it will fire.
	var ink = Art.GLOW[area]
	var point = Vector2(0,13) if area==Sector.CINDER else Vector2.ZERO
	c.halo(point,36+k*24,Color(ink,.44+.41*k))
	if area==Sector.COURT:
		for h in c.run.bridge.fields:
			if h.kind!="sweep":
				continue
			var carriage = Transform2D(Vector2.DOWN.angle_to(h.axis),frame.origin)
			Art.part(c,carriage.translated_local(Vector2(0,57)),Art.PART[area],Vector2(28,56),Color.WHITE)
			c.halo(Vector2(0,17),24+19*k,Color(ink,.84))
		c.draw_set_transform_matrix(frame)
	var wave = 0.0 if still else 1.41*sin(t*5)
	c.draw_circle(point,2.6+6*k+wave,c.ICE,true,-1,true)

static func meter_pos(p,pilot):
	var offset = 111 if p.y>pilot.y else -111
	var candidate = p+Vector2(0,offset)
	if candidate.y<184 or candidate.y>787:
		candidate = p-Vector2(0,offset)
	if absf(candidate.x-pilot.x)<105 and absf(candidate.y-pilot.y)<61:
		candidate = p+Vector2(154 if p.x>pilot.x else -154,0)
	return candidate

static func health(c,e,p,exposed):
	var q = meter_pos(p,c.run.pos+c.offset()).round()
	var ink = MINT if exposed else c.RED if e.enraged else Art.BRASS
	c.cut_panel(Rect2(q-Vector2(56,5),Vector2(112,10)),INK,4)
	c.meter(q.x-51,q.y-2,102,e.hp/float(e.max),ink,4)
	c.draw_line(q+Vector2(0,-4),q+Vector2(0,4),INK,3)
	c.draw_line(q+Vector2(0,-4),q+Vector2(0,-1),Color.WHITE,1)

static func paint(c,e,p):
	var area = c.run.map.area
	var scene = c.run.bridge
	var still = c.options.values.reduced_motion
	var quiet = c.options.values.low_flash
	var t = 0.0 if still else e.age
	var exposed = scene.exposed>0
	var active = scene.active
	var k = clampf(1.0-e.windup/e.duration,0,1) if e.windup>0 else 0.0
	if scene.fields and scene.fields[0].live:
		k = 1.0
	var frame = Transform2D(Vector2.DOWN.angle_to(e.aim),p)
	var accent = Art.GLOW[area]
	c.halo(p,153,Color(INK,.92))
	c.halo(p,139,Color(accent,.42 if active else .27))
	Art.frame(c,frame.translated(Vector2(10,14)),area,Color("010618cf"))
	exhaust(c,area,frame,e,still,exposed)
	var tint = Color(1.78,1.59,1.54) if e.flash>0 and not quiet else Color.WHITE
	Art.body(c,frame,area,scene.stage,k,t,tint)
	if exposed:
		breach(c,area,scene.exposed,t)
	else:
		gun(c,area,k,t,frame,still)
		if scene.armor:
			armored(c,e,k,t)
		elif scene.screen:
			shield(c,t)
	c.draw_set_transform(Vector2.ZERO)
	if active:
		health(c,e,p,exposed)

static func breakup(c,p,s,f,quiet):
	# Rivets let go in pairs. The wing assemblies tumble first, then
	# the core falls through the fuselage and the halves peel apart.
	var area = s.ace
	var frame = Transform2D(Vector2.DOWN.angle_to(s.axis),p)
	var travel = 1-f*f
	var burn = maxf(0,travel-.18)
	var tint = Color("fff3cf").lerp(Color("35263e"),travel)
	tint.a = smoothstep(.04,.67,f)
	var texture = Art.Textures.fetch(Art.SHEETS[0])
	var source = Art.source(Vector2i(0,Art.FRAME[area]),texture.get_size())
	source.size.x *= .5
	for side in [-1,1]:
		var shift = Vector2(side*102,68)*burn
		c.draw_set_transform_matrix(frame.translated_local(shift).rotated_local(-side*burn))
		var rect = Rect2(-82 if side<0 else 0,-82,82,164)
		c.draw_texture_rect_region(texture,rect,source,tint)
		source.position.x += source.size.x
		var socket = Vector2(side*(51+105*travel),9-140*travel)
		var plate = frame.translated_local(socket).rotated_local(side*travel*2.11)
		Art.part(c,plate,Art.PART[area],Art.MODULE_SIZE[area],tint)
	var core = frame.translated_local(vent(area)+Vector2(0,31)*travel).rotated_local(2.34*travel)
	Art.part(c,core,Art.CORE[area],Vector2.ONE*(78-36*travel),tint)
	if not quiet:
		c.halo(Vector2.ZERO,79,Color(Art.GLOW[area],.75*f))
	c.draw_set_transform(Vector2.ZERO)
