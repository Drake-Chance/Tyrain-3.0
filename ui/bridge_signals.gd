extends RefCounted

const Signals = preload("res://ui/pursuit_signals.gd")
const Art = preload("res://ui/bridge_art.gd")
const Fields = preload("res://world/bridge_fields.gd")
const MINT = Art.MINT
const INK = Art.INK
const PALE = Color("fff5cd")
const TINT = {"press":Color("ff813d"),"scalpel":Color("ff547a"),"sweep":Color("f582ff"),
	"echo":Color("ec75ff"),"pool":Color("ff6346")}

static func sight(masks,map,pos,radius):
	# Share one shadow outline across every cut from the same emitter.
	# The key includes range because an echo can land at the emitter too.
	var key = Vector3(pos.x,pos.y,radius)
	return masks.footprint(map,{"id":key,"pos":pos,"reach":radius})

static func strip(h):
	var wing = h.axis.orthogonal()*h.radius
	var tip = h.end-h.pos
	if h.kind!="sweep":
		return PackedVector2Array([wing,tip+wing,tip-wing,-wing])
	# The sweep has flat sides and a round safe eye, not a cone.
	var aperture = asin(float(h.radius)/h.hole)
	var near = sqrt(h.hole*h.hole-h.radius*h.radius)
	if tip.length()<=near:
		return PackedVector2Array()
	var points = PackedVector2Array([tip+wing,tip-wing])
	for i in 25:
		points.append(h.axis.rotated(aperture*(1-i/12.0))*h.hole)
	return points

static func outline(c,shape,ink,opacity,line_width):
	if shape.size()<3:
		return
	var edge = shape.duplicate()
	edge.append(shape[0])
	c.draw_colored_polygon(shape,Color(ink,opacity))
	c.draw_polyline(edge,Color(INK,ink.a*.84),line_width+2.7)
	c.draw_polyline(edge,ink,line_width,true)

static func sweep(c,h,visible):
	var axis = h.axis
	var remaining = h.turn*(h.timer/h.duration if h.live else 1.0)
	var fan = PackedVector2Array()
	for i in 19:
		var arm = axis.rotated(remaining*i/18.0)
		fan.append(arm*h.reach)
	for i in 19:
		var arm = axis.rotated(remaining*(18-i)/18.0)
		fan.append(arm*h.hole)
	if absf(remaining)>.015:
		for region in Geometry2D.intersect_polygons(fan,visible):
			c.draw_colored_polygon(region,Color(TINT.sweep,.125))
	# This arc is a direction indicator. Only the bright strip is live.
	var radius = h.hole+48
	for i in 3:
		if absf(remaining)<.18*i:
			break
		var v = axis.rotated(remaining*(.24+i*.29))
		var dir = -signf(remaining)*v.orthogonal()
		Signals.chevron(c,v*radius,dir,8,PALE)

static func eye(c,h,p):
	c.draw_set_transform(p)
	c.draw_arc(Vector2.ZERO,h.hole,0,TAU,88,INK,6,true)
	c.draw_arc(Vector2.ZERO,h.hole,0,TAU,88,MINT,2.7,true)
	for i in 4:
		var v = Vector2.from_angle(i*PI*.5)
		Signals.chevron(c,v*(h.hole+11),-v,5.6,MINT)
	c.draw_set_transform(Vector2.ZERO)

