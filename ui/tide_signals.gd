extends RefCounted

# Warning, live and spent use the same coordinates as TideFields.touches.
# Amber fills for damage, a mint seam for the counter, dim after a hit.
const Signals = preload("res://ui/pursuit_signals.gd")
const INK = Color("120f21")
const MINT = Color("6effcf")
const GOLD = Color("ffce74")
const PALE = Color("fff4c3")
const FIRE = Color("ff703e")
const PINK = Color("ff5881")
const ORANGE = Color("ff974d")
const PLAY = Rect2(0,82,1440,719)
const CUE = [Vector2(84,169),Vector2(1356,169),Vector2(1356,715),Vector2(84,715)]

static func edge(c,p,q,ink,width=2.6):
	c.draw_line(p,q,Color(INK,ink.a*.88),width+3,true)
	c.draw_line(p,q,ink,width,true)

static func opacity(h,k,power):
	if h.hit:
		return .081
	return (.2+.26*power) if h.live else .13+.11*k

static func geyser(c,h,p,k,t,power):
	var r = h.radius
	var tint = Color(FIRE,.42 if h.hit else 1.0)
	c.draw_circle(p,r,Color(tint,opacity(h,k,power)),true,-1,true)
	c.draw_arc(p,r,0,TAU,60,Color(INK,tint.a),6,true)
	c.draw_arc(p,r,0,TAU,60,tint,2.7,true)
	if h.hit:
		return
	if h.live:
		c.halo(p,r*1.3,Color(GOLD,.78*power))
		for i in 23:
			var axis = Vector2.from_angle(i*2.396)
			var f = fposmod(i*.36+t*2.4,1.)
			var point = p+axis*(r-13)*f
			c.draw_line(point,point+axis*13,Color(PALE,power*(1-f)),3,true)
		for i in 3:
			var f = fposmod(t*2.9+i/3.,1.)
			c.draw_arc(p,r*(.19+.73*f),0,TAU,48,Color(GOLD,power*(1-f)),5,true)
		c.draw_arc(p,r-5,0,TAU,60,Color(PALE,power),7,true)
		return
	c.halo(p,r*.92,Color(FIRE,.17+.23*k))
	c.draw_arc(p,r,-PI*.5,-PI*.5+k*TAU,65,GOLD,3,true)
	c.draw_arc(p,r-8,0,TAU,58,Color(tint,.27),9)
	for j in 6:
		var axis = Vector2.from_angle(PI/3*j)
		Signals.chevron(c,p+axis*(r-17+4*cos(t*3)),-axis,7,GOLD)
		var center = p+axis.rotated(t*.37)*(r-41)
		c.halo(center,16,Color(FIRE,.65*k))
		c.draw_circle(center,2.7,Color(GOLD,.91),true,-1,true)

static func shear(c,h,p,k,t,power):
	var q = p+h.end-h.pos
	var tint = Color(PINK,.35 if h.hit else 1.0)
	var wing = h.axis.orthogonal()*h.radius
	var toward = h.pos.direction_to(h.finish)
	c.draw_line(p,q,Color(PINK,opacity(h,k,power)),h.radius*2,true)
	for side in [-1,1]:
		var a = p+wing*side
		var b = q+wing*side
		edge(c,a,b,tint)
		if not h.live:
			c.draw_line(a,a.lerp(b,k),GOLD,2.7,true)
	for v in [p,q]:
		edge(c,v-wing,v+wing,tint,2.2)
	if h.hit:
		return
	# A moving blade has two emitter sockets. Leave the center gun
	# visible since it is part of the pump itself.
	if h.start!=h.finish:
		for side in [-1,1]:
			var lens = p+wing*side*.62
			c.halo(lens,28,Color(PINK,.69*power))
			c.draw_circle(lens,7,INK,true,-1,true)
			c.draw_circle(lens,4.5,PINK,true,-1,true)
			c.draw_line(lens,lens+h.axis*(2+7*k),PALE,3,true)
	if h.live:
		c.draw_line(p,q,Color(GOLD,.57*power),16,true)
		c.draw_line(p,q,Color(PALE,power),6,true)
		c.halo(q,50,Color(PINK,power))
	else:
		c.draw_line(p,q,Color(PINK,.72),2,true)
	if toward!=Vector2.ZERO:
		var slide = 5*sin(t*4.2)
		for i in 5:
			var start = p.lerp(q,.1+i*.2)
			Signals.chevron(c,start+toward*(h.radius+13+slide),toward,8,GOLD)

static func fan_shape(h):
	var corners = PackedVector2Array()
	for step in 33:
		corners.append(h.axis.rotated(lerpf(-h.angle,h.angle,step/32.))*h.radius)
	for step in 17:
		corners.append(h.axis.rotated(lerpf(h.angle,-h.angle,step/16.))*h.hole)
	return corners

