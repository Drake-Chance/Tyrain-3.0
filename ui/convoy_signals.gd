extends RefCounted

const Craft = preload("res://ui/convoy_craft.gd")
const Art = Craft.Art
const Route = Craft.Route
const Signs = Craft.Signals
const GOLD = Art.GOLD
const MINT = Art.MINT
const INK = Art.INK
const HOT = Color("ff553b")
const WHITE = Color("fff3d5")
const SCREEN = Rect2(-260,-260,1960,1420)

static func clip(bounds,p,axis,length):
	# The rear opening can straddle an outer limit as the ship turns.
	# Use centre-space limits so the guidance never spills into space.
	for i in 2:
		if axis[i]<0:
			length = minf(length,(bounds.position[i]-p[i])/axis[i])
		elif axis[i]>0:
			length = minf(length,(bounds.end[i]-p[i])/axis[i])
	return p+axis*length

static func sector(bounds,e):
	var aft = -e.aim
	var shape = PackedVector2Array()
	for i in 33:
		var axis = aft.rotated(Route.REAR*(i/16.0-1))
		shape.append(clip(bounds,e.pos,axis,Route.OUTER))
	for i in 33:
		var axis = aft.rotated(Route.REAR*(1-i/16.0))
		shape.append(e.pos+axis*Route.INNER)
	return shape

static func approach(c,route,e,d):
	var p = e.pos+d
	var gap = MINT if route.exposed else Color("65cfec")
	var shape = sector(c.run.map.bounds,e)
	var colors = PackedColorArray()
	for i in shape.size():
		shape[i] += d
		var k = shape[i].distance_to(p)/Route.OUTER
		colors.append(Color(gap,(.18 if route.exposed else .14)*(1.0-.85*k)))
	c.draw_polygon(shape,colors)
	var rim = PackedVector2Array()
	for i in range(1,33):
		if i%2 and p.distance_to(shape[i])>Route.OUTER-1:
			rim.append(shape[i-1])
			rim.append(shape[i])
	if not rim.is_empty():
		c.draw_multiline(rim,Color(gap,.46),1.6,true)
	var focus = route.exposed and not route.wake
	var glow = .76 if focus else .53
	for edge in [shape[0],shape[32]]:
		var dir = p.direction_to(edge)
		c.draw_line(p+dir*77,edge,Color(INK,.54),3.8,true)
		c.draw_line(p+dir*77,edge,Color(gap,glow),1.8,true)
		var end = minf(edge.distance_to(p),131)
		if end>82:
			c.draw_line(p+dir*82,p+dir*end,Color(gap,.91),4,true)
	# A paired notch points upstream toward the active engine.
	if not route.wake:
		var aft = -e.aim
		var r = 130 if c.options.values.reduced_motion else 146-22*fposmod(e.age*1.44,1.0)
		for i in 2:
			var tip = p+aft*(r+i*19)
			if c.run.map.bounds.has_point(tip-d):
				Signs.chevron(c,tip,e.aim,9,gap)

static func wake_shape(h):
	var side = h.axis.orthogonal()*h.radius
	return PackedVector2Array([h.pos+side,h.end+side,h.end-side,h.pos-side])

static func discharge(c,h,d):
	var a = h.pos+d
	var b = h.end+d
	var k = Signs.progress(h)
	var power = .52 if c.options.values.low_flash else 1.0
	var wing = h.axis.orthogonal()
	var points = wake_shape(h)
	for i in points.size():
		points[i] += d
	c.draw_colored_polygon(points,Color(HOT,.35*power if h.live else .13+.13*k))
	points.append(points[0])
	c.draw_polyline(points,INK,6)
	c.draw_polyline(points,HOT,3.2,true)
	if h.live:
		c.draw_line(a,b,HOT,39,true)
		c.draw_line(a,b,Color(GOLD,power),25,true)
		c.draw_line(a,b,Color(WHITE,power),9,true)
		return
	# Locked lanes are fixed in space. Outward hazard chevrons mark
	# both escape directions, even during a turn or on reduced motion.
	c.draw_line(a,b,Color(HOT,.78),2,true)
	var ticks = PackedVector2Array()
	for side in [-1,1]:
		var dir = wing*side
		for j in 7:
			var mid = a.lerp(b,(j+.5)/7.0)+dir*24
			ticks.append(mid-h.axis*8)
			ticks.append(mid+dir*6)
			ticks.append(mid+dir*6)
			ticks.append(mid+h.axis*8)
	c.draw_multiline(ticks,INK,5,true)
	c.draw_multiline(ticks,GOLD,2.5,true)
	var tip = a.lerp(b,k)
	c.draw_line(tip-wing*25,tip+wing*25,WHITE,3,true)

