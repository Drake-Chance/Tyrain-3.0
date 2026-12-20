extends RefCounted

# Each route's objective changes the geometry of its final engagement.
# Both the hit test and the drawing use these functions and the same timer.
const ICE = Color("79dcff")
const TRACK = Color("ffaf47")
const BLOOM = Color("f179ff")
const POWER = Color("ff6442")
const MINT = Color("61ffbf")
const HELP = [
	"Whitecap   /   Steer through the three green gaps",
	"Iron Marshal   /   Get off the rails before the trains arrive",
	"Orchid   /   Dodge the petals or fly into the green center",
	"Sundown   /   Follow the moving shelter between the red walls"
]
const BONUS = ["Wider gaps in ice waves","Fewer armed tracks","Larger safe center","Wider moving shelter"]
const PERIOD = 1.07
const RAILS = 7
const TRACK_STEP = 217
const RAIL_SPEED = 1030
const ORBIT = 217
const PETALS = 7
const LENGTH = 3.75
# Time and signed distance of each turning point. The first line describes
# the original Sundown sine. Later patrols ease through uneven switchbacks.
const PATHS = [
	[[0.,0.],[LENGTH*.25,197.],[LENGTH*.75,-197.],[LENGTH,0.]],
	[[0.,0.],[.83,173.],[2.15,-125.],[3.66,190.],[4.54,0.]],
	[[0.,0.],[.73,159.],[2.03,-139.],[3.52,179.],[4.98,-154.],[5.7,0.]]
]
var route = 0
var pace = 1.0
var focus = Vector2.ZERO
var level = 1
var weakened = false
var turn = 1
var extra_room = 0.0

func prepare(game):
	level = game.difficulty
	weakened = game.frontier.earned
	focus = game.pilot
	turn = 1 if focus.x<720 else -1
	match game.frontier.active:
		0: focus.x = clampf(focus.x,285,1155)
		2: focus = Vector2(clampf(focus.x+turn*ORBIT,286,1154),clampf(focus.y,382,612))
		3: prepare_shelter(focus,level,weakened)

func prepare_shelter(pilot,difficulty,wide,margin=0.0,pattern=0,rate=1.0):
	route = pattern
	pace = rate
	focus = Vector2(clampf(pilot.x,335,1105),pilot.y)
	turn = 1 if focus.x<720 else -1
	level = difficulty
	weakened = wide
	extra_room = margin

func gap(i):
	return focus.x+turn*[120,-106,93][i]

func crest(i,t):
	return 67+515*(t-PERIOD*i)

func opening():
	return 124-12*level+int(weakened)*55

func track_live(i):
	return not weakened or abs(i)%2==0

func track_start(i):
	return .99*(abs(i)%3)

func rail_x(i,y):
	return focus.x+TRACK_STEP*i+turn*.24*(y-focus.y)

func engine(i,t):
	return -70+(t-track_start(i))*RAIL_SPEED

func bud(i,t):
	var theta = (PI if turn>0 else 0.0)+TAU*i/PETALS
	return focus+Vector2.from_angle(theta+turn*maxf(t,0)*(.93+.16*level))*ORBIT

func pollen():
	return 76+level*7-int(weakened)*34

func duration():
	return PATHS[route].back()[0]/pace

func turn_time(i):
	return PATHS[route][i][0]/pace

func segment(t):
	var path = PATHS[route]
	for i in range(1,path.size()-1):
		if t<turn_time(i):
			return i-1
	return path.size()-2

func heading(i):
	return turn if i%2==0 else -turn

func center(t):
	if route==0:
		return focus.x+turn*197*sin(maxf(0,t)*(TAU/duration()))
	var path = PATHS[route]
	var i = segment(t)
	var a = path[i]
	var b = path[i+1]
	return focus.x+turn*lerpf(a[1],b[1],smoothstep(a[0],b[0],t*pace))

func shelter(t):
	return 140-level*13+int(weakened)*67+extra_room+615*(1-smoothstep(0,.66,t))

func danger(world,t,p):
	if t<0:
		return false
	match world:
		0:
			for i in 3:
				if absf(p.y-crest(i,t))<21 and absf(p.x-gap(i))>opening():
					return true
		1:
			for i in range(-RAILS,RAILS+1):
				if track_live(i) and absf(rail_x(i,p.y)-p.x)<54 and absf(engine(i,t)-p.y)<132:
					return true
		2:
			for i in PETALS:
				if p.distance_squared_to(bud(i,t))<pollen()*pollen():
					return true
		3:
			return absf(p.x-center(t))>shelter(t)
	return false

func draw(c,attack):
	var t = attack.t
	match attack.kind:
		3: ice(c,attack,t)
		4: railway(c,attack,t)
		5: orchid(c,attack,t)
		6: shelter_walls(c,attack,t)

