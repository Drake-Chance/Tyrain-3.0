extends RefCounted

# A pair of drone emitters triangulates a fixed diagonal. Keeping the beam
# stationary after the warning lets pilots steer an enemy through it.
const DRONE = "res://assets/cutter.png"
const EXIT = .52
const FINAL_WARNING = .52
const HEAT = Color("ff395b")
const AIM = Color("ffc046")
const WIDTH = 41.0
const HOLD = [0.,5.9,4.8,4.2]
const WARN = [0.,2.1,1.85,1.58]
const IDLE = [0.,10000.,32.,24.]
const POWER = [27.,41.,86.]
const LIVE = 2.15
const SPAN = 425.
var resting = Vector2.ZERO
var dwell = .0
var interval = .0
var wake = 9.
var age = .0
var departure = .0
var warning = .0
var level = 0
var active = false
var origin = Vector2.ZERO
var axis = Vector2.RIGHT
var bursts = 0
var broken = 0
var friendly = 0
var hits = 0
var lock_level = 0
var previous_hit = false
var next_arc = .0
var can_hit = .0

func reset():
	departure = 0
	dwell = 0
	interval = 0
	wake = 9.
	active = false
	resting = Vector2.ZERO
	bursts = 0
	broken = 0
	friendly = 0
	hits = 0
	lock_level = 0
	previous_hit = false

func permitted(g):
	return g.standard_sector() and g.frontier.active<0 and (g.difficulty>=1 or g.command.rank) and g.wave in range(1,7) and not g.wyrm.active and not g.fleet.ending

func distance(p):
	var delta = p-origin
	return (delta-axis*clampf(delta.dot(axis),-SPAN,SPAN)).length()

func target(g):
	departure = 0
	level = 3 if g.command.rank else g.difficulty
	lock_level = mini(2,lock_level+1) if previous_hit and origin.distance_to(g.pilot)<=92 else 0
	previous_hit = false
	origin = g.pilot
	var angle = [0.67,-.84,.94,-.62][(bursts+g.sector)%4]
	if origin.x<240 or origin.x>1200:
		angle = absf(angle)*(1 if (origin.x-720)*(origin.y-450)>0 else -1)
	axis = Vector2.from_angle(angle)
	age = -WARN[level]
	warning = -age
	next_arc = .0
	can_hit = .0
	active = true
	bursts += 1
	interval = 0
	dwell = 0
	if bursts==1:
		g.field.radio("Cutters    /    Leave the striped lane or pulse to disable it")
	g.sfx("clamp",origin.x,1+.055*lock_level)

func clear(g):
	active = false
	resting = g.pilot
	dwell = 0
	wake = 1.45
	interval = 0

func pulse(g):
	if not active:
		return
	for side in [-1,1]:
		g.burst(origin+axis*SPAN*side,g.AQUA,9)
	g.popup(origin,"CUTTERS OFFLINE",g.GREEN)
	broken += 1
	previous_hit = false
	lock_level = 0
	clear(g)

func tick(g,dt):
	departure = maxf(0,departure-dt)
	if g.tide.active or not permitted(g):
		if active:
			clear(g)
		return
	if previous_hit and origin.distance_to(g.pilot)>92:
		previous_hit = false
	if not active:
		wake -= dt
		if wake>0:
			return
		interval += dt
		if resting.distance_squared_to(g.pilot)>92*92:
			dwell = 0
			resting = g.pilot
		dwell += dt
		level = 3 if g.command.rank else g.difficulty
		if (dwell>=HOLD[level] or interval>=IDLE[level]-g.command.rank*1.4) and g.enemies:
			target(g)
		return
	var prior = age
	age += dt
	if age<0:
		if prior< -FINAL_WARNING and age>= -FINAL_WARNING:
			g.sfx("ignition")
		return
	if age>=LIVE:
		clear(g)
		departure = EXIT
		return
	if prior<0:
		g.sfx("cutter",origin.x,1-.045*lock_level)
	if age>=can_hit and g.immune<=0 and distance(g.pilot)<=WIDTH:
		hits += 1
		can_hit = age+.82
		previous_hit = true
		g.damage(POWER[lock_level],axis.orthogonal())
	if age<next_arc:
		return
	next_arc += .3
	for e in g.enemies.duplicate():
		if e.hp>0 and e.pos.y>87 and distance(e.pos)<=WIDTH+e.radius*.5:
			g.strike(e,62,g.Logbook.SURFACE)
			friendly += 1
	for site in g.field.targets.duplicate():
		if site.hp>0 and site.pos.y>80 and distance(site.pos)<=WIDTH+site.radius*.5:
			g.field.strike(g,site,77,g.Logbook.SURFACE)
			friendly += 1