static func tether(c,route,d):
	var p = route.hauler.pos+d
	var r = route.tether
	var inside = route.distance<=r
	var ink = MINT if inside else c.AQUA
	c.draw_circle(p,r,Color(ink,.11 if inside else .062))
	c.draw_arc(p,r,0,TAU,96,INK,6,true)
	c.draw_arc(p,r,0,TAU,96,Color(ink,.8),2.7,true)
	for i in 4:
		var angle = i*PI*.5
		var v = Vector2.from_angle(angle)
		if not inside:
			Signs.chevron(c,p+v*(r+12),-v,8,ink)
		c.draw_arc(p,r,angle-.14,angle+.14,12,WHITE,3,true)
	if route.progress>0:
		var end = route.progress*TAU-PI*.5
		c.draw_arc(p,r-9,-PI*.5,end,94,INK,9,true)
		c.draw_arc(p,r-9,-PI*.5,end,94,MINT if inside else GOLD,5.5,true)
		c.halo(p+Vector2.from_angle(end)*(r-9),25,Color(ink,.78))

static func paint(c,route,d):
	var e = route.hauler
	if not e or route.claimed:
		return
	var p = e.pos+d
	if route.stage==Route.CHASE:
		approach(c,route,e,d)
	if not SCREEN.has_point(p) and not route.active:
		return
	if route.disabled<2:
		Craft.plumes(c,route,d,c.options.values.reduced_motion)
	if route.wake:
		discharge(c,route.wake,d)
	elif route.stage==Route.BOARD:
		tether(c,route,d)

static func found(c,p,s,f,still):
	var k = sin(f*PI)
	var r = 100 if still else 94+(1-f)*55
	for i in 4:
		var a = i*PI*.5+s.axis.angle()
		c.draw_arc(p,r,a-.27,a+.27,12,Color(GOLD,k),2.8,true)
		c.draw_arc(p,r+6,a-.18,a+.18,12,Color(c.ICE,k*.81),2,true)

static func captured(c,p,s,f,still,quiet):
	var alpha = smoothstep(.03,.62,f)
	var ink = Color(.65,.89,.96,alpha)
	var angle = Vector2.DOWN.angle_to(s.axis)
	var ship = Transform2D(angle,p)
	# The powerless tug drops away. The sealed container physically
	# crosses to the pilot, even if the pilot is already accelerating.
	var pose = ship if still else ship.scaled_local(Vector2.ONE*(.78+.22*f))
	Art.fuselage(c,pose,ink)
	Art.containers(c,pose,c.run.map.area,ink)
	Art.engines(c,pose,c.run.map.area,[0,0],ink)
	c.draw_set_transform(Vector2.ZERO)
	var travel = smoothstep(.08,.89,1-f)
	var end = c.run.pos+c.offset()
	var point = p if still else p.lerp(end,travel)
	if not still:
		point += p.direction_to(end).orthogonal()*(36*sin(travel*PI))
	var size = Vector2.ONE*(42 if still else 42+16*sin(travel*PI))
	var tint = Color(Color.WHITE,smoothstep(.12,.31,f))
	c.halo(point,64,Color(MINT,(.36 if quiet else .89)*tint.a))
	c.draw_texture_rect_region(c.Textures.fetch(Art.CARGO),Rect2(point-size*.5,size),
		Art.LOCKER,tint)
	c.draw_arc(point,36,0,TAU,44,Color(MINT,tint.a),2.5,true)