func ice(c,a,t):
	for i in 3:
		var y = crest(i,t)
		if y>934 or t<i*PERIOD-a.warn:
			continue
		var x = gap(i)
		var size = opening()
		if y<80:
			# Separate the incoming markers from the top HUD.
			var at = 169+45*i
			var fraction = 1-clampf((i*PERIOD-t)/a.warn,0,1)
			c.box(x-size,at-15,size*2,30,Color(c.INK,.84))
			c.box(x-size,at+11,size*2*fraction,4,MINT)
			c.middle(x,at+6,"GAP  %d"%(i+1),16,MINT,true)
			continue
		for sign_x in [-1,1]:
			var edge = Vector2(x+sign_x*size,y)
			var dir = Vector2.RIGHT*sign_x
			var stop = Vector2(-3 if sign_x<0 else 1443,y)
			c.draw_line(edge,stop,Color(ICE,.31),42,true)
			c.draw_line(edge,stop,ICE,18,true)
			for j in int(edge.distance_to(stop)/36):
				var p = edge+dir*(j*36+16)
				c.draw_colored_polygon(PackedVector2Array([p-dir*15,p+Vector2.DOWN*(19-abs(j%4-2)*3),p+dir*15,p+Vector2.UP*17]),c.ICE)
			a.line(c,edge+Vector2.UP*36,edge+Vector2.DOWN*36,MINT,5)
			a.arrow(c,edge-dir*29,-dir,MINT)
		c.draw_line(Vector2(x-size,y),Vector2(x+size,y),Color(MINT,.26),3)
		c.box(x-size,y,size*2,42,Color(MINT,.09))

func railway(c,a,t):
	var dir = Vector2(turn*.24,1).normalized()
	var tilt = Vector2.DOWN.angle_to(dir)
	for i in range(-RAILS,RAILS+1):
		var age = t-track_start(i)
		if not track_live(i) or age< -a.warn or age>1.11:
			continue
		var y = engine(i,t)
		var start = Vector2(rail_x(i,76),76)
		var end = Vector2(rail_x(i,870),870)
		var live = age>=0
		c.draw_line(start,end,Color(TRACK,.07 if live else .14),108,true)
		for side in [-1,1]:
			var shift = Vector2(side*54,0)
			a.line(c,start+shift,end+shift,TRACK,2)
		if not live:
			for mark in range(158,880,111):
				var p = Vector2(rail_x(i,mark),mark)
				a.arrow(c,p,dir,TRACK)
				a.arrow(c,p-dir*17,dir,TRACK)
		else:
			var point = Vector2(rail_x(i,y),y)
			var outline = PackedVector2Array()
			for delta in [Vector2(-54,-132),Vector2(54,-132),Vector2(54,132),Vector2(-54,132)]:
				outline.append(Vector2(rail_x(i,y+delta.y)+delta.x,y+delta.y))
			c.draw_colored_polygon(outline,Color(POWER,.55))
			outline.append(outline[0])
			c.draw_polyline(outline,POWER,4,true)
			c.Frontier.sprite(c,1,point-dir*64,tilt,128)
			c.Frontier.sprite(c,4,point+dir*64,tilt,128)
			c.halo(point+dir*126,49,TRACK)

func orchid(c,a,t):
	var r = pollen()
	var safe = ORBIT-r-6
	c.draw_circle(focus,safe,Color(MINT,.11))
	c.ring(focus.x,focus.y,safe,MINT,3)
	if t<0:
		c.middle(focus.x,focus.y+7,"SHELTER",17,MINT,true)
	for i in PETALS:
		var p = bud(i,t)
		var normal = focus.direction_to(p)
		c.draw_circle(p,r,Color(BLOOM,.38 if t>=0 else .10))
		c.ring(p.x,p.y,r,BLOOM,4)
		c.ring(p.x,p.y,r-5,Color(c.ICE,.61),2)
		var angle = 0 if c.options.values.reduced_motion else t
		c.Frontier.sprite(c,2,p,angle,r*1.64)
		if t>=0:
			for j in 7:
				c.draw_circle(p+Vector2.from_angle(angle+j*TAU/7.0)*(r-13),4,c.ICE)
		else:
			c.draw_arc(p,r+3,-PI*.5,TAU*(1+t/a.warn)-PI*.5,42,c.ICE,4,true)
			a.arrow(c,p-normal.orthogonal()*turn*(r+7),-normal.orthogonal()*turn,BLOOM)

func shelter_walls(c,a,t):
	var x = center(t)
	var size = shelter(maxf(.66,t))
	var active = shelter(maxf(0,t))
	var flicker = 0 if c.options.values.reduced_motion else sin(16*t)*5
	var speed = heading(segment(t))
	c.box(x-size,78,size*2,785,Color(MINT,.115))
	for y in range(190,850,144):
		a.arrow(c,Vector2(x+speed*41,y),Vector2(speed,0),MINT)
	for side in [-1,1]:
		var target = x+size*side
		a.line(c,Vector2(target,79),Vector2(target,862),MINT,3)
		if t<0:
			for y in range(195,850,80):
				var p = Vector2(target+side*47,y)
				a.arrow(c,p,Vector2(-side,0),POWER)
			continue
		var edge = x+side*active
		var margin = 1445 if side==1 else -5
		if side*(margin-edge)<=0:
			continue
		c.box(minf(margin,edge),76,absf(margin-edge),794,Color(POWER,.23))
		for y in range(92,867,39):
			c.line(edge,y,margin,y,Color(POWER,.41),2)
		c.line(edge,75,edge,870,POWER,13)
		c.line(edge+side*(7+flicker),77,edge+side*(7+flicker),866,c.ICE,3)