static func bloom(c,h,p,k,t,power):
	c.draw_set_transform(p)
	var a = h.axis.angle()
	var tint = Color(ORANGE,.38 if h.hit else 1.)
	var reach = h.radius-h.hole
	var wedge = fan_shape(h)
	c.draw_colored_polygon(wedge,Color(FIRE,opacity(h,k,power)))
	wedge.append(wedge[0])
	c.draw_polyline(wedge,Color(INK,tint.a),6,true)
	c.draw_polyline(wedge,tint,3,true)
	if h.hit:
		c.draw_set_transform(Vector2.ZERO)
		return
	if h.live:
		for i in 4:
			var f = fposmod(t*.64+i*.25,1.)
			var length = h.hole+8+(reach-16)*f
			c.draw_arc(Vector2.ZERO,length,a-h.angle,a+h.angle,37,Color(GOLD,power*(1-f)*.74),7,true)
	var count = 42 if h.live else 16
	for i in count:
		var step = fposmod(2.397*i,1.)
		var dir = h.axis.rotated((step*1.94-.97)*h.angle)
		var distance = fposmod(i*.14+t*(.66 if h.live else .25),1.)*reach
		var spot = dir*(h.hole+distance)
		c.draw_line(spot,spot+dir*minf(26,reach-distance),Color(PALE,(.88 if h.live else .46)*power),2.6,true)
	c.draw_arc(Vector2.ZERO,h.hole,a-h.angle,a+h.angle,21,MINT,3.5,true)
	Signals.chevron(c,h.axis*(h.hole+16),-h.axis,9,MINT)
	var front = h.hole+reach*k
	c.draw_arc(Vector2.ZERO,front,a-h.angle,a+h.angle,45,Color(GOLD,power),3.4,true)
	for side in [-1,1]:
		var dir = h.axis.rotated(h.angle*side)
		c.draw_line(dir*h.hole,dir*front,GOLD,3,true)
	c.draw_set_transform(Vector2.ZERO)

static func spans(h):
	return [Vector2(-h.width,h.slot-h.gap),Vector2(h.slot+h.gap,h.width)]

static func approach(point,travel):
	# On a vertical approach the pilot can see the opening before the
	# wave itself. Keep its direction marks on the exact inbound rays.
	var near = null
	for i in CUE.size():
		var p = Geometry2D.segment_intersects_segment(point,point+travel,CUE[i],CUE[(i+1)%4])
		if p!=null and (near==null or point.distance_squared_to(p)<point.distance_squared_to(near)):
			near = p
	return near

static func foam(c,p,q,h,t,power):
	# Small plunging crests on the live face, bounded by the straight
	# edges. Motion can be reduced independently of the moving collision.
	var axis = h.axis
	var length = p.distance_to(q)
	var count = maxi(4,floori(length/11))
	var points = PackedVector2Array()
	for i in count+1:
		var u = float(i)/count
		var bend = sin(u*length*.1+t*7.5)*6+3*cos(i*2.57-t*7)
		var drop = p.lerp(q,u)+axis*(5+bend)
		points.append(drop)
		var f = fposmod(i*2.413+t*1.7,1.)
		var tip = p.lerp(q,u)-axis*f*(h.radius-3)
		c.draw_line(tip,tip+axis*5,Color(PALE,power*(1-f)),2,true)
	c.draw_polyline(points,Color(GOLD,.63*power),12,true)
	c.draw_polyline(points,Color(PALE,power),4.5,true)

static func breaker(c,h,p,k,t,power):
	var across = h.axis.orthogonal()
	var runout = h.end-h.pos
	for span in spans(h):
		var a = p+across*span.x
		var b = p+across*span.y
		if not h.live:
			var path = PackedVector2Array([a,b,b+runout,a+runout])
			c.draw_colored_polygon(path,Color(FIRE,.089))
		var width = h.radius*2
		var ink = Color(FIRE,.48 if h.hit else 1.)
		c.draw_line(a,b,Color(ink,.16 if h.hit else .56),width,true)
		for sign_y in [-1,1]:
			var step = h.axis*sign_y*h.radius
			edge(c,a+step,b+step,ink,3)
		if h.hit:
			continue
		if h.live:
			foam(c,a,b,h,t,power)
		else:
			c.draw_line(a+h.axis*h.radius,a.lerp(b,k)+h.axis*h.radius,GOLD,3.2,true)
		var arrows = maxi(2,roundi((span.y-span.x)/90.))
		for i in arrows:
			var q = a.lerp(b,(i+.5)/arrows)
			if PLAY.has_point(q):
				if not h.live:
					Signals.chevron(c,q,h.axis,10,GOLD)
				continue
			var near = approach(q,runout)
			if near!=null:
				Signals.chevron(c,near,h.axis,10,GOLD)
	if h.hit:
		return
	for side in [-1,1]:
		var point = p+across*(h.slot+h.gap*side)
		var tip = point+runout
		if runout.length_squared()>4:
			c.draw_dashed_line(point,tip,Color(INK,.71),5,15,true,true)
			c.draw_dashed_line(point,tip,Color(MINT,.91),2.4,15,true,true)
		var end = h.axis*h.radius
		edge(c,point-end,point+end,MINT,4)
		c.halo(point,29,Color(MINT,.62))
		for j in 2:
			var offset = 13+12*j+3*sin(t*3)
			Signals.chevron(c,point-across*side*offset,-across*side,10,MINT)
	# Aim toward the oncoming wave. Crossing it inside this lane breaks
	# Dredge's defenses even when the pilot is out of Pulse range.
	if runout.length_squared()>75*75:
		var center = p+across*h.slot
		for j in 3:
			var mark = center+runout*(.23+.26*j)
			Signals.chevron(c,mark,-h.axis,11,MINT)

static func paint(c,d,fields):
	var power = .52 if c.options.values.low_flash else 1.0
	var t = 0.0 if c.options.values.reduced_motion else c.clock
	for h in fields:
		var k = Signals.progress(h)
		var p = h.pos+d
		match h.kind:
			"geyser":
				geyser(c,h,p,k,t,power)
			"cut":
				shear(c,h,p,k,t,power)
			"fan":
				bloom(c,h,p,k,t,power)
			"wave":
				breaker(c,h,p,k,t,power)