static func strike(c,h,p,masks):
	var shape = strip(h)
	if shape.is_empty():
		return
	var visible = sight(masks,c.run.map,h.pos,Fields.REACH+20)
	var ink = TINT[h.kind]
	var k = Signals.progress(h)
	var quiet = c.options.values.low_flash
	c.draw_set_transform(p)
	if h.kind=="sweep" and not h.hit:
		sweep(c,h,visible)
	var power = .5 if quiet else 1.0
	var opacity = (.14+.36*power if h.live else .083+.115*k)
	if h.hit:
		ink = Color(ink,.41)
		opacity *= .32
	for region in Geometry2D.intersect_polygons(shape,visible):
		outline(c,region,ink,opacity,2.3 if not h.live else 3.8)
	var dir = h.axis
	var normal = dir.orthogonal()
	var tip = h.end-h.pos
	var length = tip.length()
	var origin = dir*h.get("hole",0)
	if h.hit:
		c.draw_line(origin,tip,ink,4,true)
	elif h.live:
		c.draw_line(origin,tip,ink,20,true)
		c.draw_line(origin,tip,Color(PALE,.86*power),7,true)
		c.draw_line(origin,tip,Color(c.ICE,power),3,true)
		c.halo(tip,58,Color(ink,power))
	else:
		var start = origin.length()
		var run = maxf(0.0,length-start)
		c.draw_line(origin,tip,Color(ink,.75),2,true)
		# Krail's piston has teeth on both rails. Ives has a thin guide
		# line with a sliding blade. Both stop at the first bulkhead.
		if h.kind=="press":
			var slide = 0.0 if c.options.values.reduced_motion else 27*k
			var teeth = PackedVector2Array()
			for i in floori(run/48):
				var center = origin+dir*(i*48+slide+9)
				for side in [-1,1]:
					var edge = center+normal*(h.radius-9)*side
					if Geometry2D.is_point_in_polygon(edge,visible):
						teeth.append(edge+normal*6-dir*3)
						teeth.append(edge+dir*3)
						teeth.append(edge+dir*3)
						teeth.append(edge-normal*6-dir*3)
			if teeth:
				c.draw_multiline(teeth,INK,5,true)
				c.draw_multiline(teeth,Art.BRASS,2.6,true)
		elif h.kind=="scalpel":
			for i in floori(run/70):
				var mid = dir*(33+i*70)
				c.draw_line(mid-normal*6,mid+normal*6,ink,2,true)
		var slide = origin.lerp(tip,.55 if c.options.values.reduced_motion else k)
		c.draw_line(slide-normal*h.radius*.55,slide+normal*h.radius*.55,PALE,3,true)
	c.draw_set_transform(Vector2.ZERO)

static func vial(c,p,axis):
	# A transparent transfer ampoule, distinct from the stationary med
	# drones. The brass clamps travel with it, the cross remains upright.
	c.draw_set_transform(p,axis.angle())
	var capsule = Rect2(-20,-11,40,22)
	c.cut_panel(capsule.grow(4),INK,7)
	c.cut_panel(capsule.grow(2),Color("769caf"),6)
	c.cut_panel(capsule,Color("045447"),6)
	c.cut_panel(capsule.grow(-2),Color("21c79c"),4)
	c.box(-14,-6,28,10,MINT)
	c.box(-14,-7,27,2,c.ICE)
	c.box(-16,5,32,2,Color("008576"))
	for sign_x in [-1,1]:
		var cap = Rect2(sign_x*21-4,-13,8,26)
		c.cut_panel(cap.grow(2),INK,3)
		c.cut_panel(cap,Color("976534"),3)
		c.box(cap.position.x+2,-11,4,18,Art.BRASS)
		c.box(cap.position.x+2,-7,4,3,c.ICE)
	c.draw_set_transform(p)
	c.draw_circle(Vector2.ZERO,8.8,INK,true,-1,true)
	c.draw_line(Vector2(0,-6),Vector2(0,6),c.ICE,3.8)
	c.draw_line(Vector2(-6,0),Vector2(6,0),c.ICE,3.8)
	c.draw_set_transform(Vector2.ZERO)

static func serum(c,h,p,d):
	var still = c.options.values.reduced_motion
	var tip = h.end+d
	c.draw_line(p,tip,Color(INK,.77),5,true)
	c.draw_dashed_line(p,tip,MINT,1.7,12)
	for i in 2:
		if p.distance_to(tip)>93+i*19:
			Signals.chevron(c,p+h.axis*(h.radius+19+i*19),h.axis,7,MINT)
	if not still:
		c.draw_line(h.start+d,p,Color(MINT,.27),6,true)
	c.halo(p,73,Color(MINT,.58))
	c.draw_circle(p,h.radius,Color(MINT,.13))
	c.draw_arc(p,h.radius,0,TAU,52,INK,6,true)
	c.draw_arc(p,h.radius,0,TAU,52,MINT,2.5,true)
	vial(c,p,h.axis)

