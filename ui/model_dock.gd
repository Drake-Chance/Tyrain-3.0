extends RefCounted

# The sidekicks have their own bays, at their actual formation offsets.
# All light from the deck stops at the edges of the inspection glass.
const DECK = "res://assets/deck.png"
const GLASS = Rect2(23,160,497,365)
const CENTER = Vector2(271,342)
const DEEP = Color("060e19")
const GOLD = Color("ffc178")
const RIM = Color("344860")
const METAL = Color("16273a")
const WARM = Color("fc9448")

static func light(h,p,radius,color):
	var rect = Rect2(p-radius,radius*2)
	var clip = rect.intersection(GLASS)
	if clip.has_area():
		var ratio = h.glow.get_size()/rect.size
		h.draw_texture_rect_region(h.glow,clip,Rect2((clip.position-rect.position)*ratio,clip.size*ratio),color)

static func rim(h,side):
	# Recessed work lights illuminate the two service arms.
	var x = CENTER.x+side*244
	var parent = Transform2D(0,Vector2(x,GLASS.position.y)).scaled_local(Vector2(-side,1))
	h.draw_set_transform_matrix(parent)
	for top in [true,false]:
		var y = 2 if top else 363
		var s = 1 if top else -1
		h.poly([-3,y,87,y,78,y+9*s,31,y+9*s,10,y+29*s,10,y+72*s,-3,y+86*s],DEEP)
		h.poly([-3,y,68,y,62,y+5*s,27,y+5*s,4,y+27*s,4,y+63*s,-3,y+70*s],METAL)
		h.draw_line(Vector2(8,y+s*23),Vector2(25,y+s*6),GOLD,2.4,true)
	for y in [106,167,228]:
		h.cut_panel(Rect2(-3,y-25,13,51),DEEP,4)
		h.box(-2,y-21,8,42,RIM)
		h.box(-2,y-19,6,38,METAL)
		h.box(0,y-15,2,30,GOLD)
	h.draw_set_transform(Vector2.ZERO)
	light(h,Vector2(x,332),Vector2(88,148),Color(WARM,.19))
	light(h,Vector2(x-side*16,177),Vector2(79,54),Color(WARM,.22))

static func ring(h):
	# Markings on the floor under the hull. Leave space at the sides of
	# the ring for the electrical umbilicals to the two escort bays.
	var tint = Color("68859e88")
	for i in 8:
		var a = TAU*i/8.
		h.draw_arc(CENTER,170,a+.035,a+.75,23,Color("0c1927"),7,true)
		h.draw_arc(CENTER,170,a+.035,a+.75,23,tint,1.7,true)
		h.draw_arc(CENTER,158,a+.073,a+.71,21,Color("60748e6e"),1.6,true)
		var radial = Vector2.from_angle(a)
		var normal = radial.orthogonal()
		var p = CENTER+radial*169
		h.draw_line(p-radial*7,p+radial*7,Color("a2b4c397"),2,true)
		for sign_x in [-1,1]:
			var q = p+sign_x*normal*9
			h.draw_line(q-radial*5,q+radial*5,Color("667c9398"),1.5,true)
	for side in [-1,1]:
		var axis = Vector2(side,0)
		for i in 3:
			var p = CENTER+axis*(182+13*i)
			h.draw_line(p-axis*3+Vector2.UP*6,p+axis*3+Vector2.DOWN*6,Color("b1a07188"),4,true)

static func rail(h,p,side,t):
	var d = Vector2(side,0)
	var a = p-d*66+Vector2.UP*26
	var b = p-d*40
	var path = PackedVector2Array([a,b,p])
	h.draw_polyline(path,DEEP,14,true)
	h.draw_polyline(path,RIM,9,true)
	h.draw_polyline(path,Color("0a1827"),5,true)
	h.draw_polyline(path,Color("4f9eb8"),1.25,true)
	h.draw_circle(p,35,DEEP,true,-1,true)
	h.draw_circle(p,33,METAL,true,-1,true)
	for sign_y in [-1,1]:
		var angle = sign_y*PI*.5
		h.draw_arc(p,33,angle-.65,angle+.65,11,RIM,2.5,true)
		h.draw_arc(p,32,angle-.23,angle+.23,7,Color(h.AQUA,.45+.11*cos(2.2*t)),2,true)
	light(h,p,Vector2.ONE*51,Color(h.AQUA,.19))

static func paint(h,t,projected=false):
	h.draw_rect(GLASS,DEEP)
	h.draw_texture_rect(h.Textures.fetch(DECK),GLASS,false,Color("617697"))
	h.draw_rect(GLASS,Color("06152569"))
	light(h,CENTER,Vector2(262,210),Color("346daf76"))
	light(h,CENTER-Vector2(80,78),Vector2(176,169),Color(WARM,.18))
	ring(h)
	for side in [-1,1]:
		rim(h,side)
		if not projected:
			rail(h,CENTER+Vector2(204*side,99),side,t)
	h.box(23,160,497,1,RIM)
	h.box(23,524,497,1,RIM)