# Art faces down. The painted lens is 43.3% down the sprite. Its location
# stays fixed at the end of the dangerous segment while the beam is live.
func emitter(g,p,heading,charge,live,calm,fade=1.0):
	var color = HEAT if live else AIM
	var tilt = heading-PI*.5
	var scale_factor = .95+.07*lock_level
	var texture = g.Textures.fetch(DRONE)
	var rect = Rect2(-52,-45,104,104)
	g.draw_set_transform(p+Vector2(7,11),tilt,Vector2.ONE*scale_factor)
	g.draw_texture_rect(texture,rect,false,Color("010414a8")*Color(1,1,1,fade))
	g.draw_set_transform(p,tilt,Vector2.ONE*scale_factor)
	var thrust = 1.0 if calm else .91+.09*sin(39*age)
	for side in [-1,1]:
		var flame = Vector2(14*side,-34)
		var tip = flame+Vector2.UP*(10+13*(1-charge))*thrust
		g.halo(flame,18,Color(AIM,.4*fade))
		g.draw_line(flame,tip,Color("e52b0c",.42*fade),8,true)
		g.draw_line(flame,flame.lerp(tip,.82),Color("ff9b41",.88*fade),4,true)
		g.draw_line(flame,flame.lerp(tip,.57),Color("fff0cc",fade),2,true)
	g.draw_texture_rect(texture,rect,false,Color(1,1,1,fade))
	var shine = fade*(.46 if calm else .84)
	var fill = smoothstep(.0,1.0,charge)
	var radius = 7+8*fill
	g.halo(Vector2.ZERO,radius*2.7,Color(color,shine))
	for side in [-1,1]:
		var prong = Vector2(23.5*side,45)
		if fill>0:
			g.draw_line(Vector2.ZERO,prong,Color(color,.45*shine*fill),2,true)
			g.halo(prong,8+10*fill,Color(color,shine*fill))
			g.draw_circle(prong,1.5+1.7*fill,Color(g.ICE,fade*fill))
	if live:
		g.draw_line(Vector2.ZERO,Vector2(0,46),Color(color,.62*fade),15,true)
		g.draw_line(Vector2.ZERO,Vector2(0,46),Color("fff3ca",fade),5,true)
	else:
		for i in 4:
			var a = i*TAU/4
			g.draw_arc(Vector2.ZERO,17,a,a+fill*1.42,10,Color(g.ICE,fade),1.7,true)
	g.draw_circle(Vector2.ZERO,4+4*fill,Color(g.ICE,fade))
	g.draw_set_transform(Vector2.ZERO)

func withdraw(g):
	if departure<=0:
		return
	var t = 1.0-departure/EXIT
	var still = g.options.values.reduced_motion
	for side in [-1,1]:
		var p = origin+side*axis*SPAN
		if not still:
			p += side*(axis*215*t*t+axis.orthogonal()*125*t)
		var heading = (-side*axis).angle()-(0.0 if still else t*2.45)
		emitter(g,p,heading,0,false,true,1-smoothstep(.0 if still else .2,1,t))

func draw(g):
	if not active:
		withdraw(g)
		return
	var still = g.options.values.reduced_motion
	var calm = still or g.options.values.low_flash
	var live = age>=0
	var tint = HEAT if live else AIM
	var progress = clampf(1+age/warning,0,1)
	var open = 1.0 if still else smoothstep(0,.32,progress)
	var head = origin-axis*SPAN
	var tail = origin+axis*SPAN
	var normal = axis.orthogonal()
	var boundary = normal*WIDTH
	var back = Color("1b071ae6")
	# Draw only the dangerous width. The drones themselves are above the ship.
	g.draw_line(head,tail,Color(tint,.28 if live else .105),WIDTH*2,true)
	for side in [-1,1]:
		var a = head+boundary*side
		var b = tail+boundary*side
		g.draw_line(a,b,back,4,true)
		g.draw_line(a,b,tint,2,true)
		if live:
			for i in 18:
				var f = i/18.0 if still else fposmod(i/18.0+side*age*.32,1)
				var pos = a.lerp(b,f)
				g.draw_line(pos,pos+axis*9+normal*side*6,Color(tint,.84),3,true)
		else:
			for i in 24:
				var pos = a.lerp(b,(i+.5)/24.)
				g.draw_line(pos,pos+axis*7-normal*14*side,Color(tint,.82),3,true)
			var fill = 1 if still else progress
			g.draw_line(a,a.lerp(b,fill*.5),g.ICE,3,true)
			g.draw_line(b,b.lerp(a,fill*.5),g.ICE,3,true)
	if live:
		g.draw_line(head,tail,Color(HEAT,.4),38,true)
		g.draw_line(head,tail,HEAT,19,true)
		g.draw_line(head,tail,Color("ffb699"),11,true)
		g.draw_line(head,tail,Color("ffdabe") if calm else g.ICE,6,true)
		if not calm:
			for index in 2:
				var path = PackedVector2Array([head])
				for i in range(1,34):
					var r = .5+.37*sin(age*18+i*2.8+index)
					path.append(head.lerp(tail,i/34.)+boundary*(index*2-1)*r)
				path.append(tail)
				g.draw_polyline(path,Color("ffaea4"),1.75,true)
	else:
		g.draw_dashed_line(head,tail,Color(AIM,.85),2.5,14,true,true)
		for side in [-1,1]:
			var pulse = 0 if still else 17*progress
			for i in 2:
				var p = origin+normal*side*(WIDTH+18+17*i+pulse)
				var base = p-normal*side*9
				var arrow = PackedVector2Array([base-axis*13,p,base+axis*13])
				g.draw_polyline(arrow,back,7,true)
				g.draw_polyline(arrow,AIM,3,true)
	var shift = 142*(1.0-open)*axis
	emitter(g,head-shift,axis.angle(),progress,live,calm)
	emitter(g,tail+shift,axis.angle()+PI,progress,live,calm)

func countdown(g):
	if not active:
		return
	var live = age>=0
	var tint = HEAT if live else AIM
	var point = origin+axis*(-213 if origin.x>720 else 213)
	if point.y<146 or point.y>791:
		point = origin-axis*(-213 if origin.x>720 else 213)
	point = point.clamp(Vector2(107,158),Vector2(1333,791))
	var stage = ["I","II","III"][lock_level]
	var note = "CUTTERS %s    %.1f s"%[stage,maxf(0,LIVE-age)] if live else "EVADE %s    %.1f s"%[stage,-age]
	g.frame(Rect2(point.x-80,point.y-16,160,32),g.INK,tint)
	g.middle(point.x,point.y+6,note,17,tint,true)
	for i in 3:
		g.box(point.x-79+53*i,point.y+16,51,4,tint if i<=lock_level else g.STEEL)
