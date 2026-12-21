extends RefCounted

const Sector = preload("res://world/rogue_map.gd")
const DECK = "res://assets/deck.png"
const LIVES = "res://assets/convoy.png"
const POD = Rect2(782,130,317,349)
const SCREEN = Rect2(-130,-130,1700,1160)
const ZONES = {
	Sector.CINDER:["AFT","HOLD","MILL","CORE","BRIDGE"],
	Sector.MERCY:["AFT","WARD","LAB","ICU","BRIDGE"],
	Sector.COURT:["DOCK","VAULT","HALL","RELAY","BRIDGE"]
}

static func divider(c,rect,color,locked):
	c.draw_rect(Rect2(rect.position+Vector2(7,10),rect.size),Color("05101db3"))
	c.frame(rect,c.INK,Color("556979"))
	var horizontal = rect.size.x>rect.size.y
	var w = minf(rect.size.x,rect.size.y)
	var h = maxf(rect.size.x,rect.size.y)
	var deck_art = c.Textures.fetch(DECK)
	var k = deck_art.get_width()/1402.0
	var crop = Rect2(Vector2(60,6)*k,Vector2(133,246)*k)
	var n = maxi(1,roundi(h/79))
	var length = h/n
	c.draw_set_transform(rect.position+Vector2(0,w) if horizontal else rect.position,-PI/2 if horizontal else 0.0)
	for i in n:
		var y = i*length
		c.draw_texture_rect_region(deck_art,Rect2(2,y,w-4,length),crop,Color("ff716c") if locked else Color("c4d3ed"))
		c.box(0,y,w,5,c.STEEL)
		c.box(2,y+1,w-4,1,c.SILVER)
		for x in [2,w-5]:
			c.box(x,y+length*.22,3,length*.56,color)
			c.halo(Vector2(x,y+length*.5),33,Color(color,.47))
	c.draw_set_transform(Vector2.ZERO)

static func pod(c,p,w,tint):
	var size = Vector2(w,w*1.1)
	var ratio = c.Textures.fetch(LIVES).get_width()/1254.0
	var crop = Rect2(POD.position*ratio,POD.size*ratio)
	c.draw_texture_rect_region(c.Textures.fetch(LIVES),Rect2(p-size*.5,size),crop,tint)

static func medallion(c,p,tint):
	c.draw_rect(Rect2(p-Vector2(35,14),Vector2(70,28)),Color("11536293"))
	for side in [-1,1]:
		var x = p.x+side*31
		c.line(x,p.y-13,x,p.y+12,Color(tint,.55),2)
		c.line(x-side*4,p.y-13,x-side*4,p.y+12,Color(tint,.36),1)
	for i in 3:
		var axis = Vector2.from_angle(i*PI/3+PI*.5)*10
		c.draw_line(p-axis,p+axis,Color(tint,.73),4,true)
	c.halo(p,26,Color(tint,.23))

static func cargo(c,p,w,tint):
	var atlas = c.Textures.fetch(c.View.ATLAS)
	var k = atlas.get_width()/1254.0
	var crop = Rect2(Vector2(797,202)*k,Vector2(112,45)*k)
	var size = Vector2(w,w*.41)
	c.draw_rect(Rect2(p-size*.5+Vector2(5,7),size),Color("040812ac"))
	c.draw_texture_rect_region(atlas,Rect2(p-size*.5,size),crop,tint)

static func equipment(c,p,area,i,t):
	if area==Sector.CINDER:
		var ore = Color("e4c6a7") if i%3 else Color("aaa5b2")
		for n in 3 if i%2 else 2:
			cargo(c,p+Vector2(0,n*31-28),87,ore)
		if i%3:
			cargo(c,p+Vector2(58,4),55,Color("baa298"))
		# Drifting embers stay close to hot machinery, clear of the lanes.
		for n in 6:
			var k = fposmod(t*.34+i*.28+n*.18,1.0)
			var point = p+Vector2(cos(i+n*2.1+k)*47,19-k*81)
			c.draw_circle(point,1.4,Color(c.ORANGE,.62*(1-k)))
			c.halo(point,8,Color(c.ORANGE,.57*(1-k)))
	elif area==Sector.MERCY:
		var atlas = c.Textures.fetch(DECK)
		var k = atlas.get_width()/1402.0
		var grille = Rect2(Vector2(146,42)*k,Vector2(124,152)*k)
		for n in 3:
			var point = p+Vector2(n*43-43,0)
			var rack = Rect2(point-Vector2(22,31),Vector2(44,62))
			c.draw_rect(Rect2(rack.position+Vector2(5,6),rack.size),Color("0005109e"))
			c.draw_texture_rect_region(atlas,rack,grille,Color("99b8c2"))
			if n!=i%5:
				pod(c,point,41,Color("819ebd"))
				c.halo(point,28,Color(c.AQUA,.25))
			c.draw_circle(point+Vector2.DOWN*25,1.6,Color(c.AQUA,.56))
	else:
		var size = Vector2.ONE*91
		var crop = c.PADS[3][0]
		c.draw_texture_rect_region(c.Textures.fetch(c.STRUCTURES),Rect2(p-size*.5,size),crop,Color("ac8079"))
		c.halo(p,61,Color(c.RED,.3+.13*sin(t*2.5+i)))

