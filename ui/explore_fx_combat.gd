extends RefCounted

const Tactics = preload("res://world/rogue_tactics.gd")
const Craft = preload("res://ui/pursuit_craft.gd")
const Flagship = preload("res://ui/bridge_craft.gd")
const Convoy = preload("res://ui/convoy_craft.gd")
const TideArt = preload("res://ui/tide_art.gd")
const TideSignals = preload("res://ui/tide_signals.gd")
const WAR = Color("ff655c")
const AMBER = Color("ffc060")
const MAGENTA = Color("ff5c97")
const SIGHT = Rect2(-165,-165,1770,1230)

# Project from the actual locked bearing to the first blocking bulkhead.
# A charging ship needs its full hull clearance, unlike a bullet.
static func intercept(map,p,axis,length,radius):
	var bounds = map.bounds.grow(-radius)
	for n in 2:
		if axis[n]<0:
			length = minf(length,(bounds.position[n]-p[n])/axis[n])
		elif axis[n]>0:
			length = minf(length,(bounds.end[n]-p[n])/axis[n])
	# Intersect distance intervals for both axes of each expanded wall.
	for wall in map.walls:
		var r = wall.grow(radius)
		var near = 0.0
		var far = length
		for n in 2:
			if is_zero_approx(axis[n]):
				if p[n]<r.position[n] or p[n]>r.end[n]:
					far = -1
					break
				continue
			var a = (r.position[n]-p[n])/axis[n]
			var b = (r.end[n]-p[n])/axis[n]
			near = maxf(near,minf(a,b))
			far = minf(far,maxf(a,b))
			if near>far:
				break
		if near<=far:
			length = near
	return p+axis*length

static func charge_lane(c,p,q,r,k,ace):
	var dir = p.direction_to(q)
	var normal = dir.orthogonal()
	c.draw_line(p,q,Color(WAR,(.19 if ace else .09)+.08*k),r*2,true)
	for side in [-1,1]:
		var offset = normal*r*side
		if ace:
			c.draw_line(p+offset,q+offset,Color(c.INK,.83),6,true)
		c.draw_line(p+offset,q+offset,Color(AMBER,.98 if ace else .66),3 if ace else 1.6,true)
		if ace and not c.options.values.reduced_motion:
			var point = p.lerp(q,k)+offset
			c.halo(point,30,Color(AMBER,.8))
			c.draw_line(point,point-dir*24,c.ICE,3,true)
	c.draw_arc(q,r,dir.angle()-.5*PI,dir.angle()+.5*PI,33,Color(AMBER,.84 if ace else .76),4 if ace else 2,true)
	var steps = maxi(1,floori(p.distance_to(q)/52))
	for i in steps:
		var amount = float(i+1)/steps
		var start = p.lerp(q,amount)
		var left = start-dir*12+normal*15
		var right = start-dir*12-normal*15
		var tint = Color(c.ICE if k>=amount else AMBER,.8)
		c.draw_polyline(PackedVector2Array([left,start,right]),tint,3,true)

static func warning(c,e,d):
	var p = e.pos+d
	var site = e.get("tide",-1)
	var dredge = site==3
	if e.rush>0:
		var axis = -e.aim
		if (e.ace>=0 or dredge) and e.touch<=0:
			var remaining = Tactics.RUSH_RANGE*(e.rush/Tactics.RUSH_TIME)
			var end = intercept(c.run.map,e.pos,e.aim,remaining,e.radius)+d
			if p.distance_to(end)>2:
				charge_lane(c,p,end,e.radius+14,1.0,true)
		if dredge:
			# Its four exhausts move with the articulated engine pontoons.
			return
		for side in [-1,1]:
			var socket = p+axis.orthogonal()*side*e.radius*.45
			c.draw_line(socket,socket+axis*86,Color(AMBER,.55),7,true)
			c.draw_line(socket,socket+axis*64,Color(c.ICE,.83),3,true)
	if e.windup<=0:
		return
	var k = 1-e.windup/e.duration
	var rush = e.hint=="Rush"
	var lance = e.hint=="Lances"
	var reach = Tactics.RUSH_RANGE if rush else 936 if lance else clampf(e.pos.distance_to(c.run.pos)+62,210,680)
	var ink = AMBER if rush or e.ace>=0 else MAGENTA if lance else WAR
	for dir in e.rays:
		var tip = intercept(c.run.map,e.pos,dir,reach,e.radius if rush else 0)+d
		if tip.distance_squared_to(p)<1:
			continue
		if rush:
			charge_lane(c,p,tip,e.radius+14,k,e.ace>=0 or dredge)
			continue
		var strong = .68 if lance else .36 if e.rays.size()>6 else .48
		if site>=0:
			# Avoid losing the aiming line against the amber-lit gantries.
			c.draw_line(p,tip,Color(c.INK,.58),4.5,true)
			strong += .14
		c.draw_line(p,tip,Color(ink,strong*.27),9 if lance else 6,true)
		c.draw_line(p,tip,Color(ink,strong+.15*k),1.8,true)
		# One advancing tick on each live lane. It stops at the first wall.
		var point = p.lerp(tip,.61 if c.options.values.reduced_motion else .22+.76*k)
		c.draw_line(point,point-dir*15,Color(ink,.86),3,true)
	c.halo(p,e.radius*2,Color(ink,.45*k))
	if e.boss:
		if e.rays:
			c.draw_arc(p,e.radius+16,-PI*.5,-PI*.5+TAU*k,65,Color(ink,.95),3,true)
	elif dredge and c.run.tide.screen:
		c.draw_arc(p,e.radius-4,-PI*.5,-PI*.5+TAU*k,65,ink,2.8,true)
	elif e.ace<0:
		c.draw_arc(p,e.radius+8,-PI*.5,-PI*.5+TAU*k,46,Color(ink,.89),2.6,true)

