extends RefCounted

# Longer detours above and below the bath. The northern coolers draw air
# down through rotating fans. The southern conveyor carries raw ore east.
const Steel = preload("res://ui/forge_steel.gd")
const Heat = Steel.Heat
const Ash = Steel.Ash
const ICE = Color("71c7e8")
const WHITE = Color("c0efff")
const ORE = Color("cf8e5b")
const SMOKE = Color("52626d")
const CAR_COUNT = 16
const CAR_PITCH = 148.0
const SPEED = 47.
const END = -1984.
const TILES = ["INTAKE","COOLING","PUMPS","SORTING","ORE LINE","TRANSFER"]

static func cart_x(i,t):
	return END+fposmod(i*CAR_PITCH+t*SPEED,CAR_COUNT*CAR_PITCH)

static func cart(c,p,i):
	var atlas = c.Textures.fetch(c.SCENERY)
	var lava = i%5==2
	var src = Rect2(19,619,577,572) if lava else Steel.ORE
	var grade = Color("b96842") if lava else Color("6f6970")
	c.draw_set_transform(p)
	c.box(-76,-13,145,26,Color("504039"))
	c.box(-59,-35,119,70,Steel.INK)
	c.box(-56,-31,113,62,Color("685347"))
	c.box(-53,-27,107,54,Color("150f13"))
	for j in 4:
		var r = 14+9*sin(i*1.4+j)+7
		var pos = Vector2(-34+j*24,10*sin(i+j*8.6))
		c.draw_texture_rect_region(atlas,Rect2(pos-Vector2.ONE*r,Vector2.ONE*r*2),src,grade)
	for side in [-1,1]:
		c.box(-54,side*27-2,109,4,Color("343032"))
		for x in [-43,29]:
			c.box(x,side*31-3,14,6,Color("85786d"))
	if lava:
		c.halo(Vector2.ZERO,72,Color(ORE,.28))
	c.draw_set_transform(Vector2.ZERO)

static func belt(c,d,t):
	var y = 850+d.y
	if y<18 or y>904:
		return
	var x = END+d.x
	var length = CAR_COUNT*CAR_PITCH
	c.box(x,y-64,length,134,Color("030710b0"))
	c.box(x,y-50,length,100,Steel.INK)
	for j in CAR_COUNT:
		var p = d+Vector2(cart_x(j,t),850)
		if Steel.SCREEN.has_point(p):
			cart(c,p,j)
	for i in CAR_COUNT:
		var start = x+i*CAR_PITCH
		if start< -CAR_PITCH or start>1440:
			continue
		for side in [-1,1]:
			var top = y+side*54-13
			Steel.tile(c,Steel.BRACE,Rect2(start,top,CAR_PITCH,27),Color("8d7864"),Heat.ROCK)
	# The ends of the chain disappear beneath covered hoppers.
	for at in [END+35,END+length-35]:
		var p = d+Vector2(at,850)
		if not Steel.SCREEN.has_point(p):
			continue
		c.draw_set_transform(p)
		Steel.tile(c,Steel.SILL,Rect2(-85,-79,172,158),Color("8b7867"))
		Steel.warning(c,Vector2(-64,57),Vector2.RIGHT,8,Steel.BRASS)
		c.draw_set_transform(Vector2.ZERO)

static func mist(c,p,t):
	for i in 6:
		var k = fposmod(i*.167+t*.27,1.)
		var q = p+Vector2(15*sin(i*1.63+t*.59)+k*52,106*k)
		c.halo(q,52+101*k,Color(ICE,.18*(1-k)))

static func condensers(c,d,t):
	if d.y<685 or d.y>1760:
		return
	for i in 6:
		var p = d+Vector2([-1810,-1490,-1010,-640,-220,176][i],-831)
		if not Steel.SCREEN.grow(154).has_point(p):
			continue
		var side = 1 if i%2 else -1
		c.draw_set_transform(p,PI*.5)
		c.box(-52,-215,104,440,Color("03081495"))
		Steel.tile(c,Steel.DUCT,Rect2(-41,-206,82,430),Color("476c88"),Heat.PLANT)
		for j in [-1,1]:
			var y = j*129
			c.box(-49,y-7,98,20,Steel.INK)
			c.box(-48,y-4,96,12,Steel.STEEL)
			c.box(-32,y-1,64,5,Color("7cb3ba"))
		c.draw_set_transform(Vector2.ZERO)
		c.halo(p,113,Color(ICE,.27))
		Steel.cooler(c,p,84,side*t*(.56+i*.019),ICE,Color("7895b3"))
		if i%2:
			mist(c,p+Vector2(36,33),t+i*.37)

static func supply(c,p,cold,t):
	c.draw_set_transform(p,PI*.5)
	Steel.tile(c,Steel.DUCT,Rect2(-37,-120,74,240),Color("546982") if cold else Color("74615b"),Heat.PLANT)
	c.box(-39,66,78,26,Steel.INK)
	c.box(-37,70,74,13,Steel.STEEL)
	c.box(-26,74,52,5,ICE if cold else Steel.BRASS)
	c.draw_set_transform(Vector2.ZERO)
	var source = p-Vector2(78,0)
	c.halo(source,79,Color(ICE if cold else ORE,.22+.07*cos(t*1.51)))

static func gantry(c,d,t,side):
	var cold = side<0
	var chamber = side*640
	var color = ICE if cold else WHITE
	var tint = Color("738da0") if cold else Color("81726a")
	var reverse = Ash.won(c.run.record)
	for i in 10:
		var center = d+Vector2(-1880+i*240,chamber)
		if not Steel.SCREEN.grow(225).has_point(center):
			continue
		var pipe = center-Vector2(0,side*219)
		if pipe.y>19 and pipe.y<878 and Steel.SCREEN.has_point(pipe):
			supply(c,pipe,cold,t+i*.48)
		if i<2 or center.y< -84 or center.y>984:
			continue
		var shift = center+Vector2(-120,0)
		Steel.tile(c,Steel.TREAD,Rect2(shift-Vector2(0,115),Vector2(240,230)),
			Color("64829774") if cold else Color("a890795f"))
		for sign_y in [-1,1]:
			var a = shift+Vector2(0,sign_y*124)
			for j in 5:
				var x = a.x+j*48
				c.box(x,a.y-2,35,4,Color(tint,.5))
			c.box(a.x,a.y+sign_y*6,239,2,Color(Steel.INK,.47))
			if i%2:
				Steel.light_strip(c,a+Vector2(85,sign_y*8),Vector2.RIGHT,31,color)
	for j in 3:
		var p = d+Vector2(-1600+800*j,chamber)
		if not Steel.SCREEN.grow(239).has_point(p):
			continue
		if not j:
			c.draw_set_transform(p)
			c.cut_panel(Rect2(-150,-143,298,286),Color("02071276"),35)
			Steel.tile(c,Steel.TREAD,Rect2(-124,-119,256,238),tint)
			for x in [-1,1]:
				Steel.warning(c,Vector2(107*x,-64),Vector2.DOWN,8,Color(ICE,.54))
			c.draw_set_transform(Vector2.ZERO)
		Steel.stencil(c,p-Vector2(0,64*side),TILES[j+(0 if cold else 3)],color)
		Steel.chevrons(c,p+Vector2(180,0),Vector2.LEFT if reverse else Vector2.RIGHT,color,t)

static func paint(c,d,t):
	if d.x< -512:
		return
	condensers(c,d,t)
	belt(c,d,t)
	for side in [-1,1]:
		var y = d.y+side*640.
		if y> -171 and y<1047:
			gantry(c,d,t,side)
