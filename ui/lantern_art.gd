extends RefCounted

# Reuse the convoy's civilian silhouettes both in the rescue and at port.
const Textures = preload("res://world/textures.gd")
const Sector = preload("res://world/rogue_map.gd")
const Freight = preload("res://world/convoy.gd")
const Fleet = preload("res://world/campaign.gd")
const POD = Rect2(782,130,317,349)
const MEDICAL = Rect2(135,0,367,627)
const MINT = Color("61ffd0")
const SEA = Color("25c2b3")
const HOT = Color("ff9743")
const INK = Color("03121e")
const IVORY = Color("ecfffb")
const SIGHT = Rect2(-200,-200,1840,1300)

static func warm(area):
	if area==Sector.PORT:
		Textures.request([Fleet.CONVOY,Freight.ART])
	else:
		Textures.request([Freight.ART if area==Sector.CINDER else Fleet.CONVOY])

static func cross_mark(c,p,r,alpha=1.0):
	c.draw_circle(p,1.48*r,Color(INK,.94*alpha),true,-1,true)
	c.draw_arc(p,1.48*r,0,TAU,30,Color(MINT,.84*alpha),1.5,true)
	for axis in [Vector2.RIGHT,Vector2.UP]:
		c.draw_line(p-axis*r,p+axis*r,Color(MINT,alpha),r*.64,true)

static func craft(c,area,p,height,angle,alpha=1.0):
	var tug = area==Sector.CINDER
	var source = Freight.SPRITES[2] if tug else MEDICAL if area==Sector.MERCY else POD
	var atlas = Textures.fetch(Freight.ART if tug else Fleet.CONVOY)
	var size = source.size*(height/source.size.y)
	var dest = Rect2(-size*.5,size)
	c.draw_set_transform(p+Vector2(4,7)*alpha,angle)
	c.draw_texture_rect_region(atlas,dest,source,Color(INK,.87*alpha))
	c.draw_set_transform(p,angle)
	c.draw_texture_rect_region(atlas,dest,source,Color(Color.WHITE,alpha))
	var lamp = Vector2(0,-.38*height)
	c.halo(lamp,height*.33,Color(SEA,.85*alpha))
	c.draw_circle(lamp,clampf(height*.038,1.25,3.5),Color(IVORY,alpha),true,-1,true)
	if area==Sector.MERCY:
		cross_mark(c,Vector2(0,.03*height),height*.095,alpha)
	c.draw_set_transform(Vector2.ZERO)

static func port(c,m,d):
	var record = c.run.record.lantern
	var hover = 0
	for area in record.AREAS:
		if not record.saved(area):
			continue
		var p = d+Vector2(-242+62*(area-1),10)
		c.halo(p,42,Color(SEA,.44))
		craft(c,area,p,35 if area==Sector.DRIFT else 45,0)
		c.draw_line(p+Vector2(-10,25),p+Vector2(10,25),MINT,1.8,true)
		if not c.controller and c.mouse.distance_to(p)<31:
			hover = area
		elif hover==0 and (c.run.pos+d).distance_to(p)<31:
			hover = area
	if hover and c.hud.panel=="":
		var plate = Rect2(d+Vector2(-341,-114),Vector2(322,70))
		var x = d.x-242+62*(hover-1)
		c.line(x,plate.end.y,x,d.y-19,MINT,1.6)
		c.cut_panel(plate,MINT,7)
		c.cut_panel(plate.grow(-1.5),INK,6)
		var name = m.CALLS[hover].get_slice("    /    ",0)
		c.caption(plate.position.x+14,plate.position.y+26,name.to_upper()+"    /    EXPLORE",16,MINT)
		c.label(plate.position.x+14,plate.position.y+53,m.PERKS[hover],17,IVORY,true)

static func field(c,p,r,t):
	c.draw_circle(p,r,Color(SEA,.095),true,-1,true)
	c.draw_arc(p,r,0,TAU,96,Color(INK,.85),6,true)
	c.draw_arc(p,r,0,TAU,96,Color(MINT,.53),1.6,true)
	var strength = .76 if c.options.values.low_flash else .75+.22*sin(t*2.8)
	for i in 4:
		var angle = i*PI*.5+.16*t
		c.draw_arc(p,r,angle-.45,angle+.45,26,Color(MINT,strength),3,true)
		var v = Vector2.from_angle(angle)
		c.halo(p+v*r,18,Color(SEA,.42))
		c.draw_line(p+v*(r-7),p+v*(r+4),IVORY,2,true)

static func drift(c,m,d,t):
	for i in m.PODS.size():
		var p = m.PODS[i]+d
		if not SIGHT.has_point(p) or c.run.record.lantern.marked(Sector.DRIFT,i):
			continue
		c.halo(p,89,Color(SEA,.32))
		field(c,p,m.POD_RADIUS,t+i)
		var lean = .21*sin(t*1.25+i*1.4)
		craft(c,Sector.DRIFT,p+Vector2(0,lean*13),59,lean)
		cross_mark(c,p+Vector2.UP*m.POD_RADIUS,9)

