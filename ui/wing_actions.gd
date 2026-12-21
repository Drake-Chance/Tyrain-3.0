extends RefCounted

const Art = preload("res://ui/wing_art.gd")
const INK = Art.INK
const ICE = Art.WHITE
const BLUE = Art.COLORS[0]
const MINT = Art.COLORS[1]
const GOLD = Art.COLORS[2]

# The flight model records the pass, burst origin and real impacts. Never
# recompute an aim after the enemy has moved or the pilot has changed course.
static func tracer(c,b,still,quiet):
	var axis = b.v.normalized()
	var p = b.pos
	var tip = p+axis*7
	var side = axis.orthogonal()*3.7
	if not still:
		c.wake(b,BLUE,false)
	c.draw_line(p-axis*17,tip,Color(INK,.83),7,true)
	c.draw_line(p-axis*16,tip,BLUE,4.2,true)
	c.draw_line(p-axis*6,tip,ICE,2,true)
	c.draw_polyline(PackedVector2Array([p+side,p-axis*7,p-side]),BLUE,1.5,true)
	if not quiet:
		c.halo(p,19,Color(BLUE,.67))

static func crossfire(c,d,h,f):
	# Trace the actual crossing. Do not trail a snapped return through a hatch.
	var stream = PackedVector2Array()
	var glow = PackedColorArray()
	var core = PackedColorArray()
	var last = c.run.wing
	for i in range(h.trace.size(),-1,-1):
		var p = c.run.wing if i==h.trace.size() else h.trace[i]
		if not stream.is_empty():
			if p.distance_squared_to(last)<1:
				continue
			if p.distance_squared_to(last)>96*96 or not c.run.map.clear_ray(last,p):
				break
		var fade = smoothstep(0,.16,f)*float(i+1)/(h.trace.size()+1)
		stream.append(p+d)
		glow.append(Color(BLUE,fade*.47))
		core.append(Color(ICE,fade*.94))
		last = p
	if stream.size()>1:
		c.draw_polyline_colors(stream,glow,14,true)
		c.draw_polyline_colors(stream,core,2.4,true)

static func footprint(masks,map,p,radius):
	# Reuse the same shadow edges as the medical cells in a wreck.
	var key = Vector3(p.x,p.y,radius)
	return masks.footprint(map,{"id":key,"pos":p,"reach":radius})

static func patch(c,d,h,masks,f,still,quiet):
	var field = footprint(masks,c.run.map,h.goal,h.radius)
	var rim = field.duplicate()
	rim.append(field[0])
	var power = smoothstep(0,.46,f)*(.72 if quiet else 1.)
	c.draw_set_transform(h.goal+d)
	c.draw_colored_polygon(field,Color(MINT,power*.11))
	c.draw_polyline(rim,Color(INK,power*.64),4.8,true)
	c.draw_polyline(rim,Color(MINT,power*.91),2.4,true)
	if not still:
		var radius = .17+.83*sqrt(1-f)
		var wave = Transform2D.IDENTITY.scaled(Vector2.ONE*radius)*rim
		c.draw_polyline(wave,Color(MINT,power*.21),12,true)
		c.draw_polyline(wave,Color(ICE,power*.74),1.9,true)
	c.draw_set_transform(Vector2.ZERO)
	# Each severed shot leaves a small first-aid mark.
	for i in mini(h.hits.size(),16):
		var p = h.hits[i]+d
		c.halo(p,22,Color(MINT,.77*power))
		for axis in [Vector2.UP,Vector2.RIGHT]:
			c.draw_line(p-axis*5,p+axis*5,Color(INK,power),5,true)
			c.draw_line(p-axis*5,p+axis*5,Color(MINT,power),2.7,true)

static func rail(c,d,h,masks,f,still,quiet):
	var tip = h.goal-h.origin
	var reach = tip.length()
	if reach<1:
		return
	var field = footprint(masks,c.run.map,h.origin,reach+h.radius+1)
	var across = h.axis.orthogonal()*h.radius
	var span = PackedVector2Array()
	for i in 13:
		span.append(-across.rotated(PI*i/12.))
	for i in 13:
		span.append(tip+across.rotated(PI*i/12.))
	var power = smoothstep(0,.7,f)*(.61 if quiet else 1.)
	c.draw_set_transform(h.origin+d)
	# Clip both edges as well as the main line. The centre can pass a door
	# even when the full Veteran-width beam cannot.
	for shape in Geometry2D.intersect_polygons(span,field):
		c.draw_colored_polygon(shape,Color(GOLD,power*.19))
		shape.append(shape[0])
		c.draw_polyline(shape,Color(GOLD,power*.42),1.4,true)
	for side in [-1,1]:
		var offset = side*across*(.39 if still else .9-.62*f)
		var beam = PackedVector2Array([Vector2.ZERO,tip*.081+offset,tip*.919+offset,tip])
		for line in Geometry2D.intersect_polyline_with_polygon(beam,field):
			c.draw_polyline(line,Color(GOLD,power),2.5,true)
	c.draw_line(Vector2.ZERO,tip,Color(GOLD,.38*power),16,true)
	c.draw_line(Vector2.ZERO,tip,Color(GOLD,power),8,true)
	c.draw_line(Vector2.ZERO,tip,Color(ICE,power),3.3,true)
	if not still and not quiet:
		for i in 5:
			var p = tip*((i+1-f)*.2)
			c.halo(p,38,Color(GOLD,power*.82))
	for point in [Vector2.ZERO,tip]:
		c.halo(point,63,Color(GOLD,power*.92))
		c.draw_circle(point,7,Color(ICE,power),true,-1,true)
	c.draw_set_transform(Vector2.ZERO)
	for p in h.hits:
		c.halo(p+d,58,Color(GOLD,power*.81))

static func paint(c,d):
	var h = c.run.formation
	if h.clock<=0 or c.run.guard or not c.run.record.enlisted() or h.pilot!=c.run.record.escort:
		return
	var f = clampf(h.clock/h.duration,0,1)
	var still = c.options.values.reduced_motion
	var quiet = c.options.values.low_flash
	if h.pilot==0:
		if not still:
			crossfire(c,d,h,f)
		return
	var layer = c.get_node_or_null(c.View.Space.NAME)
	if layer:
		if h.pilot==1:
			patch(c,d,h,layer.fixtures,f,still,quiet)
		elif h.pilot==2:
			rail(c,d,h,layer.fixtures,f,still,quiet)
