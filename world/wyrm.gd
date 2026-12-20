extends RefCounted

# One continuous course carries the head and three hearts. Every body joint
# samples an earlier point by distance so the same curve drives art and hits.
const Rig = preload("res://world/wyrm_rig.gd")
const NODES = [0,4,8,12]
const LENGTH = 16
const GAP = 46.0
const TIME = 25.0
const TELL = 1.15
const EYE = Color("a1ff87")
const HEAD = Color("ffbd64")
const LOCK = Color("ff695e")
var path = Curve2D.new()
var skeleton = []
var organs = []
var rig
var active = false
var seen = false
var broken = 0
var timer = 0.0
var next = 0.0
var attacks = 0
var prize = null
var defeated = false
var ray_end = null
var breath = 0.0
var blast = 0.0
const DELAY = 1.32
const RADIUS = 94.0
var burned = false

func _init():
	path.bake_interval = 4.0
	for point in [
		[-880,190,310,0],[140,190,240,0],[707,420,177,0],[1161,172,208,0],
		[1260,467,-125,106],[680,338,-183,-101],[247,169,-106,24],[181,487,124,85],
		[720,261,215,0],[1122,465,140,13],[1310,282,0,-120],[970,180,-160,23],
		[415,514,-216,0],[136,295,0,-115],[502,190,181,35],[1110,455,217,0],[1630,201,230,0]]:
		var tangent = Vector2(point[2],point[3])
		path.add_point(Vector2(point[0],point[1]),-tangent,tangent)

func reset():
	active = false
	seen = false
	broken = 0
	timer = 0
	attacks = 0
	defeated = false
	ray_end = null
	breath = 0.0
	blast = 0.0
	prize = null
	skeleton.clear()
	organs.clear()

func eligible(g):
	return not seen and g.wave==5 and g.standard_sector() and g.frontier.active<0 and (g.difficulty>=2 or g.command.rank>0)

func start(g):
	seen = true
	active = true
	next = 2.65
	if not rig and DisplayServer.get_name()!="headless":
		rig = Rig.new()
		g.add_child(rig)
	skeleton.resize(LENGTH)
	for i in 4:
		var part = g.spawn_enemy("heavy")
		part.kind = "wyrm"
		part.node = i
		part.aim = null
		part.radius = 48 if i==0 else 34
		part.max = roundi((5430 if i==0 else 1580)*(1.0+.16*g.sector+.21*g.command.rank)*[.75,.9,1.0,1.33][g.difficulty])
		part.hp = part.max
		organs.append(part)
	g.field.radio("Glasswyrm    /    Break three green hearts before the head for a living relic")
	g.sfx("arrival")
	pose(g,0)

func pose(g,dt):
	var distance = lerpf(739,path.get_baked_length(),timer/TIME)
	for i in LENGTH:
		var p = path.sample_baked(maxf(0,distance-i*GAP),true)
		if g.sector==1:
			p.x = 1440-p.x
		if g.sector==2:
			p.y = 710-p.y
		skeleton[i] = p
	for i in 4:
		var part = organs[i]
		part.pos = skeleton[NODES[i]]
		part.age = timer
		part.flash -= dt
	if rig:
		rig.place(self,g.options.values.reduced_motion,g.options.values.low_flash)

func armor():
	return (3-broken)*21

func retire(g):
	for e in organs:
		g.enemies.erase(e)
		e.hp = 0
	active = false

func down(g,e):
	if e.node:
		broken += 1
		g.score += 900
		g.sfx("fracture",e.pos.x)
		g.popup(e.pos,"HEART   %d / 3"%broken,EYE)
		return
	defeated = true
	retire(g)
	g.recover_spores(1)
	g.score += 4200
	g.sfx("rupture",e.pos.x,.81)
	for i in range(1,LENGTH,2):
		g.explode(skeleton[i],77)
	if broken==3:
		prize = g.gear.hybrid(g.sector)
		prize.level = mini(10,7+int(g.difficulty==3)+g.command.rank/2)
		prize.xp = 0
		prize.strain = 1 if g.sector==1 else 2
		g.loot_count += 1
		g.store_drop(prize)
		g.field.radio("Glasswyrm    /    "+g.gear.title(prize)+"   +1 spore")
	else:
		g.field.radio("Glasswyrm    /    +1 spore   •   Break all three hearts first for a relic")
	g.queue_rewards()

func interrupt():
	if organs[0].aim:
		next = timer+2.1
		for e in organs:
			e.aim = null
	breath = 0
	blast = 0
	ray_end = null

func ray(g):
	var start = organs[0].pos
	var hit = Geometry2D.get_closest_point_to_segment(g.pilot,start,ray_end)
	if not burned and g.pilot.distance_squared_to(hit)<42*42 and g.immune<=0:
		g.damage(51,start-g.pilot)
		burned = true