static func beam(c,m,p):
	# Clip the damage-free warning to the tug's protection field. Its angle,
	# width and locked offset are exactly those used by the encounter.
	c.draw_set_transform(p,m.normal.angle())
	var radius = m.COVER-1
	var left = maxf(-radius,m.beam_offset-m.BEAM)
	var right = minf(radius,m.beam_offset+m.BEAM)
	var hull = PackedVector2Array()
	for side in [-1,1]:
		for i in 19:
			var x = lerpf(left,right,(i if side<0 else 18-i)/18.0)
			hull.append(Vector2(x,side*sqrt(maxf(0,radius*radius-x*x))))
	var f = clampf(m.cut_time/m.CUT_TIME,0,1)
	c.draw_colored_polygon(hull,Color("41191fc0"))
	c.draw_colored_polygon(hull,Color(HOT,.14+.25*f))
	for x in [left,right,m.beam_offset]:
		var y = sqrt(maxf(0,radius*radius-x*x))
		if x==m.beam_offset:
			c.draw_dashed_line(Vector2(x,-y),Vector2(x,y),Color(HOT,.9),2.3,9,true)
			for side in [-1,1]:
				c.line(x,side*y,x,side*y*(1-f),IVORY,3)
				c.halo(Vector2(x,side*y*(1-f)),21,Color(HOT,.8))
		else:
			c.line(x,-y,x,y,HOT,2)
	c.draw_set_transform(Vector2.ZERO)

static func cinder(c,m,d,t):
	var p = m.TUG+d
	if not SIGHT.has_point(p):
		return
	field(c,p,m.COVER,t)
	c.halo(p,101,Color(SEA,.34))
	# Three rivets on the rim show which locks will stay released on return.
	var completed = c.run.record.lantern.progress(Sector.CINDER)
	for i in 3:
		var angle = -PI*.5+TAU*i/3
		var v = Vector2.from_angle(angle)
		var bolt = p+v*m.COVER
		var color = MINT if i<completed else HOT if i==completed else c.STEEL
		c.draw_line(p+v*43,p+v*(m.COVER-12),Color(color,.35),2,true)
		c.draw_circle(bolt,13,INK,true,-1,true)
		c.draw_arc(bolt,11,0,TAU,6,color,2,true)
		c.draw_circle(bolt,4,color,true,-1,true)
	if m.cutting:
		beam(c,m,p)
		var point = m.target(c)+d
		if point.distance_to(c.run.pos+d)>38:
			c.halo(point,45,Color(MINT,.45))
			cross_mark(c,point,10)
	craft(c,Sector.CINDER,p,101,.03*sin(2*t))

static func mercy(c,m,d,t):
	var p = m.shuttle(m.transit)+d
	var dock = m.LANE.back()+d
	if not SIGHT.has_point(p) and not SIGHT.has_point(dock) and not SIGHT.has_point((p+dock)*.5):
		return
	var f = fposmod(t*.52,1.0)
	for i in 15:
		var step = (i+f)*.2
		if step<=m.transit:
			continue
		var point = m.shuttle(step)+d
		var v = point.direction_to(m.shuttle(step+.08)+d)
		var side = v.orthogonal()*7
		var arrow = PackedVector2Array([point-side-v*6,point,point+side-v*6])
		c.draw_polyline(arrow,INK,5,true)
		c.draw_polyline(arrow,Color(MINT,.83),2,true)
	cross_mark(c,dock,13)
	field(c,p,m.TETHER,t)
	if m.linked:
		var pilot = c.run.pos+d
		c.draw_line(p,pilot,Color(MINT,.7),2,true)
		c.halo(p.lerp(pilot,f),17,Color(IVORY,.65))
		for x in [-18,18]:
			c.halo(p+Vector2(x,-45),27,Color(c.AQUA,.67))
	craft(c,Sector.MERCY,p,92,PI-.13*sin(PI*m.transit))

static func departure(c,d,launch,f):
	var area = launch.area
	var dir = Vector2.DOWN if area==Sector.MERCY else Vector2.UP
	var p = launch.pos+d
	if not c.options.values.reduced_motion:
		var end = p+dir*214*f*f
		c.draw_line(p,end,Color(SEA,.4*(1-f)),7,true)
		c.draw_line(p,end,Color(IVORY,.9*(1-f)),2,true)
		p = end
	c.halo(p,66,Color(MINT,.5*(1-f)))
	craft(c,area,p,(59 if area==Sector.DRIFT else 94)*(1-.63*f),PI if dir.y>0 else 0,1-f)

static func paint(c,m):
	var area = c.run.map.area
	var d = c.offset()
	if area==Sector.PORT:
		port(c,m,d)
		return
	if c.run.record.lantern.active(area):
		var t = 0.0 if c.options.values.reduced_motion else c.clock
		match area:
			Sector.DRIFT: drift(c,m,d,t)
			Sector.CINDER: cinder(c,m,d,t)
			Sector.MERCY: mercy(c,m,d,t)
	for launch in m.departures:
		departure(c,d,launch,launch.age/m.LAUNCH_TIME)
