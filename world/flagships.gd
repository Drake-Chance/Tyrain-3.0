extends RefCounted

# All seven attacks use the same coordinates for the colored guides and damage.
# The boss keeps taking damage and can be killed at any point in the wind-up.
const ORDERS = [
	"Warden   /   Fly inside the green wedge or dash through the ring",
	"Furnace   /   Leave the marked vents before they erupt",
	"Archon   /   Follow the arrows to stay between the turning beams"
]
const Planets = preload("res://world/frontier_patterns.gd")
const DURATION = [3.6,2.65,2.35,3.75,3.12,3.5,Planets.LENGTH]
const DAMAGE = [38,42,34,36,44,31,29]
var planets = Planets.new()
const EMBER = Color("ff613e")
const MINT = Color("4cffbf")
const HEAT = Color("ffac38")
const VIOLET = Color("ed6cff")
const INNER = 93.0
const SPEED = 456.0
const TURN = 1.12
const RAYS = 6
var host = null
var kind = -1
var origin = Vector2.ZERO
var heading = 0.0
var width = .23
var turn = 1
var warn = 0.0
var t = 0.0
var delay = 0.0
var open = 0.0
var clean = true
var attacks = 0
var dodged = 0
var vents = []
var drifting = 0.0

func reset():
	host = null
	kind = -1
	vents.clear()
	delay = 0.0
	t = 0.0
	open = 0.0
	drifting = 0.0
	attacks = 0
	dodged = 0
	clean = true

func watch(game,boss):
	if game.difficulty>0 or game.command.rank>0:
		host = boss

func begin(game):
	kind = 3+host.planet if host.has("planet") else game.sector
	attacks += 1
	origin = host.pos
	turn = 1 if origin.x<720 else -1
	if kind==2:
		turn = -1 if game.pilot.x<720 else 1
	warn = (2.18 if kind!=1 else 1.52)-game.difficulty*.15
	t = -warn
	clean = true
	var aim = origin.direction_to(game.pilot)
	heading = aim.angle()
	if kind>=3:
		planets.prepare(game)
		game.field.radio(Planets.HELP[kind-3])
		game.sfx("alarm")
		return
	if kind==0:
		# Move the opening toward the center to keep both edges reachable.
		var angle = atan2(720-origin.x,420)
		var other = clampf(atan2(aim.x,aim.y),-1.25,1.25)
		var offset = clampf(angle-other,-.41,.41)
		heading = PI*.5-clampf(other+(offset if absf(offset)>.29 else .35*turn),-1.12,1.12)
		width = .295-.029*game.difficulty
	elif kind==1:
		vents.clear()
		# Subsequent rings erupt slightly later, leaving room to cut back.
		var center = game.pilot
		vents.append(center)
		for i in 6:
			var a = heading+.16*attacks+i*TAU/6
			vents.append(center+Vector2.from_angle(a)*318)
	else:
		heading -= turn*.19
	game.field.radio(ORDERS[kind])
	game.sfx("alarm")

func radius():
	return INNER+maxf(0,t)*SPEED

func vent_start(i):
	return 0.0 if i==0 else 1.0 if i%2 else 1.87

func axis(i):
	return Vector2.from_angle(heading+i*TAU/RAYS+turn*TURN*maxf(0,t)/DURATION[2])

func danger(p):
	if kind<0 or t<0 or t>=DURATION[kind]:
		return false
	if kind>=3:
		return planets.danger(kind-3,t,p)
	var delta = p-origin
	match kind:
		0:
			return absf(delta.length()-radius())<19 and absf(angle_difference(heading,delta.angle()))>width
		1:
			for i in vents.size():
				var age = t-vent_start(i)
				if age>=0 and age<.62 and p.distance_squared_to(vents[i])<139*139:
					return true
		2:
			for i in RAYS:
				var ray = axis(i)
				if delta.dot(ray)>=INNER and absf(delta.cross(ray))<17:
					return true
	return false

func tick(game,dt):
	if not host or host.hp<=0:
		return
	open = maxf(0.0,open-dt)
	drifting = maxf(0.0,drifting-dt)
	if kind<0:
		delay -= dt
		var mark = .5 if game.difficulty<2 and game.command.rank==0 else .72
		if delay<=0 and host.hp<=host.max*mark and host.age>2.0 and host.pos.y>145:
			begin(game)
		return
	t += dt
	if t>=0 and t-dt<0:
		game.sfx("laser" if kind!=1 else "rupture")
	if danger(game.pilot) and game.immune<=0:
		# A stray shot from an earlier volley cannot cancel this dodge.
		clean = false
		game.damage(DAMAGE[kind],origin-game.pilot)
	if t>=DURATION[kind]:
		if clean:
			open = 4.0
			dodged += 1
			game.field.radio("Attack evaded   /   +35% damage to the core for 4s")
			game.sfx("up")
		drifting = .85
		delay = maxf(5.5,11.0-game.difficulty-0.6*game.command.rank)
		kind = -1

