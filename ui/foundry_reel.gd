extends RefCounted

const Rigs = preload("res://ui/foundry_rigs.gd")
const Marks = preload("res://ui/foundry_signals.gd")
const Battle = preload("res://world/foundry_battle.gd")
const COIL = Battle.Loot.TINT
const PALE = Marks.PALE
const MINT = Marks.MINT
const HOT = Marks.LIVE
const INK = Marks.INK
const DULL = Color("727c86")
const BAY = Battle.BAY

static func limits():
	return PackedVector2Array([BAY.position,Vector2(BAY.end.x,BAY.position.y),BAY.end,Vector2(BAY.position.x,BAY.end.y)])

# At a grazing angle the wall can leave a subpixel triangle. Keep valid
# fragments when a corner splits the forecast into separate islands.
static func clipped(shape):
	var pieces = Geometry2D.intersect_polygons(shape,limits())
	return pieces.filter(func(piece):return piece.size()>=3 and not Geometry2D.triangulate_polygon(piece).is_empty())

# A rotating arm has flat ends (unlike the link between two ships). Clip
# the outside corners to the actual eastern bay as well as the centerline.
static func band(h):
	if h.a.distance_squared_to(h.b)<.01:
		return PackedVector2Array()
	var side = h.axis.orthogonal()*h.band
	var shape = PackedVector2Array([h.a-side,h.b-side,h.b+side,h.a+side])
	for p in shape:
		if not BAY.has_point(p):
			var cuts = clipped(shape)
			return PackedVector2Array() if cuts.is_empty() else cuts[0]
	return shape

static func forecast(c,forge,h):
	var turn = h.turn*(h.timer/h.duration if h.live else 1.)
	if absf(turn)<.025:
		return
	var fan = PackedVector2Array()
	var count = ceili(absf(turn)*16)
	for i in count+1:
		var axis = h.axis.rotated(turn*i/count)
		fan.append(h.pos+axis*h.reach)
	for i in range(count,-1,-1):
		var axis = h.axis.rotated(turn*i/count)
		fan.append(h.pos+axis*h.inner)
	var pieces = [fan] if BAY.grow(-h.reach).has_point(h.pos) else clipped(fan)
	for piece in pieces:
		c.draw_colored_polygon(piece,Color(COIL,.045 if h.live else .103))
		piece.append(piece[0])
		c.draw_polyline(piece,Color(COIL,.48),1.6,true)
	# The teeth face the turn, not the current aim. They remain stationary
	# throughout the warning so the pilot has time to read the sweep.
	for i in 6:
		var angle = .26+.47*i
		if angle>=absf(turn):
			break
		var axis = h.axis.rotated(angle*signf(turn))
		if forge.reel_tip(axis).distance_to(h.pos)<215:
			continue
		var position = h.pos+axis*189
		var tangent = -axis.orthogonal()*signf(turn)
		Marks.chevron(c,position,tangent,11,COIL)

static func haven(c,h):
	var ring = PackedVector2Array()
	for j in 73:
		ring.append(h.pos+Vector2.from_angle(j*TAU/72.)*h.inner)
	for arc in Geometry2D.intersect_polyline_with_polygon(ring,limits()):
		c.draw_polyline(arc,INK,6,true)
		c.draw_polyline(arc,MINT,2.5,true)
	for i in 4:
		var axis = Vector2.from_angle((i+.5)*PI*.5)
		var p = h.pos+axis*(h.inner-9)
		if BAY.grow(-10).has_point(p):
			Marks.chevron(c,p,-axis,7,MINT)

static func arm(c,forge,h,d,still,quiet):
	c.draw_set_transform(d)
	if not h.hit:
		forecast(c,forge,h)
		haven(c,h)
	if h.live and not h.hit:
		var points = band(h)
		if points.size()>=3:
			c.draw_colored_polygon(points,Color(HOT,.21 if quiet else .38))
			points.append(points[0])
			c.draw_polyline(points,INK,5,true)
			c.draw_polyline(points,HOT,2.7,true)
			Marks.spark_line(c,h.a,h.b,HOT,0.0 if still else c.clock,.64 if quiet else 1.)
	elif h.a.distance_squared_to(h.b)>1:
		var ink = DULL if h.hit else COIL
		c.draw_dashed_line(h.a,h.b,INK,6,12,true,true)
		c.draw_dashed_line(h.a,h.b,ink,3,12,true,true)
		if not h.live:
			var q = h.a.lerp(h.b,1-h.timer/h.delay)
			c.draw_line(h.a,q,Color(COIL,.54),8,true)
			c.draw_line(h.a,q,PALE,2,true)
			c.halo(q,24,Color(COIL,.72))
	c.draw_set_transform(Vector2.ZERO)

static func transfer(c,forge,d,still,quiet):
	var r = forge.wreck[1-forge.solo]
	if r==null:
		return
	var start = r+d
	var end = forge.twins[forge.solo].pos+d
	var u = smoothstep(0,.65,.65-forge.transfer)
	var normal = start.direction_to(end).orthogonal()
	var k = .6 if quiet else 1.
	for side in [-1,1]:
		var cable = PackedVector2Array()
		for j in 17:
			var v = j/16.
			cable.append(start.lerp(end,v)+normal*side*35*sin(v*PI))
		c.draw_polyline(cable,Color(INK,k),5,true)
		c.draw_polyline(cable,Color(COIL,k),2,true)
	if not still:
		var p = start.lerp(end,u)
		c.halo(p,77,Color(COIL,.8*k))
		Rigs.part(c,Transform2D(start.angle_to_point(end)+PI*.5,p),Rigs.PISTON,Vector2(39,51),Color.WHITE)
		c.draw_set_transform(Vector2.ZERO)

static func armor(c,p,forge,still,quiet):
	if forge.coil<=0 and forge.crack<=0:
		return
	var intact = forge.coil>0
	var travel = 0. if intact or still else 1-forge.crack/.68
	var alpha = 1. if intact else smoothstep(0,.68,forge.crack)
	var glow = alpha*(.56 if quiet else .94)
	var segments = 12
	var gap = TAU/segments
	var energy = segments*forge.coil/float(forge.capacity)
	for i in segments:
		var a = i*gap-PI*.5+.04
		var b = a+gap-.08
		var dir = Vector2.from_angle((a+b)*.5)
		var q = p+dir*(travel*(72+29*cos(i*4.3)))
		c.draw_arc(q,76,a,b,9,Color(INK,alpha*.93),9,true)
		c.draw_arc(q,76,a,b,9,Color(DULL,alpha*.64),2,true)
		var charge = clampf(energy-i,0,1) if intact else 1.
		if charge<=0:
			continue
		var end = lerpf(a,b,charge)
		c.draw_arc(q,76,a,end,9,Color(COIL,glow),5,true)
		c.draw_arc(q,78,a,end,9,Color(PALE,glow*.9),2,true)

static func paint(c,d):
	var f = c.run.forge
	if not f.active or f.solo<0:
		return
	var still = c.options.values.reduced_motion
	var quiet = c.options.values.low_flash
	if f.transfer>0:
		transfer(c,f,d,still,quiet)
	if f.reel:
		arm(c,f,f.reel,d,still,quiet)
	elif f.stun>0 and not f.crack and f.shorts>0:
		Marks.torn(c,f,d,still,quiet)
