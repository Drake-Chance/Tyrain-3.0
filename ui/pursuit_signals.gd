extends RefCounted

# Red fills are dangerous, amber edges mark the captain's locked aim,
# and paired mint chevrons show an opening or a shield link that can be cut.
const Art = preload("res://ui/pursuit_art.gd")
const GOLD = Art.GOLD
const HOT = Color("ff5340")
const PALE = Color("fff7d7")
const MINT = Color("68ffdc")
const DARK = Color("140821")
const MINE = Rect2(21,631,593,617)
const SCREEN = Rect2(-130,-130,1700,1160)

static func progress(h):
	return 1.0 if h.live else clampf(1.0-h.timer/h.delay,0,1)

static func chevron(c,p,axis,r,tint):
	var side = axis.orthogonal()*r
	var tip = p+axis*r*.54
	var heel = p-axis*r*.54
	var points = PackedVector2Array([heel+side,tip,heel-side])
	c.draw_polyline(points,DARK,5,true)
	c.draw_polyline(points,tint,2.5,true)

static func link(c,a,b,still):
	if a.distance_squared_to(b)<1:
		return
	# Dash within 18 of any point of the tether to sever it.
	var axis = a.direction_to(b)
	var normal = axis.orthogonal()
	c.draw_line(a,b,Color(MINT,.09),36,true)
	c.draw_line(a,b,Color(DARK,.78),6,true)
	c.draw_line(a,b,Color(MINT,.91),2,true)
	var middle = (a+b)*.5
	for side in [-1,1]:
		var edge = normal*side*18
		c.draw_line(a+edge,b+edge,Color(MINT,.42),1.5,true)
		chevron(c,middle+edge,-normal*side,6,MINT)
	if not still:
		var point = a.lerp(b,.14+fposmod(c.clock*1.31,.72))
		c.halo(point,18,Color(MINT,.79))
		c.draw_circle(point,2.5,PALE)
	c.draw_arc(a,32,0,TAU,34,Color(MINT,.73),2,true)

static func mine(c,h,p,masks):
	if not SCREEN.has_point(p):
		return
	# Same silhouette as the ore cells. A nearby wall can be used as cover.
	# Mine positions are unique per volley and disappear upon withdrawal.
	var shape = masks.footprint(c.run.map,{"id":h.pos,"reach":h.radius,"pos":h.pos})
	var outline = shape.duplicate()
	outline.append(shape[0])
	var k = progress(h)
	var ink = GOLD.lerp(HOT,k)
	var live = h.live
	var glare = .53 if c.options.values.low_flash else 1.0
	c.draw_set_transform(p)
	c.draw_colored_polygon(shape,Color(HOT,(.46*glare if live else .075+.09*k)))
	c.draw_polyline(outline,Color(DARK,.78),5)
	c.draw_polyline(outline,Color(ink,.94),2.4,true)
	if live:
		c.halo(Vector2.ZERO,h.radius,Color(GOLD,.83*glare))
		c.draw_polyline(outline,Color(PALE,.68*glare),4.5)
	else:
		var dest = Rect2(-25,-26,50,52)
		c.halo(Vector2.ZERO,51,Color(HOT,.64))
		c.draw_texture_rect_region(c.Textures.fetch(c.View.Deck.LIVES),dest,MINE)
		c.draw_arc(Vector2.ZERO,28,-PI*.5,TAU*k-PI*.5,35,PALE,2.7,true)
		if not c.options.values.reduced_motion:
			c.draw_set_transform(p,0,Vector2.ONE*(.43+.57*k))
			c.draw_polyline(outline,Color(ink,.68),1.9)
	c.draw_set_transform(Vector2.ZERO)

static func ring_span(h):
	var center = h.axis.angle()
	return Vector2(center+h.gap,center+TAU-h.gap)

static func wave(c,h,p):
	var span = ring_span(h)
	var steps = clampi(ceili(h.radius*.34),52,180)
	var inside = h.radius-h.band
	var outside = h.radius+h.band
	var live = h.live
	var k = progress(h)
	# Only the solid arc hurts. Its width and the gap never breathe with
	# the effect, so a pilot can judge the opening even in low-flash mode.
	c.draw_arc(p,h.radius,span.x,span.y,steps,Color(HOT,.27 if live else .12),h.band*2)
	for r in [inside,outside]:
		c.draw_arc(p,r,span.x,span.y,steps,Color(DARK,.72),5)
		c.draw_arc(p,r,span.x,span.y,steps,Color(GOLD if live else HOT,.92),2.3,true)
	if live:
		c.draw_arc(p,h.radius,span.x,span.y,steps,Color(HOT,.9),7)
		c.draw_arc(p,h.radius,span.x,span.y,steps,Color(PALE,.52 if c.options.values.low_flash else .89),2.3,true)
	else:
		c.draw_arc(p,h.radius,span.x,lerpf(span.x,span.y,k),steps,GOLD,3,true)
	var dist = maxf(outside+60,175)
	for angle in [span.x,span.y]:
		var dir = Vector2.from_angle(angle)
		c.draw_line(p+dir*inside,p+dir*dist,Color(MINT,.63),2,true)
		c.draw_line(p+dir*inside,p+dir*outside,DARK,8,true)
		c.draw_line(p+dir*inside,p+dir*outside,MINT,4,true)
		c.halo(p+dir*h.radius,24,Color(MINT,.8))
	for i in 2:
		chevron(c,p+h.axis*(outside+17+17*i),h.axis,8,MINT)

static func cross(c,h,d):
	var a = h.a+d
	var b = h.b+d
	if a.distance_squared_to(b)<1:
		return
	var k = progress(h)
	var normal = h.axis.orthogonal()
	var width = h.band
	c.draw_line(a,b,Color(HOT,.105+.135*k),width*2,true)
	for side in [-1,1]:
		var edge = normal*width*side
		c.draw_line(a+edge,b+edge,Color(DARK,.78),4,true)
		c.draw_line(a+edge,b+edge,Color(GOLD,.55+.45*k),1.9,true)
	if h.live:
		c.draw_line(a,b,Color("ff314a"),22,true)
		c.draw_line(a,b,GOLD,11,true)
		c.draw_line(a,b,Color(PALE,.48 if c.options.values.low_flash else .96),5,true)
		for end in [a,b]:
			c.halo(end,46,Color(HOT,.82))
		return
	c.draw_line(a,b,Color(HOT,.64+.36*k),2,true)
	var center = h.pos+d
	for end in [a,b]:
		var delta = end-center
		var distance = delta.length()
		if distance<32:
			continue
		var axis = delta/distance
		var slide = 0 if c.options.values.reduced_motion else k*24
		for i in mini(5,floori(distance/55)):
			chevron(c,center+axis*(distance-21-i*55-slide),-axis,7,GOLD)
		var tip = center+axis*minf(distance,65-31*k)
		c.draw_line(tip-normal*14,tip+normal*14,PALE,2.8,true)

static func paint(c,d,squad,masks):
	if not squad.active:
		return
	if squad.leader.ward:
		for guard in squad.escorts:
			if guard.linked:
				link(c,guard.pos+d,squad.leader.pos+d,c.options.values.reduced_motion)
	if squad.hazards.is_empty():
		masks.reset()
		return
	for h in squad.hazards:
		match h.kind:
			"mine": mine(c,h,h.pos+d,masks)
			"ring": wave(c,h,h.pos+d)
			"cross": cross(c,h,d)
