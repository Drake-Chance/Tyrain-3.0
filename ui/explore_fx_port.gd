extends RefCounted

const Freight = preload("res://world/convoy.gd")
const SERVICE = ["STORE   /   SELL","PARTS SHOP","BLIND LOTS","HIRE A WING","LAUNCH","INTEL   /   MAP"]
const COLORS = [Color("60e1ff"),Color("ffce70"),Color("d595ff"),Color("60edb9"),Color("ffb856"),Color("a1caff")]

static func berth(c,site):
	var out = Vector2(signf(site.pos.x)*78,signf(site.pos.y)*32)
	var size = Vector2(282,72) if site.to==4 else Vector2(244,68)
	return Rect2(site.pos+c.offset()+out-size*.5,size)

static func shuttle(c,p,angle,i):
	var source = Freight.SPRITES[i]
	var size = source.size*(60.0/source.size.y)
	var target = Rect2(-size*.5,size)
	var atlas = c.Textures.fetch(Freight.ART)
	c.draw_set_transform(p+Vector2(5,7),angle)
	c.draw_texture_rect_region(atlas,target,source,Color("010611a5"))
	c.draw_set_transform(p,angle)
	for x in [-4,4]:
		c.line(x,27,x,44,Color(c.AQUA,.37),2.8)
		c.line(x,27,x,37,Color(c.ICE,.72),1.1)
		c.halo(Vector2(x,30),11,Color(c.AQUA,.8))
	c.draw_texture_rect_region(atlas,target,source,Color("c9e8ff"))
	c.draw_set_transform(Vector2.ZERO)

static func rescue_berths(c):
	# The civilian flotilla grows as each of these empty landing pads fills.
	var record = c.run.record.lantern
	var p = c.CENTER+Vector2(-180,10)
	var strip = Rect2(p-Vector2(92,31),Vector2(184,62))
	c.cut_panel(strip.grow(3),Color("030818dd"),5)
	c.cut_panel(strip,Color("576675"),5)
	c.cut_panel(strip.grow(-2),Color("132132"),4)
	var atlas = c.Textures.fetch(c.View.ATLAS)
	var k = atlas.get_width()/1254.0
	c.draw_texture_rect_region(atlas,strip.grow(-3),Rect2(Vector2(109,235)*k,Vector2(381,121)*k),Color("95bade5c"))
	for area in record.AREAS:
		var center = p+Vector2(62*(area-2),0)
		var saved = record.saved(area)
		var ink = c.GREEN if saved else Color("c4ab83")
		for side in [-1,1]:
			var x = center.x+side*21
			c.box(x-1,center.y-23,2,46,Color(ink,.27))
			for y in [-25,23]:
				c.box(x-4,center.y+y,8,2,Color(ink,.82))
		if not saved:
			c.middle(center.x,center.y+6,"0"+str(area),16,Color(ink,.39),true)

static func dock(c,t):
	var p = c.CENTER
	for side in [-1,1]:
		c.outpost(p+Vector2(side*586,side*80),.82,side,0,t)
		c.rock(p+Vector2(-side*628,side*211),.64,side,0)
	c.halo(p,546,Color("50baff6c"))
	c.draw_arc(p,335,0,TAU,152,Color(c.AQUA,.3),1.7,true)
	c.View.sprite(c,0,p,707,Color("a8b9d3"))
	# Incoming cargo shuttles cruise the perimeter in both directions.
	for i in 3:
		var side = -1 if i==2 else 1
		var angle = side*t*(.128+.01*i)+[.92,3.58,2.94][i]
		var radius = 336 if i!=2 else 378
		var ship = p+Vector2.from_angle(angle)*radius
		c.draw_arc(p,radius,angle-.33*side,angle,16,Color(c.AQUA,.28),1.6,true)
		shuttle(c,ship,angle+PI if side==1 else angle,i)
	for i in 4:
		c.draw_set_transform(p,i*PI*.5)
		for side in [-1,1]:
			for n in 4:
				var point = Vector2(233+n*23,side*21)
				var k = .45+.23*sin(t*3-n*1.3)
				c.draw_circle(point,1.6,Color(c.ICE,k+.28))
				c.halo(point,15,Color(c.AQUA,k))
		c.draw_set_transform(Vector2.ZERO)
	rescue_berths(c)
	var tint = COLORS[4]
	for n in 3:
		var y = p.y-99-n*36-fposmod(t*36,36)
		var amount = 1-absf(p.y-166-y)/78
		var v = Vector2(p.x,y)
		c.halo(v,38,Color(tint,.31*amount))
		c.draw_polyline(PackedVector2Array([v+Vector2(-11,7),v,v+Vector2(11,7)]),Color(c.INK,amount),6,true)
		c.draw_polyline(PackedVector2Array([v+Vector2(-11,7),v,v+Vector2(11,7)]),Color(tint,amount),2.7,true)
	# The center of the docking hub is a landing pad, behind the player.
	c.draw_circle(p,55,Color("091934b0"),true,-1,true)
	for i in 8:
		var a = i*PI*.25
		c.draw_arc(p,55,a+.11,a+.68,14,Color(c.AQUA,.5),2,true)

