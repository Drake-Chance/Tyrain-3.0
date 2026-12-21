extends RefCounted

const Tide = preload("res://world/tide.gd")
const Ships = preload("res://world/convoy.gd")
const DECK = "res://assets/deck.png"
const POWER = "res://assets/powerplants.png"
const COPPER = Color("c07743")
const RUST = Color("754633")
const LIGHT = Color("ffe4a4")
const STEEL = Color("615858")
const INK = Color("101a23")
const SHADE = Color("061118bd")
const SIGHT = Rect2(-284,-220,2008,1400)
const FACILITY = Rect2(645,572,593,647)
const TURBINE = Rect2(639,16,599,548)

static func plaster(c,p,size,tint):
	var r = Rect2(p-size*.5,size)
	var atlas = c.Textures.fetch(DECK)
	var crop = Rect2(Vector2.ZERO,atlas.get_size())
	c.cut_panel(Rect2(r.position+Vector2(10,17),size),SHADE,11)
	c.cut_panel(r.grow(4),INK,11)
	c.cut_panel(r.grow(2),STEEL,11)
	c.draw_texture_rect_region(atlas,r,crop,tint)
	for side in [-1,1]:
		var axis = Vector2.UP*side
		var point = p+axis*(size.y*.5-3)
		for i in 3:
			var a = point+Vector2((i-1)*size.x*.17,0)
			c.draw_line(a-Vector2(9,0),a+Vector2(9,0),COPPER,2,true)

static func shed(c,p,width,angle=0,tint=Color("b2a387")):
	var size = Vector2(width,width*1.09)
	var dest = Rect2(-size*.5,size)
	var atlas = c.Textures.fetch(c.SCENERY)
	c.draw_set_transform(p+Vector2(11,16),angle)
	c.draw_texture_rect_region(atlas,dest,FACILITY,SHADE)
	c.draw_set_transform(p,angle)
	c.draw_texture_rect_region(atlas,dest,FACILITY,tint)
	c.draw_set_transform(Vector2.ZERO)

static func airport(c,d,t):
	var p = Tide.EXIT+d
	if not SIGHT.grow(140).has_point(p):
		return
	shed(c,p+Vector2(13,-66),443,0,Color("aebabc"))
	# Shelter doors and an empty loading apron beside two requisitioned
	# relief ships. A lane of gold landing lights guides the ascent.
	var apron = p+Vector2(-33,310)
	plaster(c,apron,Vector2(344,244),Color("aea393"))
	for i in 2:
		var q = apron+Vector2((i*2-1)*74,-10)
		c.draw_set_transform(q,PI*.5)
		c.View.sprite(c,1,Vector2(8,-4),151,SHADE)
		c.View.sprite(c,1,Vector2.ZERO,151,Color("d5d3cd"))
		c.draw_set_transform(Vector2.ZERO)
	for side in [-1,1]:
		var a = p+Vector2(103,side*47)
		var b = a+Vector2(139,0)
		c.draw_line(a,b,INK,8,true)
		for i in 5:
			var node = a.lerp(b,i*.23)
			var v = .61+.35*sin(3.3*t+i*.85)
			c.draw_rect(Rect2(node-Vector2(7,2),Vector2(14,4)),Color(LIGHT,v))
			c.halo(node,15,Color(LIGHT,v*.5))

static func gantry(c,d,t):
	# The main span passes over the drowned strait. The tower tops and
	# the triangular stays shift a little against their foundations.
	var center = Vector2(-2872,0)+d
	if not SIGHT.has_point(center):
		return
	var tackle = c.Textures.fetch(DECK)
	var housing = Rect2(56,5,134,243)
	var shift = Vector2(-18,-42)
	if not c.options.values.reduced_motion:
		shift += (center-c.CENTER)*.043
	for side in [-1,1]:
		var left = center+Vector2(-128,side*46)
		var right = center+Vector2(128,side*46)
		var stays = PackedVector2Array()
		var rope = PackedVector2Array()
		for i in 17:
			var k = i/16.0
			var foot = left.lerp(right,k)
			var height = 1.-sin(k*PI)*.82
			var top = foot+shift*height
			rope.append(top)
			if i%2:
				stays.append(top)
				stays.append(foot)
		c.draw_multiline(stays,Color("8e806f"),2.2,true)
		c.draw_polyline(rope,INK,5,true)
		c.draw_polyline(rope,Color("b49368"),2.3,true)
		for sign_x in [-1,1]:
			var base = left if sign_x<0 else right
			var point = base+shift
			var anchor = base+Vector2(sign_x*94,0)
			c.draw_circle(anchor+Vector2(3,5),10,SHADE)
			c.draw_circle(anchor,9,INK)
			c.draw_circle(anchor,6,STEEL)
			c.draw_line(point,anchor,INK,5,true)
			c.draw_line(point,anchor,Color("c2a179"),2,true)
			c.draw_circle(base+Vector2(12,19),23,SHADE,true,-1,true)
			c.draw_circle(base,22,INK,true,-1,true)
			c.draw_circle(base,18,STEEL,true,-1,true)
			c.draw_line(base,point,INK,23,true)
			c.draw_line(base,point,RUST,18,true)
			c.draw_line(base-Vector2(6,0),point-Vector2(6,0),COPPER,6,true)
			c.draw_set_transform(base,Vector2.UP.angle_to(shift))
			c.draw_texture_rect_region(tackle,Rect2(-10,-shift.length(),20,shift.length()),housing,Color("dba78cad"))
			c.draw_set_transform(Vector2.ZERO)
			for j in 3:
				var brace = base.lerp(point,.26+j*.27)
				c.draw_line(brace,brace+Vector2(0,2.4),Color("ba9b80"),18,true)
			c.draw_circle(point,12,INK,true,-1,true)
			c.draw_circle(point,8,STEEL,true,-1,true)
			c.draw_circle(point,4,LIGHT,true,-1,true)
			c.halo(point,29,Color(LIGHT,.56+.25*sin(2*t)))

