extends RefCounted

# The molten lines run east under one long service bridge. Its grated
# shoulders extend across both mouths of the trough, above the machinery.
const Steel = preload("res://ui/forge_steel.gd")
const Heat = Steel.Heat
const Ash = Steel.Ash
const WEST = -1500.
const SECTIONS = 10
const PITCH = 210.
const HALF = 82.
const SLAG = Color("ff8533")
const SHADOW = Color("070710ab")

static func pipe(c,p,t):
	# Drains and local steam behind the elevated crossing.
	c.draw_set_transform(p)
	Steel.tile(c,Steel.DUCT,Rect2(-42,-99,84,198),Color("9e8884"),Heat.PLANT)
	c.box(-44,-75,88,17,Steel.INK)
	c.box(-44,-72,88,12,Color("846548"))
	c.box(-44,-69,88,3,Steel.BRASS)
	c.box(-13,-81,26,27,Steel.INK)
	c.box(-10,-78,20,21,Color("71503d"))
	c.box(-3,-73,6,11,SLAG)
	c.draw_set_transform(Vector2.ZERO)
	c.halo(p,94,Color(SLAG,.42+.08*cos(t*1.9)))

static func mouth(c,d,t):
	for side in [-1,1]:
		var p = Vector2(-1256,side*198)+d
		if Steel.SCREEN.has_point(p):
			pipe(c,p,t)
			Steel.flare(c,p+Vector2(41,-24),SLAG,t+side*2)
	for x in [-1084,-691,-534,-12,328]:
		var column = x+d.x
		if column< -110 or column>1550:
			continue
		for side in [-1,1]:
			var center = Vector2(column,d.y+side*192)
			if not Steel.SCREEN.has_point(center):
				continue
			c.draw_set_transform(center,PI*.5)
			c.box(-114,-28,228,60,SHADOW)
			Steel.tile(c,Steel.BRACE,Rect2(-113,-24,226,48),Color("b08372"),Heat.ROCK)
			c.draw_set_transform(Vector2.ZERO)
			var vent = center+Vector2(0,side*64)
			Steel.flare(c,vent,SLAG,t+x*.001)
	for x in range(-1176,390,132):
		var pos = x+d.x
		if pos< -142 or pos>1440:
			continue
		for side in [-1,1]:
			var y = d.y+side*282
			if y<0 or y>876:
				continue
			c.box(pos,y-17,132,34,Steel.INK)
			c.box(pos,y-14,132,28,Color("64382b"))
			c.box(pos,y-11,131,22,Color("36212a"))
			c.box(pos,y-6,132,5,Color("774135"))
			c.box(pos+5,y-17,15,34,Color("201c23"))
			c.box(pos+7,y-17,10,34,Color("8f553c"))
			c.halo(Vector2(pos+33,y),49,Color(SLAG,.31))

static func section(c,p,t,reverse,i):
	c.draw_set_transform(p)
	c.box(0,-106,PITCH,224,SHADOW)
	c.box(0,-92,PITCH,184,Steel.INK)
	Steel.tile(c,Steel.TREAD,Rect2(0,-HALF,PITCH,2*HALF),Color("8b9097"))
	Steel.tile(c,Steel.GRILL,Rect2(9,-42,38,84),Color("8c7a74a2"))
	for side in [-1,1]:
		var y = side*HALF
		Steel.tile(c,Steel.BRACE,Rect2(0,y-16,PITCH,32),Color("ae8880"),Heat.ROCK)
		c.box(0,y-19*side-2,PITCH,4,Steel.INK)
		c.box(0,y-20*side-1,PITCH,2,Color("804832"))
		c.box(0,y-31*side-1,PITCH,2,Color("8c592e"))
		c.box(41,y-30*side-1,81,2,Color("392626"))
		c.box(0,y-12,14,24,Steel.INK)
		c.box(3,y-10,8,20,Steel.BRASS)
		var v = Vector2(32,y-20*side)
		c.halo(v,64,Color(SLAG,.21))
	c.draw_set_transform(Vector2.ZERO)
	if i in [3,5,7,9]:
		var tint = Steel.READY if reverse else Steel.AMBER
		Steel.chevrons(c,p+Vector2(116,0),Vector2.LEFT if reverse else Vector2.RIGHT,tint,t)

static func paint(c,d,t):
	if d.x-1256>1440 or d.x+628<0 or d.y>1176 or d.y< -287:
		return
	mouth(c,d,t)
	var reverse = Ash.won(c.run.record)
	if d.y> -120 and d.y<1010:
		for i in SECTIONS:
			var p = Vector2(WEST+PITCH*i,0)+d
			if p.x< -PITCH or p.x>1440:
				continue
			section(c,p,t,reverse,i)
	# Only the marked nozzle beds vent onto the flight level.
	for h in c.run.forge.plumes:
		var span = h.b.y-h.a.y
		var r = Rect2(h.a+d-Vector2(h.radius+20,0),Vector2(2*h.radius+40,span))
		if not Steel.SCREEN.intersects(r):
			continue
		c.draw_rect(Rect2(r.position+Vector2(9,2),r.size),SHADOW)
		c.draw_rect(r,Steel.INK)
		c.draw_rect(r.grow(-1.8),Color("644836"),false,2.4)
