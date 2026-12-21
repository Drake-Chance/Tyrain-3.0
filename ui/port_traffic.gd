extends RefCounted

# The long-haul carrier passes below the station once each circuit.
# The mixer samples this same path for the distant flyby.
const PERIOD = 19.0
const TANGENT = Vector2(1,-.14)
static func pass_at(t):
	var elapsed = fposmod(t,PERIOD)-6.0
	return Vector2(720,454)+TANGENT*(elapsed*207.)

const Cargo = preload("res://world/convoy.gd")
const SCREEN = Rect2(-300,-120,2040,1140)

static func shuttle(c,p,angle,i,size):
	var source = Cargo.SPRITES[i]
	var span = source.size*(size/source.size.y)
	var target = Rect2(-span*.5,span)
	var atlas = c.Textures.fetch(Cargo.ART)
	c.draw_set_transform(p+Vector2(4,6),angle)
	c.draw_texture_rect_region(atlas,target,source,Color("010611a5"))
	c.draw_set_transform(p,angle)
	for side in [-1,1]:
		var outlet = Vector2(span.x*.18*side,span.y*.44)
		c.draw_line(outlet,outlet+Vector2.DOWN*size*.36,Color(c.AQUA,.35),3,true)
		c.draw_line(outlet,outlet+Vector2.DOWN*size*.25,Color(c.ICE,.72),1.1,true)
		c.halo(outlet,10,Color(c.AQUA,.79))
	c.draw_texture_rect_region(atlas,target,source,Color("c9e8ff"))
	c.draw_set_transform(Vector2.ZERO)

static func flyby(c,t):
	var p = pass_at(t)
	if not SCREEN.has_point(p):
		return
	c.draw_set_transform(p,TANGENT.angle())
	for i in [-1,0,1]:
		var source = Vector2(-107,i*24)
		var tail = 77. if c.options.values.reduced_motion else 94+12*cos(t*11+i)
		var end = source+Vector2(-tail,0)
		var plume = PackedVector2Array([source-Vector2(0,9),source+Vector2(0,9),end])
		var tint = Color("6cebff8b")
		c.draw_polygon(plume,PackedColorArray([tint,tint,Color(tint,0.)]))
		c.draw_line(source,end,Color("cbf6ff68"),2,true)
		c.halo(source,34,Color("5ae5eeab"))
	c.View.sprite(c,1,Vector2.ZERO,270,Color("b4d2ee"))
	c.draw_set_transform(Vector2.ZERO)
	for side in [-1,1]:
		shuttle(c,p-TANGENT*109+TANGENT.orthogonal()*82*side,TANGENT.angle()+PI*.5,3,53)

static func lanes(c,t):
	# Small cargo runs clear the station's inner circle. Every returned
	# rescue boat adds civilian traffic to the outbound lane.
	var count = c.run.record.lantern.count()
	for i in 4+count:
		var side = -1 if i in [1,3,5] else 1
		var phase = [.44,2.91,4.09,5.61,1.54,3.45,.05][i]
		var speed = .137 if side>0 else .102
		var a = side*t*speed+phase
		var radius = 352. if side>0 else 398.
		var v = Vector2.from_angle(a)
		var p = c.CENTER+v*radius
		if p.y<41 or p.y>859:
			continue
		var path = PackedVector2Array()
		var colors = PackedColorArray()
		for j in 10:
			path.append(c.CENTER+v.rotated(-side*.034*j)*radius)
			colors.append(Color(c.AQUA,.57*(1-j/9.)))
		c.draw_polyline_colors(path,colors,2.1,true)
		shuttle(c,p,a+PI if side==1 else a,i%3,54 if i<4 else 38)