static func depot(c,p,width,t):
	if not SIGHT.has_point(p):
		return
	var angle = PI*.5 if width>0 else 0.0
	width = absf(width)
	shed(c,p,width,angle)
	plaster(c,p,Vector2(.5,.48)*width,Color("8f9aaa"))
	c.draw_set_transform(p,.24*t)
	var dest = Rect2(-.22*width,-.2*width,width*.44,width*.4)
	c.draw_texture_rect_region(c.Textures.fetch(c.SCENERY),dest,TURBINE,Color("b1a994"))
	c.draw_set_transform(Vector2.ZERO)

static func tanks(c,p,count):
	if not SIGHT.has_point(p):
		return
	var atlas = c.Textures.fetch(POWER)
	var tank = Rect2(366,4,354,354)
	var span = Vector2(count*66,100)
	plaster(c,p,span,Color("b0aba7"))
	for i in count:
		var a = p+Vector2((i-(count-1)*.5)*64,0)
		var rect = Rect2(a-Vector2(31,31),Vector2(62,62))
		c.draw_texture_rect_region(atlas,rect,tank,Color("aa9784"))

static func distiller(c,p,t,pressure):
	if not SIGHT.has_point(p):
		return
	# Raised chimney stacks. Cracking a nearby pump shuts its stacks.
	var live = not c.run.record.taken.has(Tide.id(pressure))
	plaster(c,p,Vector2(146,105),Color("957e71"))
	for i in 3:
		var base = p+Vector2((i-1)*42,11*(i%2))
		var top = base-Vector2(18,39+sin(i*2.4)*10)
		c.draw_line(base,base+Vector2(26,54),SHADE,31,true)
		c.draw_line(base,top,INK,36,true)
		c.draw_line(base,top,RUST,29,true)
		c.draw_line(base-Vector2(9,0),top-Vector2(9,0),COPPER,8,true)
		c.draw_circle(top,17,INK,true,-1,true)
		c.draw_circle(top,14,STEEL,true,-1,true)
		c.draw_circle(top,11,INK,true,-1,true)
		if live:
			c.halo(top,26,Color(COPPER,.69))
			for j in 7:
				var k = fposmod(t*.23+i*.33+j/7.0,1.0)
				var smoke = top+Vector2(138*k*k+19*k*sin(i+j+k*3.8),-157*k)
				c.halo(smoke,22+62*k,Color("bbb6a7",.49*(1-k)))

static func paint(c,d,t):
	airport(c,d,t)
	depot(c,d+Vector2(-2632,-1222),256,t)
	tanks(c,d+Vector2(-2390,-1290),3)
	depot(c,d+Vector2(-2450,37),169,t)
	distiller(c,d+Vector2(-1550,-267),t,0)
	tanks(c,d+Vector2(-1720,82),2)
	depot(c,d+Vector2(-663,-334),-286,t)
	tanks(c,d+Vector2(-393,-247),4)
	shed_if_visible(c,d+Vector2(-467,71),178)
	shed_if_visible(c,d+Vector2(-102,12),111)
	depot(c,d+Vector2(214,-1327),-382,t)
	distiller(c,d+Vector2(466,-1289),t,1)
	tanks(c,d+Vector2(457,-1417),4)
	shed_if_visible(c,d+Vector2(1400,-1462),223)
	shed_if_visible(c,d+Vector2(97,1321),206)
	distiller(c,d+Vector2(386,1290),t,2)
	depot(c,d+Vector2(2015,1559),263,t)

static func shed_if_visible(c,p,size):
	if SIGHT.has_point(p):
		shed(c,p,size)