static func laser(c,beam,d):
	var a = beam.a+d
	var b = beam.b+d
	if a==b:
		return
	var axis = a.direction_to(b)
	var side = axis.orthogonal()
	var k = clampf(1-beam.time/.96,0,1)
	# The 48px band corresponds to the collision test against pilot center.
	c.draw_line(a,b,Color(MAGENTA,.11+.13*k),48,true)
	for sign_x in [-1,1]:
		var offset = side*24*sign_x
		c.draw_line(a+offset,b+offset,Color(MAGENTA,.33+.22*k),1.6,true)
	if beam.live:
		c.draw_line(a,b,WAR,22,true)
		c.draw_line(a,b,AMBER,13,true)
		c.draw_line(a,b,Color(c.ICE,.55 if c.options.values.low_flash else 1.0),7,true)
		c.halo(b,50,Color(WAR,.74))
		return
	c.draw_line(a,b,MAGENTA,1.5+2*k,true)
	var t = 0.0 if c.options.values.reduced_motion else k*.34
	for i in 8:
		var point = a.lerp(b,fposmod(i*.125+t,1.0))
		var end = point+side*(18-12*k)
		c.draw_line(end,end-side*(36-24*k),Color(c.ICE,.84),1.8,true)

static func enemy(c,e,d):
	var p = e.pos+d
	if e.get("tide",-1)>=0:
		TideArt.status(c,e,p,d)
		return
	if e.get("dormant",false) and c.run.map.area==TideArt.Tide.ZONE:
		TideArt.sleeping_guard(c,e,p)
		return
	if e.freight:
		Convoy.carrier(c,c.run.convoy,d)
	elif e.guard_ship:
		Convoy.guard(c,e,p)
	elif e.boss:
		Flagship.paint(c,e,p)
	elif e.ace>=0:
		Craft.captain(c,e,p)
	elif e.escort>=0:
		Craft.wing(c,e,p)
	else:
		var actor = e.duplicate()
		actor.pos = p
		c.enemy_art(actor,0,false)
	if is_same(e,c.run.target) and e.engaged:
		var radius = e.radius+(21 if e.ace>=0 or e.boss or e.freight else 6)
		for i in 4:
			var a = (i+.5)*PI*.5
			c.draw_arc(p,radius,a-.24,a+.24,10,Color(c.AQUA,.8),2,true)
	if e.ace>=0 or e.escort>=0 or e.boss or e.freight or e.guard_ship:
		return
	if not e.elite:
		if e.engaged or e.hp<e.max:
			var y = p.y-e.radius-17
			c.box(p.x-23,y-1,46,6,c.INK)
			c.meter(p.x-22,y,44,e.hp/float(e.max),WAR,4)
		return
	var tint = WAR if e.enraged else AMBER
	if not Rect2(0,80,1440,726).has_point(p):
		return
	var x = clampf(p.x,109,1331)
	var spacing = e.radius+73
	var y = p.y-spacing
	var size = Vector2(208,49)
	var pilot = c.run.pos+d
	if y<115 or absf(x-pilot.x)<143 and absf(y-pilot.y)<65:
		y = p.y+spacing
	var rect = Rect2(Vector2(x,y)-size*.5,size)
	c.cut_panel(rect,Color(tint,.86),6)
	c.cut_panel(rect.grow(-1),Color("071223ef"),6)
	c.middle(x,y-5,e.title,16,c.ICE,true)
	var cue = "POD GUARD" if e.style=="Jailer" else e.style.to_upper()
	if e.windup>0:
		cue = e.hint.to_upper()
	elif e.rush>0:
		cue = "RUSH"
	if e.enraged:
		cue += "    /    OVERDRIVE"
	var text_width = c.SECTION_FONT.get_string_size(cue,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
	c.caption(x-round(text_width*.5),y+13,cue,16,tint)
	c.meter(x-98,y+19,196,e.hp/float(e.max),tint,5)

static func escort(c,d):
	var run = c.run
	if not run.record.enlisted():
		return
	var id = run.record.escort
	var p = run.wing+d
	var pilot = run.pos+d
	var hp = run.wing_hp/float(run.record.ROSTER[id][3])
	var alert = hp<=.3
	var color = WAR if alert else c.GREEN
	if run.guard:
		c.draw_line(p,pilot,Color(c.AQUA,.18),6,true)
		c.draw_line(p,pilot,Color(c.GREEN,.76),1.6,true)
	if run.guard or run.wing_guard>0:
		c.ring(p.x,p.y,32,Color(c.GREEN,.54),1.7)
		c.halo(p,46,Color(c.GREEN,.23))
	c.draw_set_transform(p,Vector2.UP.angle_to(run.wing_face))
	var rect = Rect2(-31,-31,62,62)
	var texture = c.Textures.fetch(c.Hull.LIVERY[[1,3,2][id]])
	c.draw_texture_rect(texture,Rect2(rect.position+Vector2(4,7),rect.size),false,Color("01020a98"))
	c.draw_texture_rect(texture,rect,false,Color("a0ffdd"))
	c.draw_set_transform(Vector2.ZERO)
	c.box(p.x-25,p.y+34,50,6,c.INK)
	c.meter(p.x-24,p.y+35,48,hp,color,4)

static func dash(c,d):
	if c.options.values.reduced_motion or not c.run.dash_trace:
		return
	var tint = AMBER if c.run.perfect_dash else c.AQUA
	var stream = PackedVector2Array()
	var glow = PackedColorArray()
	var edge = PackedColorArray()
	for i in c.run.dash_trace.size():
		var k = float(i+1)/c.run.dash_trace.size()
		stream.append(c.run.dash_trace[i]+d)
		glow.append(Color(tint,k*.42))
		edge.append(Color(c.ICE,k*.84))
	stream.append(c.run.pos+d)
	glow.append(Color(tint,.61))
	edge.append(c.ICE)
	c.draw_polyline_colors(stream,glow,22,true)
	c.draw_polyline_colors(stream,edge,4,true)
	var normal = c.run.dashed.orthogonal()*18
	for side in [-1,1]:
		c.draw_line(stream[0]+normal*side,stream[-1]+normal*side,Color(tint,.74),1.6,true)

static func rounds(c,d):
	var reduced = c.options.values.reduced_motion
	for b in c.run.rounds:
		if not SIGHT.has_point(b.pos+d):
			continue
		var shot = b.duplicate()
		shot.pos += d
		if b.has("origin"):
			shot.origin += d
		shot.tail = b.tail.map(func(p):return p+d)
		if b.bad:
			# Backlight hostile shells, especially over medical deck lighting.
			var ink = c.ammo_color(b)
			c.halo(shot.pos,19,Color(ink,.4))
			var n = b.v.normalized().orthogonal()
			for side in [-1,1]:
				c.draw_line(shot.pos+n*side*7,shot.pos+n*side*10,ink,1.9,true)
		c.round_art(shot,reduced,c.options.values.low_flash)

static func aim(c):
	if not c.focus or c.hud.panel!="":
		return
	var p = c.mouse
	for i in 4:
		var a = i*PI*.5
		var axis = Vector2.from_angle(a)
		c.draw_arc(p,14,a+.15,a+1.42,11,c.INK,4,true)
		c.draw_arc(p,14,a+.15,a+1.42,11,c.AQUA,1.7,true)
		c.draw_line(p+axis*10,p+axis*19,c.ICE,1.5,true)

static func paint(c,d):
	if c.run.map.area==TideArt.Tide.ZONE:
		TideSignals.paint(c,d,c.run.tide.fields)
	for e in c.run.enemies:
		if SIGHT.has_point(e.pos+d):
			warning(c,e,d)
	for e in c.run.enemies:
		if SIGHT.has_point(e.pos+d):
			enemy(c,e,d)
	escort(c,d)
	dash(c,d)
	for beam in c.run.beams:
		laser(c,beam,d)
	var ace = c.run.pursuit.leader
	if ace:
		Craft.title(c,ace,ace.pos+d)
	Convoy.title(c,c.run.convoy,d)
	rounds(c,d)
	aim(c)
