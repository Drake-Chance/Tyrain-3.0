extends RefCounted

const Sector = preload("res://world/rogue_map.gd")
const DECK = "res://assets/deck.png"
const LIVES = "res://assets/convoy.png"
const POD = Rect2(782,130,317,349)
const SCREEN = Rect2(-130,-130,1700,1160)
const Rooms = preload("res://ui/explore_fx_rooms.gd")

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
	# Finish each material in one pass. Rebinding the glow map for every
	# lamp costs more draw calls than all of the room machinery combined.
	for i in n:
		c.draw_texture_rect_region(deck_art,Rect2(2,i*length,w-4,length),crop,Color("ff716c") if locked else Color("c4d3ed"))
	for i in n:
		var y = i*length
		c.box(0,y,w,5,c.STEEL)
		c.box(2,y+1,w-4,1,c.SILVER)
		c.box(2,y+length*.22,3,length*.56,color)
		c.box(w-5,y+length*.22,3,length*.56,color)
	for i in n:
		c.draw_texture_rect(c.glow,Rect2(-21,i*length,w+42,length),false,Color(color,.41))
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

static func stencil(c,p,id,area,tint):
	var color = Color(tint,.21)
	var nameplate = Rooms.ROOMS[area][id][0]+"   /   %02d"%(id+1)
	var size = 24 if nameplate.length()>14 else 26
	c.middle(p.x,p.y+77,nameplate,size,color,true)
	for side in [-1,1]:
		var x = p.x+123*side
		c.box(x-14,p.y+66,28,3,color)
		c.box(x+20*side,p.y+66,6,3,color)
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
		Rooms.insignia(c,color)
		c.draw_set_transform(Vector2.ZERO)

static func light_shaft(c,p,direction,light,t):
	# Dust drifts through a work light. Fade both the edges and far end.
	var end = p+direction*368
	var rail = direction.orthogonal()*27
	var power = .155+.018*sin(t*1.43)
	var clear = Color(light,0)
	var colors = PackedColorArray([Color(light,power),clear,clear,clear])
	for side in [-1,1]:
		c.draw_polygon(PackedVector2Array([p,p+rail*side,end+rail*side*3.7,end]),colors)
	for n in 7:
		var age = fposmod(t*.24+n*.17,1.0)
		var pos = p.lerp(end,age)+rail*sin(n*3.08+age*3.9)*1.34
		c.box(pos.x,pos.y,1.6,1.6,Color(light,.58*(1-age)))

static func room(c,center,i,area,color,tint,t):
	var r = Rect2(center-Sector.ROOM*.5,Sector.ROOM)
	if not Rooms.VISIBLE.intersects(r):
		return
	var bridge = i==9
	var grade = .94 if bridge else .79+.047*(i%3)
	var deck = c.Textures.fetch(DECK)
	var surface = tint.darkened(1-grade)
	c.draw_texture_rect(deck,r,false,surface)
	Rooms.furnish(c,center,i,area,t)
	if SCREEN.grow(40).has_point(center):
		stencil(c,center,i,area,tint)
	# The same seams and weathering continue across the inlaid machinery
	# and the floor markings. Silhouettes above the deck stay much brighter.
	c.draw_texture_rect(deck,r,false,Color(surface,.31))
	var light = Rooms.BRASS if area==Sector.COURT else color
	if bridge and c.run.record.taken.has(c.run.map.boss()):
		light = c.GREEN
	for side in [-1,1]:
		var p = center+Vector2(side*297,207*(1 if i%2 else -1)*side)
		if SCREEN.has_point(p):
			c.halo(p,151,Color(light,.34+.065*sin(i+side+t*2)))
			c.box(p.x-27,p.y-2,54,4,Color(light,.67))
			c.box(p.x-24,p.y-1,48,2,Color(c.ICE,.54))
		if side==1:
			light_shaft(c,p,p.direction_to(center),light,t+i)
	if bridge:
		for n in 12:
			var a = n*TAU/12.0
			c.draw_arc(center,174,a+.04,a+.46,14,Color(light,.31),3)
		for n in 6:
			var point = center+Vector2.from_angle(n*TAU/6+.27)*174
			c.halo(point,77,Color(light,.41+.18*sin(n+t*2.1)))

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
			var bridge = midpoint.is_equal_approx(Sector.DOOR.get_center()+d)
			var ink = c.GREEN if bridge else color
			c.draw_set_transform(midpoint,(q-p).angle())
			for side in [-1,1]:
				var y = side*119
				c.box(-93,y-1,186,2,Color(ink,.29))
				c.box(-98,mini(y,y-19*side),2,19,Color(ink,.48))
				c.box(96,mini(y,y-19*side),2,19,Color(ink,.48))
				for n in 7:
					c.box(n*24-79,y-1.5,14,3,Color(ink,.71))
				if bridge and not c.run.record.taken.has(c.run.map.boss()):
					for n in 3:
						c.chevron(Vector2(n*18-27,y*.77),Color(ink,.75),.81)
			for y in [-119,119]:
				c.draw_texture_rect(c.glow,Rect2(-126,y-27,252,54),false,Color(ink,.33))
			c.draw_set_transform(Vector2.ZERO)

static func paint(c,area,d):
	var index = [Sector.CINDER,Sector.MERCY,Sector.COURT].find(area)
	var color = [c.ORANGE,c.AQUA,c.RED][index]
	var tint = [Color("ffcead"),Color("b0ecff"),Color("ecbbdb")][index]
	var map = c.run.map
	var t = 0.0 if c.options.values.reduced_motion else c.clock
	for i in map.paths.get_point_ids():
		var center = map.paths.get_point_position(i)+d
		room(c,center,i,area,color,tint,t)
	thresholds(c,d,color)
	for wall in map.walls:
		var r = Rect2(wall.position+d,wall.size)
		if Rooms.VISIBLE.grow(22).intersects(r):
			divider(c,r,c.RED if wall==Sector.DOOR else color,wall==Sector.DOOR)
	if map.seal:
		var p = Sector.DOOR.get_center()+d
		if SCREEN.has_point(p):
			c.frame(Rect2(p-Vector2(93,17),Vector2(186,34)),c.INK,c.RED)
			c.middle(p.x,p.y+6,"Bridge key required",16,c.RED,true)