func line(c,start,end,color,weight=4):
	c.draw_line(start,end,Color(c.INK,.65),weight+4,true)
	c.draw_line(start,end,color,weight,true)

func arrow(c,p,dir,color):
	var tail = p-dir*13
	line(c,tail+dir.orthogonal()*12,p,color)
	line(c,tail-dir.orthogonal()*12,p,color)

func ring(c):
	var size = radius()
	var ray = Vector2.from_angle(heading)
	var path = PackedVector2Array([origin+ray*INNER])
	for i in 12:
		path.append(origin+ray.rotated(lerpf(-width,width,i/11.0))*1650)
	c.draw_colored_polygon(path,Color(MINT,.1))
	for side in [-1,1]:
		var dir = ray.rotated(side*width)
		line(c,origin+dir*maxf(size,130),origin+dir*1680,Color(MINT,.78),2)
		if t>=0:
			c.draw_circle(origin+dir*size,10,MINT)
	for r in range(200,1401,145):
		if r>size:
			arrow(c,origin+ray*r,ray,MINT)
	if t>=0:
		for style in [[Color(EMBER,.25),39],[EMBER,20],[Color("ffeaca"),6]]:
			c.draw_arc(origin,size,heading+width,heading+TAU-width,166,style[0],style[1],true)
	else:
		for i in 27:
			var a = heading+width+(TAU-2*width)*i/27
			c.draw_arc(origin,150,a,a+.113,7,EMBER,4,true)

func furnace(c):
	for i in vents.size():
		var p = vents[i]
		var phase = t-vent_start(i)
		if phase>=.62 or phase< -warn:
			continue
		var live = phase>=0
		var f = 1+minf(0,phase)/warn
		c.draw_circle(p,139,Color(HEAT,.34 if live else .09))
		c.draw_arc(p,139,0,TAU,75,Color(c.INK,.73),7,true)
		c.draw_arc(p,139,0,TAU,75,Color(EMBER,.76),3,true)
		c.draw_arc(p,138,-PI*.5,TAU*f-PI*.5,72,HEAT,6,true)
		if live:
			c.draw_circle(p,110,Color(EMBER,.42))
			c.draw_circle(p,72,Color(HEAT,.57))
			c.draw_circle(p,33,Color("ffedbb"))
			for j in 22:
				var dir = Vector2.from_angle(TAU*j/22)
				var r = 117-(j*13%60)
				c.draw_line(p+dir*r,p+dir*(r+18),HEAT,3,true)
		else:
			c.draw_arc(p,115-86*f,0,TAU,60,Color(HEAT,.55),2,true)
			for j in 4:
				var dir = Vector2.from_angle(j*PI*.5)
				arrow(c,p+dir*141,dir,HEAT)

func sweep(c):
	for i in RAYS:
		var ray = axis(i)
		var a = origin+ray*INNER
		var b = origin+ray*1650
		if t>=0:
			c.draw_line(a,b,Color(VIOLET,.35),37,true)
			c.draw_line(a,b,VIOLET,16,true)
			c.draw_line(a,b,c.ICE,5,true)
		else:
			for r in range(99,1620,42):
				line(c,origin+ray*r,origin+ray*(r+28),VIOLET,4)
		for r in [184,357,568,834]:
			var dir = ray.rotated(turn*.16)
			arrow(c,origin+dir*r,dir.rotated(turn*PI*.5),VIOLET)

func draw(c):
	if not host or host.hp<=0:
		return
	if open>0:
		var p = host.pos
		c.draw_arc(p,111,0,TAU,80,MINT,3,true)
		c.draw_arc(p,117,-PI*.5,TAU*open/4.0-PI*.5,80,MINT,5,true)
	if kind<0:
		return
	match kind:
		0: ring(c)
		1: furnace(c)
		2: sweep(c)
		_: planets.draw(c,self)
	if t<0 and kind!=1:
		c.draw_arc(origin,113,-PI*.5,TAU*(1+t/warn)-PI*.5,77,HEAT,6,true)