static func imprint(c,h,p,masks):
	var shape = sight(masks,c.run.map,h.pos,h.radius)
	var k = Signals.progress(h)
	var ink = TINT[h.kind]
	var quiet = c.options.values.low_flash
	var still = c.options.values.reduced_motion
	var glow = .53 if quiet else 1.0
	c.draw_set_transform(p)
	if h.hit:
		outline(c,shape,Color(ink,.31),.053,1.4)
		c.draw_set_transform(Vector2.ZERO)
		return
	outline(c,shape,ink,.16+.29*glow if h.live else .09+.1*k,2.7)
	if h.live:
		c.halo(Vector2.ZERO,h.radius,Color(ink,.81*glow))
	elif not still:
		var edge = shape.duplicate()
		edge.append(shape[0])
		c.draw_set_transform(p,0,Vector2.ONE*(.48+.52*k))
		c.draw_polyline(edge,Color(ink,.73),1.9)
		c.draw_set_transform(p)
	if h.kind=="echo":
		# The memory in each mark stays behind, even after a sharp turn.
		var texture = c.Textures.fetch(c.Hull.LIVERY[c.gear.airframe])
		c.draw_set_transform(p,Vector2.UP.angle_to(-h.axis))
		c.draw_texture_rect(texture,Rect2(-39,-39,78,78),false,Color(ink,.63))
		c.draw_set_transform(p)
		if h.pos.distance_to(c.run.bridge.boss.pos)<=h.radius:
			for i in 4:
				var axis = Vector2.from_angle(i*PI*.5)
				Signals.chevron(c,axis*(h.radius+16),-axis,8,MINT)
	else:
		for i in 3:
			var a = i*TAU/3-PI*.5
			var point = Vector2.from_angle(a)*17
			c.draw_arc(point,16,a+.79,a+TAU-.79,22,INK,9,true)
			c.draw_arc(point,16,a+.79,a+TAU-.79,22,ink,5,true)
		c.draw_circle(Vector2.ZERO,5,PALE,true,-1,true)
	var time = h.timer/h.duration if h.live else k
	c.draw_arc(Vector2.ZERO,42,-PI*.5,TAU*time-PI*.5,52,PALE,2.6,true)
	c.draw_set_transform(Vector2.ZERO)

# A yellow timer fills while the charge arms. The four jaws open and
# the core turns red when contact is dangerous. The two white chevrons
# show that this hazard can be countered with a dash.
static func trail(c,p,mine,masks):
	var shape = sight(masks,c.run.map,mine.pos,mine.RADIUS)
	var armed = mine.live()
	var k = (mine.LIFETIME-mine.age)/(mine.LIFETIME-mine.WARNING) if armed else mine.age/mine.WARNING
	var tint = Color("ff5341") if armed else Color("ffd26b")
	var still = c.options.values.reduced_motion
	var low = c.options.values.low_flash
	var size = 17 if armed else 12
	var angle = PI*.25 if still else PI*.25+mine.age*.76
	c.draw_set_transform(p)
	outline(c,shape,tint,.24 if armed else .075,3.0 if armed else 1.6)
	c.draw_arc(Vector2.ZERO,35,-PI*.5,-PI*.5+TAU*k,54,INK,6,true)
	c.draw_arc(Vector2.ZERO,35,-PI*.5,-PI*.5+TAU*k,54,PALE,2.5,true)
	for i in 4:
		c.draw_set_transform(p,angle+i*PI*.5)
		c.cut_panel(Rect2(size-6,-7,16,14),INK,4)
		c.cut_panel(Rect2(size-4,-5,12,10),Color("52617d"),3)
		c.box(size+3,-4,3,8,tint)
		c.box(size,-4,1,8,PALE)
	c.draw_set_transform(p)
	c.draw_circle(Vector2.ZERO,15,INK,true,-1,true)
	c.draw_arc(Vector2.ZERO,13,0,TAU,24,Color("b8cce5"),2,true)
	if not low:
		c.halo(Vector2.ZERO,27 if armed else 18,Color(tint,.52))
	c.draw_circle(Vector2.ZERO,10,tint,true,-1,true)
	if armed:
		for i in [-1,1]:
			var v = Vector2(42*i,0)
			Signals.chevron(c,v,Vector2(-i,0),6.5,PALE)
		c.poly([-7,-1,1,-8,-1,-2,7,1,-1,8,1,2],INK)
	else:
		c.box(-2,-7,4,8,INK)
		c.box(-2,3,4,4,INK)
	c.draw_set_transform(Vector2.ZERO)

static func paint(c,d,scene,masks):
	if scene.mine.active():
		trail(c,scene.mine.pos+d,scene.mine,masks)
		if not scene.fields:
			return
	if not scene.fields:
		if masks.fields:
			masks.reset()
		return
	if scene.fields[0].kind=="sweep":
		eye(c,scene.fields[0],scene.fields[0].pos+d)
	for h in scene.fields:
		match h.kind:
			"serum": serum(c,h,h.pos+d,d)
			"pool","echo": imprint(c,h,h.pos+d,masks)
			"press","scalpel","sweep": strike(c,h,h.pos+d,masks)
