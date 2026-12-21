extends RefCounted

# A tidal pool grows brighter as the old pumps fall silent. Its three
# luminous shoots follow a curved current into one central seed case.
const Hive = preload("res://world/hive.gd")
const Tide = preload("res://world/tide.gd")
const FRAME = Rect2(-220,-180,1880,1260)
const DARK = Color("09172a")
const ROOT = Color("28526a")
const VEIN = Color("44a3ae")
const MINT = Color("72ffd6")
const LEAF = Color("bbff68")
const PALE = Color("f0ffb1")

static func rosette(c,p,t,open,alive,hatched):
	var ink = LEAF if open else MINT if alive else ROOT
	c.halo(p,225,Color(DARK,.95))
	c.halo(p,178,Color(DARK,.92))
	for i in 14:
		var a = float(i)*TAU/14
		var v = Vector2.from_angle(a)
		var n = v.orthogonal()
		var reach = 105+18*sin(3.27*i)+8*sin(7.45*i)+12*open
		var sway = sin(t*1.38+i*.73)
		var base = p+v*19
		var knot = p+v*reach*.68+n*(14+sway*7)
		var end = p+v*reach+n*(3+sway*16)
		var stem = PackedVector2Array()
		for j in 9:
			var k = j*.125
			stem.append(base.lerp(knot,k).lerp(knot.lerp(end,k),k))
		c.draw_polyline(stem,Color(DARK,.8),7,true)
		c.draw_polyline(stem,ROOT.lerp(ink,.22),3.2,true)
		if alive:
			c.draw_polyline(stem,Color(ink,.55),1.2,true)
			if open:
				var flow = fposmod(t*.78+i*.12,1.0)
				var u = flow*8
				var at = floori(u)
				var light = stem[at].lerp(stem[at+1],u-at)
				c.draw_circle(light,2.4,PALE)
		c.draw_circle(end,4.5,DARK)
		c.draw_circle(end,2.85,ink)
		for j in 2:
			var k = 4+j*2
			var side = 1 if j%2==0 else -1
			var root = stem[k]
			var bud = root+side*n*(17+5*sway)+v*16
			var colors = PackedColorArray([DARK,ROOT,ink,VEIN])
			c.draw_polygon(PackedVector2Array([root,root+side*n*9,bud,root+v*13]),colors)
			c.draw_line(root,bud,Color(ink,.62),1,true)
			if alive:
				c.halo(bud,15,Color(ink,.55))
	var shells = 7
	for i in shells:
		var unit = Vector2.from_angle(i*TAU/shells+t*.045)
		var q = p+unit*(41+11*open)
		Hive.sprite(c,Hive.EGG,q+Vector2(5,8),54,Color("04171ab8"))
		c.draw_set_transform(q,Vector2.UP.angle_to(unit))
		Hive.sprite(c,Hive.EGG,Vector2.ZERO,52,Color("b2eeec") if alive else Color("47777f"))
		c.draw_set_transform(Vector2.ZERO)
	c.halo(p,87,Color(DARK,.94))
	if hatched:
		for i in 4:
			var heading = i*TAU*.25+t*.57
			var point = p+Vector2.from_angle(heading)*(98+13*cos(t+4.6*i))
			c.draw_set_transform(point,heading)
			Hive.sprite(c,Hive.MOTH,Vector2.ZERO,35,Color("93ffcb"))
			c.draw_set_transform(Vector2.ZERO)
			c.halo(point,22,Color(MINT,.52))
	elif open:
		Hive.sprite(c,Hive.GOLD,p,61,Color("ceffaf"))
	else:
		Hive.sprite(c,Hive.EGG,p,70,Color("abf5c4") if alive else Color("47809b"))

static func curve(a,b,t):
	# End tangents are shared by the light motes and their foam trails.
	return a.lerp(b,t)+Vector2(0,86)*sin(PI*t)

