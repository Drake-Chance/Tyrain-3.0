extends RefCounted

const Rigs = preload("res://ui/foundry_rigs.gd")
const Metal = preload("res://ui/bridge_metal.gd")
const INK = Rigs.INK
const COOL = Color("6bffce")
const WARN = Color("ffca61")
const FIRE = Color("ff4b44")
const WHITE = Color("fff6b2")
const SIGHT = Rect2(-88,16,1616,864)
static var rim: ArrayMesh
static var shutter: ArrayMesh

static func bar(mold,width,y,height,tint):
	var a = Vector2(-width,y-height*.5)
	var b = Vector2(0,y-height*.5)
	var rise = Vector2(0,height)
	mold.triangle(a,b,b+rise,tint)
	mold.triangle(b+rise,a+rise,a,tint)

static func prepare():
	if not rim:
		var metal = Metal.new()
		metal.band(Vector2.ZERO,39,0,TAU,40,INK,5)
		metal.band(Vector2.ZERO,39,0,TAU,40,Color("715249"),2)
		rim = metal.mesh()
	if not shutter:
		var metal = Metal.new()
		for i in range(-2,3):
			var w = .87-.03*abs(i)
			bar(metal,w,i*13,11,INK)
			bar(metal,w,i*13,8,Color("494454"))
			bar(metal,w,i*13-3,1.5,Color("7c7581"))
		shutter = metal.mesh()

static func warning(h):
	return not h.live and h.timer<=h.delay

static func phase(h):
	return clampf(1-h.timer/(h.duration if h.live else h.delay),0,1)

static func lane(h):
	return Rect2(h.a-Vector2(h.radius,0),Vector2(h.radius*2,h.b.y-h.a.y))

static func heat(h):
	return FIRE if h.live and not h.hit else WARN if warning(h) else COOL

static func rails(c,r,span,h):
	var ink = heat(h)
	var charge = phase(h)
	var power = charge if warning(h) else 1-charge if h.live else 0.
	for side in [-1,1]:
		var x = r*side
		var foot = Vector2(x,span)
		var cap = Vector2(x,-span)
		var gauge = Vector2(side*8,0)
		c.draw_line(cap,foot,INK,3)
		c.draw_line(cap+gauge,foot+gauge,Color("746457"),12)
		c.draw_line(cap+gauge,foot+gauge,Color("181828"),8)
		for j in 18:
			var a = cap.lerp(foot,(j+.09)/18.)+gauge
			var b = cap.lerp(foot,(j+.88)/18.)+gauge
			var lit = (17-j if h.axis.y<0 else j)<power*18
			c.draw_line(a,b,ink if lit else Color("454350"),4)
		if warning(h):
			c.draw_dashed_line(cap,foot,ink,3,13)
		else:
			c.draw_line(cap,foot,WHITE if h.live and not h.hit else Color(ink,.63),3.2 if h.live else 1.8)

static func grates(c,r,span,h,t,mid):
	# Each shutter opens in place on the same clock as the damage strip.
	prepare()
	var ink = heat(h)
	var lead = phase(h)
	var spin = 1 if h.live else lead
	var spacing = span/3.
	c.draw_rect(Rect2(-r-16,-span,r*2+32,2*span),Color("0a0d1b"))
	for i in 6:
		var y = -span+spacing*(i+.5)
		if y+mid.y<20 or y+mid.y>865:
			continue
		var p = Vector2(0,y)
		var basis = Transform2D(t*.53*h.axis.y+i*.78,p+mid)
		Rigs.part(c,basis,Rigs.WHEEL,Vector2.ONE*86,Color("4c4456") if not h.live else Color("ff917a"))
		c.draw_set_transform(mid)
		c.halo(p,62,Color(ink,.52 if h.live or warning(h) else .14))
		c.draw_mesh(rim,null,Transform2D(0,p))
		for side in [-1,1]:
			var outer = Vector2((r-1)*side,0)
			var width = outer.x*(1-.62*spin)
			c.draw_mesh(shutter,null,Transform2D(0,p+outer).scaled_local(Vector2(width,1)))
			var light = p+outer*.84
			c.draw_line(light-Vector2(0,23),light+Vector2(0,23),INK,9)
			c.draw_line(light-Vector2(0,19),light+Vector2(0,19),Color(ink,.92),3)
		if i>0:
			var v = p.y-spacing*.5
			c.draw_line(Vector2(-r,v),Vector2(r,v),INK,8)
			c.draw_line(Vector2(-r,v-2),Vector2(r,v-2),Color("8e7e79"),2)
		if not h.live:
			for side in [-1,1]:
				var x = side*(12+lead*15)
				var axis = h.axis if warning(h) else Vector2(side,0)
				var q = p+Vector2(x,0)
				var wing = axis.orthogonal()*8
				var shape = PackedVector2Array([q-axis*5-wing,q+axis*3,q-axis*5+wing])
				c.draw_polyline(shape,INK,6,true)
				c.draw_polyline(shape,ink,2.3,true)

static func plume(c,r,span,h,t,quiet):
	var power = .59 if quiet else 1.
	var flow = h.axis.y
	var box = Rect2(-r,-span,r*2,span*2)
	c.draw_rect(box,Color(FIRE,.74*power))
	for side in [-1,1]:
		var center = Vector2(0,span)
		var edge = Vector2(side*r,span)
		var hot = Color("fff174",.79*power)
		var cold = Color("ec394a",.2*power)
		var top = Vector2(1,-1)
		c.draw_polygon(PackedVector2Array([center*top,edge*top,edge,center]),
			PackedColorArray([hot,cold,cold,hot]))
	# Loose filings are carried by the jet. The full field is bounded by
	# the grilles, including at reduced motion and on the first live frame.
	for j in 47:
		var seed = fposmod(j*1.712,1.)
		var speed = .56+seed*.49
		var f = fposmod(j*.1194+t*speed,1.)
		var x = r*(.79*sin(j*2.1)+.094*sin(f*12+j*2.7))
		var y = flow*(2*f-1)*span
		var a = Vector2(x,y)
		var q = a-h.axis*(7+seed*52)
		q.y = clampf(q.y,-span,span)
		var ink = WHITE if j%3 else WARN
		c.draw_line(q,a,Color(ink,power*(.49+.43*seed)),1.4+2.6*seed)
		if j%5==0:
			c.halo(a,39,Color(WHITE,.5*power))

static func paint(c,d,items,t,quiet):
	for h in items:
		var bounds = lane(h)
		var mid = bounds.get_center()+d
		if not SIGHT.intersects(Rect2(bounds.position+d,bounds.size)):
			continue
		var span = bounds.size.y*.5
		c.draw_set_transform(mid)
		grates(c,h.radius,span,h,t,mid)
		if h.live and not h.hit:
			plume(c,h.radius,span,h,t,quiet)
		rails(c,h.radius,span,h)
		c.draw_set_transform(Vector2.ZERO)
