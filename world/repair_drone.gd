extends RefCounted

# One pass per regular sortie. A collision during a dash transfers a single
# pack. A miss, a refit or a later hull emergency cannot summon another.
const LIFE = 7.6
const NEED = .24
const RADIUS = 57.0
const AMOUNT = [46,39,32,25]
var sent = false
var active = false
var caught = false
var delay = 0.0
var age = 0.0
var side = 1
var p = Vector2.ZERO
var velocity = Vector2.ZERO

func reset():
	sent = false
	active = false
	caught = false
	age = 0
	delay = 0

func location(t):
	var ratio = clampf(t/LIFE,0,1)
	var inward = 1.0-pow(1.0-minf(1,ratio*2.0),3)
	var advance = 512*inward-713*pow(maxf(0,ratio*2-1),2)
	return Vector2(720+side*(784-advance),406+238*ratio+sin(ratio*TAU*1.46)*86)

func tick(g,dt):
	if not active:
		if sent or not g.standard_sector() or g.command.rank or g.fleet.ending:
			return
		if g.wyrm.active or g.hull<=0 or g.hull>g.stats[5]*NEED:
			delay = 0
			return
		delay += dt
		if delay<.65:
			return
		active = true
		sent = true
		side = -1 if g.pilot.x>720 else 1
		p = location(0)
		g.field.radio("Repair drone    /    Dash through the green ring for +%d hull"%AMOUNT[g.difficulty])
		g.sfx("reform",720+side*561)
	age += dt
	if age>=LIFE or g.wyrm.active:
		active = false
		return
	p = location(age)
	velocity = (location(age+.01)-location(age-.01))*50
	if g.burst_time>0 and p.distance_squared_to(g.pilot)<=RADIUS*RADIUS:
		active = false
		caught = true
		var before = g.hull
		g.restore_hull("Repair drone",minf(g.stats[5],g.hull+AMOUNT[g.difficulty]))
		g.popup(g.pilot,"+%d HULL"%roundi(g.hull-before),g.GREEN)
		g.field.radio("Repair drone    /    Transfer complete")
		g.sfx("recover",p.x)

func paint(g):
	if not active:
		return
	var still = g.options.values.reduced_motion
	var q = .0 if still else age
	var ink = Color("061223")
	var metal = Color("94accb")
	var light = Color("e5edf3")
	g.halo(p,87,Color(g.GREEN,.31))
	g.ring(p.x,p.y,RADIUS,ink,6)
	g.ring(p.x,p.y,RADIUS,Color(g.GREEN,.54),2)
	g.draw_arc(p,RADIUS,-PI*.5,-PI*.5+TAU*(1-age/LIFE),62,g.GREEN,4,true)
	g.draw_set_transform(p,clampf(velocity.x*.00075,-.31,.31))
	g.draw_line(Vector2(-31,4),Vector2(31,4),ink,19,true)
	g.draw_line(Vector2(-31,3),Vector2(31,3),metal,9,true)
	for wing in [-1,1]:
		var x = wing*29
		g.draw_line(Vector2(x,7),Vector2(x,31+sin(q*37)*3),g.AQUA,5,true)
		g.draw_line(Vector2(x,7),Vector2(x,24),light,2,true)
		g.poly([x-11,-14,x-3,-25,x+8,-16,x+9,8,x+4,19,x-7,17,x-10,6],ink)
		g.poly([x-8,-13,x-3,-22,x+5,-14,x+6,10,x+2,15,x-6,11],metal)
		g.poly([x-8,-13,x-3,-22,x-2,7,x-6,11],light)
		g.box(x-8,-9,14,6,g.ORANGE)
		g.box(x-8,2,14,4,g.STEEL)
	g.draw_circle(Vector2.ZERO,23,ink)
	g.ring(0,0,19,metal,4)
	for i in 4:
		g.draw_arc(Vector2.ZERO,19,i*PI*.5+q*3,i*PI*.5+.71+q*3,12,light,3,true)
	g.box(-4,-12,8,24,g.GREEN)
	g.box(-12,-4,24,8,g.GREEN)
	g.draw_set_transform(Vector2.ZERO)
	var key = "LT" if g.controls.pad else g.keys.name(5)
	var prompt = "DASH    ["+key+"]"
	var width = maxf(128,g.bold.get_string_size(prompt,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+24)
	g.frame(Rect2(p.x-width*.5,p.y-88,width,25),g.INK,g.GREEN)
	g.middle(p.x,p.y-69,prompt,16,g.GREEN,true)
