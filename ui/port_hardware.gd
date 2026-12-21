extends RefCounted

# Every trade has a different machine at its mooring, from a container
# crane to a refit cradle. The radial lamps also guide keyboard arrivals.
const TOOLS = "res://assets/engines.png"
const INK = Color("07131f")

static func cradle(c,p,index,tint,t,active):
	c.halo(p,81,Color(tint,.60 if active else .25))
	c.draw_circle(p+Vector2(4,6),40,Color("010511ac"),true,-1,true)
	c.draw_circle(p,39,INK,true,-1,true)
	c.View.sprite(c,3,p,80,Color("9faebb"))
	c.draw_circle(p,26,Color(tint,.19),true,-1,true)
	for i in 3:
		var a = t*.19+i*TAU/3
		c.draw_arc(p,33,a,a+.78,11,Color(tint,.94 if active else .62),2.1,true)
	match index:
		0:
			var source = c.PADS[0][0]
			c.draw_texture_rect_region(c.Textures.fetch(c.STRUCTURES),Rect2(p-Vector2.ONE*20,Vector2.ONE*40),source)
		1:
			c.draw_texture_rect_region(c.Textures.fetch(TOOLS),Rect2(p-Vector2(25,20),Vector2(50,47)),Rect2(363,363,360,360))
			c.draw_texture_rect_region(c.Textures.fetch(TOOLS),Rect2(p-Vector2(16,18),Vector2(32,34)),Rect2(1,1,360,360))
			c.halo(p+Vector2(0,10),15,Color(tint,.75))
		2:
			# The spinning rotor slows gently at the top of its cycle.
			var rotor = t*1.7+.59*sin(t*1.7)
			for i in 14:
				var a = rotor+i*TAU/14
				var ink = c.ICE if i==0 else tint if i%2 else c.STEEL
				c.draw_arc(p,17,a,a+.35,4,ink,7.5,true)
			var bead = p+Vector2.from_angle(-rotor*.62)*24
			c.draw_circle(bead,3,c.ICE,true,-1,true)
			c.halo(bead,13,tint)
			c.ring(p.x,p.y,9,Color(tint,.8),1.6)
		3:
			for i in 3:
				var q = p+Vector2((i-1)*14,3 if i!=1 else -6)
				var rect = Rect2(q-Vector2(7,18),Vector2(14,36))
				c.draw_texture_rect_region(c.Textures.fetch(TOOLS),rect,Rect2(106,725,150,359))
				var flame = q+Vector2(0,11)
				c.halo(flame,14,Color(tint,.86))

static func lamps(c,start,tint,t,active,wave):
	# Draw a whole runway strip together. Only the approach lights vary
	# across its length.
	var spans = PackedVector2Array()
	var colors = PackedColorArray()
	for side in [-1,1]:
		var y = side*20
		for j in 6:
			var x = start+j*15
			var amount = .55+.23*cos(t*2.1-j*1.1)
			if active:
				amount = .91-.23*sin(t*3.1-j*.88)
			amount = clampf(maxf(amount,wave),0.,1.)
			var ink = tint.lightened(.42) if active else tint
			spans.append(Vector2(x-4,y))
			spans.append(Vector2(x+4,y))
			colors.append(Color(ink,amount))
			if active or j%2==1:
				c.halo(Vector2(x,y),21,Color(tint,amount*.72))
	c.draw_multiline(spans,INK,5.1)
	c.draw_multiline_colors(spans,colors,2.5)

static func anchor(site):
	return site.pos-site.pos.normalized()*53

# Crop a beveled truss from the freeport's east walkway. Projecting
# the texture onto the outline keeps neighboring cargo off the strut.
static var outline = PackedVector2Array([
	Vector2(214,-18),Vector2(225,-32),Vector2(272,-32),Vector2(279,-27),
	Vector2(366,-27),Vector2(371,-31),Vector2(403,-31),Vector2(413,-22),
	Vector2(413,22),Vector2(403,31),Vector2(371,31),Vector2(366,27),
	Vector2(279,27),Vector2(272,32),Vector2(225,32),Vector2(214,18)])
static var uv = PackedVector2Array()

static func truss(c,p,angle):
	if uv.is_empty():
		for v in outline:
			uv.append(Vector2(456+(v.x-214)*.78,281+v.y)/1254.)
	c.draw_set_transform(p+Vector2(3,8),angle)
	c.draw_colored_polygon(outline,Color("030915b4"))
	c.draw_set_transform(p,angle)
	c.draw_colored_polygon(outline,INK)
	c.draw_polygon(outline,PackedColorArray([Color("a6b4c8")]),uv,c.Textures.fetch(c.View.ATLAS))
	c.draw_polyline(outline,Color("2b3745"),2,true)
	c.line(225,-31,271,-31,Color("aaa8a1"),1.7)
	c.line(225,31,271,31,Color("62636a"),1.7)

static func link(c,p,site,tint,t,active,wave):
	var index = site.to
	var direction = site.pos.normalized()
	if index<4:
		truss(c,p,direction.angle())
	else:
		c.draw_set_transform(p,direction.angle())
	lamps(c,241 if index<4 else 130,tint,t,active,wave)
	c.draw_set_transform(Vector2.ZERO)
	if index<4:
		cradle(c,p+anchor(site),index,tint,t,active)

static func reception(c):
	if not c.transit.active(c) or c.options.values.reduced_motion or c.options.values.low_flash:
		return .0
	var progress = c.transit.elapsed/c.transit.DURATION
	return sin(progress*PI)