static func trail(c,a,b,t,quiet):
	if not Rect2(a,Vector2.ZERO).expand(b).intersects(FRAME):
		return
	for i in 21:
		var k = fposmod(i/21.0+t*.41,1.0)
		var opacity = .2+.7*sin(PI*k)
		var p = curve(a,b,k)
		var v = p.direction_to(curve(a,b,k+.02))
		var q = p+v.orthogonal()*7
		var tint = Color(LEAF if i%3==0 else MINT,opacity)
		c.draw_line(p-v*4,p+v*4,DARK,4,true)
		c.draw_line(p-v*4,p+v*4,tint,1.7,true)
		if i%7==0:
			c.draw_polyline(PackedVector2Array([q-v*6,p+v*2,p*2-q-v*6]),Color(DARK,.86),6,true)
			c.draw_polyline(PackedVector2Array([q-v*6,p+v*2,p*2-q-v*6]),LEAF,2.6,true)
		elif not quiet:
			c.draw_circle(q+v.orthogonal()*sin(t*2+i)*6,1.7,tint)

static func light(c,p,r,t,quiet,final):
	# The ring is the actual collection radius, independent of animation.
	c.halo(p,125,Color(LEAF,.42))
	c.draw_arc(p,r,0,TAU,72,Color(DARK,.82),6,true)
	c.draw_arc(p,r,0,TAU,72,Color(LEAF,.52),1.5,true)
	for i in 3:
		var a = i*TAU/3.0+.49*t
		c.draw_arc(p,r,a-.33,a+.33,24,LEAF,3.5,true)
		var unit = Vector2.from_angle(a)
		var head = p+unit*(r-8)
		var side = unit.orthogonal()*6
		c.draw_polyline(PackedVector2Array([head+unit*6+side,head,head+unit*6-side]),PALE,2,true)
	c.halo(p,51,Color(PALE,.44))
	if not final:
		var q = p+Vector2(0,4*sin(t*2.6))
		c.halo(q,58,Color(DARK,.93))
		Hive.sprite(c,Hive.WISP,q+Vector2(3,7),54,Color("031315be"))
		Hive.sprite(c,Hive.WISP,q,54,Color(.92,1.4,1.25))
		c.halo(q,27,Color(LEAF,.71))
		c.draw_circle(q,4.5,PALE)
	for j in 13:
		var k = fposmod(j*.419+t*.48,1.0)
		var spot = p+Vector2.from_angle(j*2.4-t*.73)*(45+23*k)
		c.draw_circle(spot,1.8,Color(PALE,.8 if quiet else .85*sin(k*PI)))

static func paint(c,brine,d):
	var record = c.run.record
	var quiet = c.options.values.reduced_motion
	var dim = quiet or c.options.values.low_flash
	var t = 0.0 if quiet else c.clock
	var current = brine.target(c)
	var nest = Tide.NEST+d
	var alive = Tide.count(record)==3
	var progress = brine.count(record)
	if FRAME.has_point(nest):
		rosette(c,nest,t,float(progress>=2),alive,progress==3)
	if not alive:
		return
	if current!=null:
		if progress<2:
			trail(c,current+d,brine.LIGHTS[progress+1]+d,t,dim)
		var point = current+d
		if FRAME.has_point(point):
			light(c,point,brine.RADIUS,t,dim,progress==2)
	# Each seed caught in the current shadows the pilot until it reaches
	# the nursery. They orbit outside the thruster trails, below weapons.
	if progress in [1,2] and not c.run.tide.active:
		var pilot = c.run.pos+d
		for i in progress:
			var a = t*2.35+i*PI
			for j in 7:
				var tail = pilot+Vector2.from_angle(a-j*.055)*69
				c.draw_circle(tail,3.8-j*.47,Color(MINT,.9-.12*j))
			var point = pilot+Vector2.from_angle(a)*69
			c.halo(point,27,Color(LEAF,.83))
			c.draw_circle(point,3.5,PALE)
	if brine.ripple>0 and not dim:
		var p = brine.last+d
		var k = clampf(1-brine.ripple/.87,0,1)
		for i in 3:
			c.draw_arc(p,26+(140+23*i)*sqrt(k),0,TAU,96,Color(MINT,(1-k)*.66),2,true)
		c.halo(p,192,Color(LEAF,.48*(1-k)))
