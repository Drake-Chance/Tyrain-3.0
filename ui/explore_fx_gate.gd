extends RefCounted

# Stellar gates use the same gold diamond here and on the flight chart.
# Blue rings are local routes, with no destination preview.
const GOLD = Color("ffb856")
const CORAL = Color("ff7c77")
const RIM = Color("111627")
const CRYSTAL = [Color("73cfff"),Color("ff8454"),Color("77ffdb")]

static func color(c,site):
	return CORAL if site.get("locked",false) else c.GREEN if site.get("completed",false) else GOLD

static func diamond(c,p,r,tint):
	var h = Vector2(r,0)
	var v = Vector2(0,r)
	c.draw_polyline(PackedVector2Array([p-v,p+h,p+v,p-h,p-v]),tint,2,true)
	c.draw_circle(p,r*.25,tint,true,-1,true)
	for axis in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		c.draw_line(p+axis*r*1.28,p+axis*r*1.8,tint,1.7,true)

static func beacon(c,p):
	# Undiscovered contacts have only their bearing, no label or hit target.
	var t = 0.0 if c.options.values.reduced_motion else c.clock
	var strength = .66+.25*sin(3*t)
	c.halo(p,58,Color(GOLD,.54*strength))
	c.draw_line(p-Vector2(42,0),p+Vector2(42,0),Color(GOLD,.34*strength),1,true)
	c.halo(p,20,Color(GOLD,strength))
	diamond(c,p,7,Color(c.ICE,strength))

static func destination(c,site):
	match site.route:
		"story": return "res://assets/chapters.png"
		"frontier": return c.Frontier.MAPS[site.index]
		"secret": return c.TERRAIN[site.sector]
		"hunt": return "res://assets/carriers.png"
		"vault","hive": return "res://assets/depths.png"
	return c.SECTORS

static func aperture(c,p,site,t,locked):
	# Clip the actual destination to a circular disk. Zoom inward in step
	# with its plasma filaments, leaving the aircraft and UI in screen space.
	var zone = clampi(site.sector,0,2)
	var texture = destination(c,site)
	var center = Vector2((zone+.5)/3.0,.5)
	var crop = Vector2(.156,.464)
	var glow = CRYSTAL[zone]
	match site.route:
		"story":
			center = Vector2(.6,(zone+.5)/3.0)
			crop = Vector2(.156,.156)
		"frontier","secret":
			center = Vector2(.5,.5)
			crop = Vector2(.47,.264)
			if site.route=="frontier":
				glow = c.Frontier.LIGHTS[site.index]
		"hunt","vault","hive":
			crop = Vector2(.154,.232)
			if site.route=="hive":
				glow = Color("cc7dff")
	var points = PackedVector2Array()
	var uvs = PackedVector2Array()
	var breath = .92+.065*cos(t*2)
	for i in 48:
		var unit = Vector2.from_angle(i*TAU/48)
		points.append(p+unit*49)
		uvs.append(center+unit*crop*breath)
	c.draw_colored_polygon(points,Color("5e454e") if locked else Color.WHITE,uvs,c.Textures.fetch(texture))
	if locked:
		c.draw_circle(p,48,Color("20061475"),true,-1,true)
		for x in [-1,1]:
			c.line(p.x+x*33,p.y-32,p.x-x*33,p.y+32,Color("ef715581"),5)
		return
	c.ring(p.x,p.y,46,Color(glow,.6),6)
	c.halo(p,55,Color(glow,.33))
	for i in 4:
		var k = fposmod(t*.5+i*.25,1.0)
		var angle = i*PI*.5+t*.76
		c.draw_arc(p,49-36*k,angle,angle+1.9+1.5*k,26,Color(glow.lightened(.38),.83*(1-k)),2.4-1.1*k,true)
	c.halo(p,26,Color("fbfaffb0"))
	c.line(p.x-13,p.y,p.x+13,p.y,Color(c.ICE,.78),1.2)
	c.line(p.x,p.y-7,p.x,p.y+7,c.ICE,1.4)

static func collar(c,p,tint,t,hot,locked):
	var light = tint.lightened(.56)
	c.ring(p.x,p.y,50,RIM,6)
	c.ring(p.x,p.y,49,tint,2)
	for i in 4:
		var angle = i*PI*.5
		var phase = angle+.24+t*.18
		c.draw_arc(p,54,phase,phase+.96,20,Color(light,.81),2,true)
		c.draw_arc(p,76,angle+.24,angle+1.33,28,Color(tint,.51 if hot else .32),1.2,true)
		for j in 5:
			var a = Vector2.from_angle(angle+.785+(j-2)*.086)
			c.draw_line(p+a*74,p+a*(80 if j==2 else 76),tint,1.7,true)
		c.draw_set_transform(p,angle)
		c.poly([52,0,71,-12,95,0,71,12],RIM)
		c.poly([54,0,71,-9,90,0,71,9],tint)
		c.poly([60,0,71,-6,84,0,71,6],RIM)
		c.poly([64,0,71,-3,79,0,71,3],light)
		c.halo(Vector2(71,0),24,Color(tint,.57))
		c.draw_set_transform(Vector2.ZERO)
	if locked:
		return
	for i in 28:
		var depth = fposmod(i*.38+t*(.29+(i%4)*.085),1.0)
		var unit = Vector2.from_angle(i*2.40+t*.27)
		var point = p+unit*(132-77*depth)
		c.draw_line(point,point+unit*(2+depth*8),Color(light,depth*.71),1.25,true)
		if i%4==0:
			c.halo(point,8,Color(tint,depth))

static func tag(c,site,r,tint,hot):
	var locked = site.get("locked",false)
	var cleared = site.get("completed",false)
	var text = "STARGATE   /   LOCKED" if locked else "STARGATE   /   CLEARED" if cleared else "STARGATE"
	var x = r.position.x
	var y = r.position.y
	c.cut_panel(r.grow(2),c.INK)
	c.cut_panel(r,c.ICE if hot else Color(tint,.85))
	c.cut_panel(r.grow(-1.5),Color("142133") if hot else Color("06101bf7"))
	c.halo(Vector2(x+30,y+28),31,Color(tint,.28))
	diamond(c,Vector2(x+30,y+28),10,tint)
	c.caption(x+57,y+21,text,16,tint)
	var size = 19
	while size>14 and c.bold.get_string_size(site.title,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>r.size.x-65:
		size -= 1
	c.label(x+55,y+43,site.title,size,c.ICE,true,r.size.x-61)

static func ring_art(c,p,tint,t,hot,locked,site):
	var glow = .68 if hot else .48
	c.halo(p,186,Color(tint,glow+.09*sin(t*2)))
	c.draw_set_transform(p,PI*.25)
	c.View.sprite(c,3,Vector2.ZERO,160,Color("d79887") if locked else Color.WHITE)
	c.draw_set_transform(Vector2.ZERO)
	aperture(c,p,site,t,locked)
	collar(c,p,tint,t,hot,locked)

static func paint(c,site,p,rect,hot):
	var tint = color(c,site)
	var t = 0.0 if c.options.values.reduced_motion else c.clock
	ring_art(c,p,tint,t,hot,site.get("locked",false),site)
	tag(c,site,rect,tint,hot)