func tick(g,dt):
	timer += dt
	if timer>=TIME:
		retire(g)
		g.field.radio("Glasswyrm escaped")
		return
	pose(g,dt)
	if breath>0:
		breath -= dt
		ray(g)
	if blast>0:
		blast -= dt
		if blast<=0:
			if ray_end.distance_squared_to(g.pilot)<RADIUS*RADIUS:
				g.damage(76,ray_end-g.pilot)
			g.impacts.detonate(ray_end,RADIUS)
			g.sfx("detonate",ray_end.x,.73)
	for e in organs:
		if e.hp<=0:
			continue
		if e.pos.distance_squared_to(g.pilot)<pow(e.radius+11,2):
			g.damage(25,e.pos-g.pilot)
		if next-timer<=TELL and not e.aim and e.pos.x>0 and e.pos.x<1440:
			e.aim = g.pilot
			if e.node==0:
				g.sfx("lock",e.pos.x,.76)
	if timer<next:
		return
	attacks += 1
	for e in organs:
		if not e.aim or e.hp<=0:
			continue
		var ray = e.pos.direction_to(e.aim)
		if ray==Vector2.ZERO:
			ray = Vector2.DOWN
		if e.node==0:
			ray_end = e.aim
			burned = false
			breath = .48
			blast = DELAY
			ray(g)
			g.sfx("laser",e.pos.x,.67)
			for j in range(-2,3):
				g.shoot(e.pos,ray.rotated(.26*j)*279,16,true,false,"shard")
		else:
			g.shoot(e.pos,ray*326,21,true,false,"torpedo")
		e.aim = null
	g.sfx("swarm",organs[0].pos.x,.82)
	next += maxf(2.16,3.21-.14*g.difficulty-.091*g.command.rank)

func draw(g):
	if not active:
		return
	if rig:
		var texture = rig.get_texture()
		g.draw_texture_rect(texture,Rect2(17,28,1440,900),false,Color("020611bb"))
		g.draw_texture_rect(texture,Rect2(0,0,1440,900),false)
	if blast>0:
		g.draw_circle(ray_end,RADIUS,Color(LOCK,.14))
		g.ring(ray_end.x,ray_end.y,RADIUS,g.INK,5)
		g.ring(ray_end.x,ray_end.y,RADIUS,LOCK,2)
		g.draw_arc(ray_end,RADIUS,-PI*.5,-PI*.5+TAU*(1-blast/DELAY),64,HEAD,5,true)
		g.box(ray_end.x-42,ray_end.y-14,84,29,g.INK)
		g.middle(ray_end.x,ray_end.y+6,"BLAST",16,HEAD,true)
	if breath>0:
		var p = organs[0].pos
		g.draw_line(p,ray_end,Color("ff1e5146"),85,true)
		g.draw_line(p,ray_end,Color("fa365bba"),36,true)
		g.draw_line(p,ray_end,Color("ffac60"),22,true)
		g.draw_line(p,ray_end,Color("fff8d8"),10,true)
		g.halo(ray_end,80,Color("ff574580"))
		g.ring(ray_end.x,ray_end.y,41,HEAD,4)
	for e in organs:
		if e.hp<=0:
			continue
		var p = e.pos
		var tone = HEAD if not e.node else EYE
		if e.aim:
			g.draw_dashed_line(p,e.aim,g.INK,5,14)
			g.draw_dashed_line(p,e.aim,LOCK,2,14)
			if e.node==0:
				g.draw_line(p,e.aim,Color("ff77432c"),72,true)
				g.ring(e.aim.x,e.aim.y,42,g.INK,6)
				g.ring(e.aim.x,e.aim.y,42,LOCK,2)
				g.draw_arc(e.aim,42,-PI*.5,-PI*.5+TAU*(1-(next-timer)/TELL),62,HEAD,5,true)
		var w = 72 if e.node else 101
		g.meter(p.x-w*.5,p.y-e.radius-15,w,float(e.hp)/e.max,tone,5)
		if not e.node and broken<3:
			g.middle(p.x,p.y-71,"%d%% armor"%armor(),15,HEAD,true)
		if e.flash>0 and not g.options.values.low_flash:
			g.halo(p,71,Color(tone,.85))

func hud(g):
	var text = "GLASSWYRM     /     %d of 3 hearts     /     %ds"%[broken,ceili(TIME-timer)]
	g.middle(684,31,text,18,HEAD,true)
	g.meter(459,41,450,float(organs[0].hp)/organs[0].max,HEAD,6)
	g.middle(684,68,"Head exposed    /    Finish for "+g.Gear.Bio.HYBRIDS[g.sector] if broken==3 else "Break the green hearts before the head",16,EYE,true)