static func stencil(c,p,id,area,tint):
	var color = Color(tint,.18)
	var nameplate = ZONES[area][id%5]+"   /   %02d"%(id+1)
	c.middle(p.x,p.y+77,nameplate,27,color,true)
	for sign_x in [-1,1]:
		var origin = p+Vector2(122*sign_x,66)
		c.draw_line(origin,origin+Vector2(38*sign_x,0),Color(tint,.16),3,true)
		for i in 3:
			var v = origin-Vector2(8*sign_x,0)*i
			c.draw_line(v,v-Vector2(6*sign_x,-7),Color(tint,.19),3,true)
	if area==Sector.CINDER:
		c.draw_set_transform(p-Vector2(0,54))
		c.poly([-42,-32,0,-12,42,-32,0,-44],color)
		for side in [-1,1]:
			c.poly([side*4,-5,side*42,-24,side*42,17,side*4,36],color)
		c.draw_set_transform(Vector2.ZERO)
	elif area==Sector.MERCY:
		for i in 3:
			var axis = Vector2.from_angle(i*PI/3+PI*.5)*39
			c.draw_line(p-Vector2(0,46)-axis,p-Vector2(0,46)+axis,Color(tint,.12),12,true)
	else:
		# Worn wing insignia of the Ministry, painted into the deck.
		c.draw_set_transform(p-Vector2(0,58))
		c.poly([-15,-18,0,-25,16,-18,9,4,0,31,-10,4],color)
		for side in [-1,1]:
			for n in 3:
				var y = n*13-16
				var span = side*(95-18*n)
				var inner = side*(20-2*n)
				c.poly([inner,y,span,y-21,span-11*side,y-8,inner,y+9],color)
		c.draw_set_transform(Vector2.ZERO)

static func room(c,center,i,area,color,tint,t):
	var r = Rect2(center-Sector.ROOM*.5,Sector.ROOM)
	var bridge = i==9
	var grade = .92 if bridge else .85+.035*(i%3)
	c.draw_texture_rect(c.Textures.fetch(DECK),r,false,tint.darkened(1-grade))
	stencil(c,center,i,area,tint)
	c.halo(center+Vector2(0,-180),307,Color(color,.09))
	for side in [-1,1]:
		var n = i+int(side>0)
		var p = center+Vector2(289*side,205*(1 if n%2 else -1))
		if SCREEN.has_point(p):
			equipment(c,p,area,n,t)
		var light = center+Vector2(-280*side,p.y-center.y)
		if SCREEN.has_point(light):
			var point = light+Vector2(0,15*signf(light.y-center.y))
			c.halo(point,127,Color(color,.42+.06*sin(n+t*2)))
			c.draw_line(point-Vector2(27,0),point+Vector2(27,0),Color(color,.7),3,true)
			c.draw_line(point-Vector2(24,0),point+Vector2(24,0),Color(c.ICE,.62),1,true)
	if bridge:
		for i_arc in 12:
			var a = i_arc*TAU/12.0
			c.draw_arc(center,217,a+.04,a+.46,22,Color(color,.29),3,true)
			c.halo(center+Vector2.from_angle(a)*217,50,Color(color,.29))

static func thresholds(c,d,color):
	# Use the navigation graph so alternate layouts and the unlocked bridge
	# always show lit tracks exactly where the hull is able to cross.
	var paths = c.run.map.paths
	for i in paths.get_point_ids():
		var p = paths.get_point_position(i)+d
		for j in paths.get_point_connections(i):
			if j<=i:
				continue
			var q = paths.get_point_position(j)+d
			var midpoint = (p+q)*.5
			if not SCREEN.has_point(midpoint):
				continue
			c.draw_set_transform(midpoint,(q-p).angle())
			for side in [-1,1]:
				var y = side*119
				c.line(-93,y,93,y,Color(color,.27),2)
				for n in 7:
					var x = n*24-72
					c.line(x-7,y,x+7,y,Color(color,.63),3)
					c.halo(Vector2(x,y),16,Color(color,.39))
				c.line(-99,y,-99,y-19*side,Color(color,.43),2)
				c.line(99,y,99,y-19*side,Color(color,.43),2)
			c.draw_set_transform(Vector2.ZERO)

static func paint(c,area,d):
	var index = [Sector.CINDER,Sector.MERCY,Sector.COURT].find(area)
	var color = [c.ORANGE,c.AQUA,c.RED][index]
	var tint = [Color("ffcead"),Color("b0ecff"),Color("ecbbdb")][index]
	var map = c.run.map
	var t = 0.0 if c.options.values.reduced_motion else c.clock
	for i in map.paths.get_point_ids():
		var center = map.paths.get_point_position(i)+d
		if SCREEN.grow(400).has_point(center):
			room(c,center,i,area,color,tint,t)
	thresholds(c,d,color)
	for wall in map.walls:
		var r = Rect2(wall.position+d,wall.size)
		if SCREEN.intersects(r):
			divider(c,r,c.RED if wall==Sector.DOOR else color,wall==Sector.DOOR)
	if map.seal:
		var p = Sector.DOOR.get_center()+d
		if SCREEN.has_point(p):
			c.frame(Rect2(p-Vector2(93,17),Vector2(186,34)),c.INK,c.RED)
			c.middle(p.x,p.y+6,"Bridge key required",16,c.RED,true)
