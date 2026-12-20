extends RefCounted

# Distances on a 384-wide survey of each terrain tile. The caller retains
# its scale, reflection and scroll so the effects never drift off the painting.
const UNIT = 1440.0/384.0
const FALLS = [[Vector2(94,109),Vector2(104,154),6],[Vector2(346,305),Vector2(335,333),4],[Vector2(305,344),Vector2(293,390),6]]
const WATER = [Vector2(171,82),Vector2(163,162),Vector2(182,234),Vector2(134,351),
	Vector2(143,421),Vector2(218,476),Vector2(141,534),Vector2(156,601)]
const HEAT = [Vector2(205,93),Vector2(224,159),Vector2(242,243),Vector2(269,301),
	Vector2(213,429),Vector2(170,482),Vector2(182,583)]
const BOILERS = [Vector2(337,93),Vector2(70,495)]
const CHIMNEYS = [Vector2(315,30),Vector2(330,30),Vector2(367,12),Vector2(32,389),Vector2(43,447)]
const HIGHWAYS = [
	[[0,85],[26,98],[62,110],[92,116],[132,118],[159,115],[193,106],[221,91],[258,72],[288,62],[326,57],[357,57],[384,60]],
	[[0,526],[49,522],[86,514],[127,497],[163,477],[201,450],[231,433],[261,421],[300,415],[345,416],[384,422]]
]
const CANAL = [Vector2(166,185),Vector2(176,236),Vector2(190,289),Vector2(207,340),
	Vector2(231,396),Vector2(168,530),Vector2(186,616)]
const FOAM = Color("d6fbff")
const MAGMA = Color("ff932e")
const LIGHT = Color("64d8ff")
const DARK = Color("060e1f")
const SOUND = ["falls","furnace","crossing"]
const AUDIO_MARKS = [
	[Vector2(104,154),Vector2(293,390)],BOILERS,
	[Vector2(233,89),Vector2(140,495)]]
var roads = []

func crossing(plane,zone,dt):
	if plane.has("planet") or plane.get("campaign",false):
		return -1.0
	for p in AUDIO_MARKS[zone]:
		var y = p.y*UNIT+plane.y
		if y>=373 and y-dt*112.0<373:
			return 1440-p.x*UNIT if plane.flip else p.x*UNIT
	return -1.0

func ambience(g,dt):
	for plane in g.field.planes:
		var x = crossing(plane,g.sector,dt)
		if x>=0:
			g.sfx(SOUND[g.sector],x,.96 if plane.flip else 1.0)


func _init():
	for points in HIGHWAYS:
		var path = Curve2D.new()
		for pair in points:
			path.add_point(Vector2(pair[0],pair[1])*UNIT)
		roads.append(path)

func moving(c,plane):
	return not c.options.values.reduced_motion and not plane.has("planet") and not plane.get("campaign",false)

func paint(c,plane,zone,t,y):
	if not moving(c,plane):
		return
	match zone:
		0: valley(c,t,y)
		1: caldera(c,t,y)
		2: harbor(c,t,y,plane)

func valley(c,t,y):
	for item in FALLS:
		var rim = item[0]*UNIT
		var pool = item[1]*UNIT
		if y+rim.y>968 or y+pool.y< -60:
			continue
		for j in 24:
			var x = (sin(j*3.91)+.2*cos(j*1.53))*item[2]*UNIT*.74
			var f = fposmod(t*(1.25+.08*(j%4))+j*.137,1.0)
			var a = rim.lerp(pool,f*f)+Vector2(x*(1+.23*f),0)
			var b = rim.lerp(pool,minf(1,(f+.096)*(f+.096)))+Vector2(x*(1+.23*f),0)
			c.draw_line(a,b,Color(FOAM,.35*sin(PI*f)),1.1+j%3,true)
			var cloud = pool+Vector2(sin(j*9.77)*38*f,-41*f+6*sin(t+j))
			c.halo(cloud,27+59*f,Color(FOAM,.23*(1-f)))
		for j in 4:
			var phase = fposmod(t*.96+j*.25,1.)
			c.draw_arc(pool,8+48*phase,.24,2.78,16,Color(FOAM,.38*(1-phase)),1.6,true)
	for point in WATER:
		var p = point*UNIT
		if p.y+y< -80 or p.y+y>981:
			continue
		for j in 21:
			var u = fposmod(.44*t+j*.19,1.)
			var a = p+Vector2(39*cos(j*9.11)+9*sin(u*3.1),64*(u-.5)+24*sin(j*3.3))
			c.draw_line(a,a+Vector2(5+j%9,1),Color(FOAM,.33*sin(PI*u)),1.35,true)
	# A startled flock lifts from the jungle. The birds' projected shadows
	# slip downriver and separate from their bodies as they gain altitude.
	for n in 3:
		var start = Vector2([255,56,253][n],[163,314,548][n])*UNIT
		var age = (y+start.y+50)/112.0
		if age<0 or age>9.8:
			continue
		var dir = -1 if n!=1 else 1
		for j in 9:
			var dt = age-j*.092
			if dt<=0:
				continue
			var rise = smoothstep(.12,2.45,dt)
			var center = start+Vector2(dir*(dt*101-19*j+sin(j*7.3)*27),-dt*31+sin(j*3.49)*77)
			var flap = sin(j*2.44+dt*8)*.49+.51
			for layer in 2:
				var p = center+Vector2(1,1.66)*rise*52 if layer==0 else center
				var wing = Vector2(4*dir,10+flap*11)
				var hue = Color(DARK,.32) if not layer else Color("8ba9a9")
				var beak = Vector2(dir*8,-2)
				c.draw_colored_polygon(PackedVector2Array([p+beak,p+Vector2(-5*dir,2.7),p+Vector2(-10*dir,4),p+Vector2(-8*dir,.1),p+Vector2(3*dir,-2.7)]),hue)
				if layer:
					c.draw_circle(p+beak*.68,1.6,Color("efe9cd"))
				for side in [-1,1]:
					var elbow = p+Vector2(dir*4,wing.y*side*.52)
					var tip = p+Vector2(-dir*(2+flap*5),wing.y*side)
					var fore = Vector2(dir,0)
					var base = p+fore*2.6
					c.draw_colored_polygon(PackedVector2Array([base,elbow+fore,tip,elbow-fore*3.7,p-fore*3]),hue)
					if layer:
						c.draw_line(base,elbow+fore,Color("ccdccc"),1.3,true)
						c.draw_line(elbow,tip,Color("748496"),1,true)