static func glyph(c,p,index,ink):
	c.draw_set_transform(p)
	match index:
		0:
			c.draw_polyline(PackedVector2Array([Vector2(0,-17),Vector2(16,-9),Vector2(16,9),Vector2(0,17),
				Vector2(-16,9),Vector2(-16,-9),Vector2(0,-17)]),ink,2.3,true)
			for x in [-1,1]:
				c.line(16*x,-9,0,-1,ink,2.3)
			c.line(0,-1,0,17,ink,2.3)
			c.line(-8,-13,8,-5,ink,3.5)
		1:
			c.poly([7,-16,-1,-12,-2,-4,-15,9,-15,14,-10,17,3,3,11,2,16,-6,8,-4,5,-7],ink)
			c.draw_circle(Vector2(-10,11),1.7,c.INK)
		2:
			c.draw_rect(Rect2(-14,-14,28,28),ink,false,2.4,true)
			for x in [-7,7]:
				for y in [-7,7]:
					c.draw_circle(Vector2(x,y),2.4,ink,true,-1,true)
			c.draw_circle(Vector2.ZERO,2.4,ink,true,-1,true)
		3:
			for x in [-1,1]:
				c.poly([x*7,-2,x*13,-7,x*20,10,x*12,7,x*8,8],ink)
			c.poly([0,-19,-7,6,0,3,7,6],ink)
			c.line(-9,11,0,16,ink,2.7)
			c.line(9,11,0,16,ink,2.7)
		4:
			c.poly([0,-21,-16,10,0,4,16,10],ink)
			for side in [-1,1]:
				c.line(0,10,side*12,15,ink,3)
				c.line(0,16,side*8,19,ink,2)
		5:
			c.draw_polyline(PackedVector2Array([Vector2(-13,-16),Vector2(4,-16),Vector2(13,-7),
				Vector2(13,16),Vector2(-13,16),Vector2(-13,-16)]),ink,2.3,true)
			c.line(-7,-8,1,-8,ink,2.4)
			for y in [0,7]:
				c.line(-7,y,7,y,ink,2.4)
	c.draw_set_transform(Vector2.ZERO)

static func service(c,site,r,hot):
	var index = site.to
	var primary = index==4
	var tint = COLORS[index]
	var ink = c.INK if primary else tint
	var p = r.get_center()
	var x = r.position.x
	var y = r.position.y
	if hot or primary:
		c.halo(p,172,Color(tint,.36))
	c.cut_panel(r.grow(3),Color("020816db"))
	c.cut_panel(r,c.ICE if hot else tint)
	var base = tint.lightened(.38) if primary and hot else tint if primary else Color("163347") if hot else Color("06121ffb")
	c.cut_panel(r.grow(-1.5),base)
	c.box(x+2,y+2,58,r.size.y-14,Color(ink,.084))
	c.line(x+61,y+9,x+61,r.end.y-9,Color(ink,.33),1)
	glyph(c,Vector2(x+31,p.y),index,ink)
	var text = SERVICE[index]
	if primary and not c.run.record.seen(1):
		text = "LAUNCH   /   PICKET DRIFT"
	c.caption(x+74,p.y-5,text,16,ink)
	c.label(x+73,p.y+20,site.title,22 if primary else 20,ink if primary else c.ICE,true)
	var key = Vector2(r.end.x-25,p.y)
	if hot or c.controller:
		c.chevron(key,ink)
	else:
		c.frame(Rect2(key-Vector2(12,14),Vector2(24,28)),Color(ink,.09),Color(ink,.33))
		c.middle(key.x,key.y+6,str(index+1),16,ink,true)
