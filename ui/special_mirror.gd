extends RefCounted

const Rules = preload("res://world/explore_special.gd")
const Masks = preload("res://ui/explore_fx_props.gd")
const BLUE = Color("44adff")
const GLASS = Color("87ecff")
const PALE = Color("ebfbff")
const INK = Color("041324")
const RADIUS = Rules.SHIELD
static var disk = PackedVector2Array()
static var last = []
static var clipped = PackedVector2Array()

# In open space every position has the same curve. Near a hatch retain at
# most one clipped rim, invalidated by a moving pilot or a door opening.
static func footprint(map,center):
	var margin = RADIUS+16
	var clear = map.bounds.grow(-margin).has_point(center)
	if clear:
		for wall in map.walls:
			if wall.grow(margin).has_point(center):
				clear = false
				break
	if clear:
		if disk.is_empty():
			for i in 72:
				disk.append(Vector2.from_angle(i*TAU/72)*RADIUS)
		return {"shape":disk,"clear":true}
	if last!=[center,map.bounds,map.walls]:
		last = [center,map.bounds,map.walls.duplicate()]
		clipped = Masks.new().footprint(map,{"id":0,"pos":center,"reach":RADIUS})
	return {"shape":clipped,"clear":false}

static func shield(c,d,elapsed,fade,still,quiet):
	var center = c.run.pos
	var p = center+d
	var field = footprint(c.run.map,center)
	var shape = field.shape
	var rim = PackedVector2Array()
	var line = PackedColorArray()
	var glow = PackedColorArray()
	var t = 0. if still else elapsed
	for i in shape.size()+1:
		var local = shape[i%shape.size()]
		var edge = local.length()>RADIUS-.01
		var pulse = .5+.5*cos(6*local.angle()-t*4.8)
		var power = fade*(1. if edge else .44)
		var accent = BLUE.lerp(PALE,pulse*pulse*.82 if edge else .33)
		rim.append(local+p)
		line.append(Color(accent,power))
		glow.append(Color(BLUE,power*(.10 if quiet else .14+.16*pulse)))
	c.draw_polyline(rim,Color(INK,.77*fade),6,true)
	c.draw_polyline_colors(rim,glow,14)
	c.draw_polyline_colors(rim,line,2.8,true)
	# Six mirrors send the light back toward its source. A blocked segment
	# never receives a bright facet on the far side of a bulkhead.
	for i in 6:
		var axis = Vector2.from_angle(i*PI/3.+t*.8)
		var point = center+axis*(RADIUS-2)
		if not field.clear and (not c.run.map.passable(point,16) or not c.run.map.clear_ray(center,point,15)):
			continue
		var side = axis.orthogonal()
		var tip = point+d
		var plate = PackedVector2Array([tip-side*14,tip-axis*11,tip+side*14])
		c.draw_polyline(plate,Color(INK,fade),6,true)
		c.draw_polyline(plate,Color(GLASS,fade),2.8,true)
		c.halo(tip,28,Color(BLUE,fade*(.36 if quiet else .72)))
		c.draw_line(tip-side*6,tip+side*6,Color(PALE,fade),3,true)

static func ricochet(c,d,hit,still,quiet):
	var p = hit.pos+d
	var f = clampf(hit.left/Rules.REFLECT_LIFE,0.,1.)
	var ink = f*(.64 if quiet else 1.)
	var axis = hit.axis
	var spread = 17. if still else 9+28*(1-f)
	var tangent = axis.orthogonal()
	c.halo(p,42,Color(BLUE,ink))
	for side in [-1,1]:
		var q = p+side*spread*tangent
		c.draw_line(q,q+side*tangent*9,Color(GLASS,ink),2.7,true)
		var tail = q-axis*spread*.43
		c.draw_line(tail,tail+axis*spread*.72,Color(PALE,ink),2.1,true)
	var spark = PackedVector2Array([p-tangent*11-axis*6,p+axis*5,p+tangent*11-axis*6])
	c.draw_polyline(spark,Color(INK,ink),6,true)
	c.draw_polyline(spark,Color(PALE,ink),2.8,true)

static func paint(c,d,h,elapsed,fade,still,quiet):
	shield(c,d,elapsed,fade,still,quiet)
	for hit in h.flashes:
		ricochet(c,d,hit,still,quiet)