func caldera(c,t,y):
	for spot in HEAT:
		var p = spot*UNIT
		if p.y+y< -60 or p.y+y>1100:
			continue
		c.halo(p,205+21*sin(t*2+p.y),Color(MAGMA,.27))
		for i in 23:
			var age = fposmod(t*(.48+.07*(i%4))+i*.217,1.)
			var x = sin(p.y+i*17)*58+age*44
			var a = p+Vector2(x,-129*age+cos(i*5.6)*46)
			c.draw_line(a,a+Vector2(2*sin(i),3+i%7),Color(MAGMA,.62*sin(age*PI)),1.7,true)
	for spot in BOILERS:
		var p = spot*UNIT
		if p.y+y< -100 or p.y+y>1130:
			continue
		var light = .52+.13*cos(t*3)+.06*sin(8*t+p.x)
		c.halo(p,177,Color(MAGMA,light))
		for i in 15:
			var age = fposmod(t*.7+i*.215,1.)
			var a = p+Vector2(48*sin(i*11.57),15*cos(i*.65))
			c.draw_arc(a,3+11*age,0,TAU,12,Color("ffcb64",.46*sin(PI*age)),1.6,true)
			c.halo(a,20*(1.-age),Color(MAGMA,.64))
	for n in CHIMNEYS.size():
		var p = CHIMNEYS[n]*UNIT
		if p.y+y< -60 or p.y+y>1210:
			continue
		for i in 19:
			var f = fposmod(t*.35+i/19.,1.)
			var a = p+Vector2((-153 if n>=3 else 81)*f+21*sin(i*2.453+t)*f,-156*f)
			c.halo(a,49+151*f,Color("79879e",.46*(1-f)))
		c.halo(p,32,Color(MAGMA,.71))
		c.draw_circle(p,3,Color("ffb077"))

func harbor(c,t,y,plane):
	# The patrol already occupies one deck on each crossing. The inbound
	# commuter cars use the other side so their lights stay off the escorts.
	for lane in roads.size():
		var route = roads[lane]
		var start = route.get_point_position(0)
		var end = route.get_point_position(route.point_count-1)
		if start.y+y< -60 or end.y+y>1030:
			continue
		var distance = route.get_baked_length()
		var sign_x = 1 if lane==0 else -1
		if plane.flip:
			sign_x *= -1
		var lead = fposmod(t*275+lane*511,distance+557)
		for i in 9:
			var location = lead-i*48
			if location<0 or location>distance:
				continue
			var u = location if sign_x>0 else distance-location
			var f = route.sample_baked_with_rotation(u,true)
			var front = f.x*sign_x
			var p = f.origin+f.y*15*sign_x
			var a = p-front*18
			var b = p+front*18
			c.draw_line(a,b,DARK,16,true)
			c.draw_line(a,b,Color("385c77"),12,true)
			c.draw_line(a-f.y*3,b-f.y*3,Color("97bbd5"),2,true)
			c.draw_line(a+f.y*3,b+f.y*3,Color("0b1a36"),5,true)
			for j in 5:
				var w = a.lerp(b,.14+j*.18)+f.y*3
				c.draw_line(w,w+front*3,Color("91e8fb"),2,true)
			if i==0:
				c.halo(b+front*11,57,Color(LIGHT,.75))
				c.draw_line(b-f.y*5,b+f.y*5,FOAM,2,true)
			if i==8:
				c.draw_line(a-f.y*5,a+f.y*5,Color("e36191"),2,true)
	for point in CANAL:
		var p = point*UNIT
		if p.y+y< -80 or p.y+y>990:
			continue
		for i in 17:
			var phase = fposmod(t*.92+i*.49,1.)
			var a = p+Vector2(82*cos(i*2.47),79*sin(i*9.159))
			c.draw_arc(a,1+19*phase,0,TAU,16,Color(LIGHT,.24*(1-phase)),1.2,true)
	for j in 110:
		var p = Vector2(fposmod(j*273,1440),fposmod(j*227+t*566,1080)-y-112)
		if p.y<0 or p.y>2560:
			continue
		c.draw_line(p,p+Vector2(-3,23+j%29),Color(LIGHT,.15),1.2,true)
