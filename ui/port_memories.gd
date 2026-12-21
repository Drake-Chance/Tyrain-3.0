extends RefCounted

# The ring's two observation decks have room for a new tide pool and
# the transmitter the dockhands build from the recovered flight logs.
const Tide = preload("res://world/tide.gd")
const Hive = preload("res://world/hive.gd")
const INK = Color("08142a")
const BRASS = Color("ac8848")
const GOLD = Color("ffd772")
const IVORY = Color("fff1c9")
const SEA = Color("2ba59b")
const SHOOT = Color("8dffcd")

static func specimen(record):
	if record.taken.has("6/nest"):
		return 3
	if Tide.won(record):
		return 2
	return 1 if record.seen(Tide.ZONE) else 0

static func cleared(record):
	return record.evidence(2) or record.cycle>0

static func nursery(c,p,t,stage):
	var glow = Color("caff76") if stage==3 else SHOOT
	var tip = SEA.lerp(glow,.33*stage)
	c.halo(p,85,Color(tip,.32+.09*stage))
	c.draw_circle(p+Vector2(1,6),43,Color("030810ac"),true,-1,true)
	c.draw_circle(p,41,Color("1a3a49"),true,-1,true)
	c.draw_circle(p,37,Color("082238"),true,-1,true)
	for i in 10:
		var unit = Vector2.from_angle(.57+i*TAU/10)
		var normal = unit.orthogonal()
		var flow = 1.6*sin(t*1.18+i*.74)
		var distance = 18+stage*4+2.4*cos(i*1.14)
		var base = p+unit*8
		var joint = p+unit*distance*.65+normal*(6+flow)
		var end = p+unit*distance-normal*flow
		c.draw_polyline(PackedVector2Array([base,joint,end]),tip,1.3,true)
		var bud = joint+normal*(6+flow)+unit*5
		c.draw_polygon(PackedVector2Array([base,joint,bud,joint+normal*4-unit*2]),PackedColorArray([INK,SEA,tip,SEA]))
		c.draw_circle(end,1.7,glow,true,-1,true)
	if stage==3:
		for i in 3:
			var angle = t*.62+i*TAU/3.
			var point = p+Vector2.from_angle(angle)*(20+5*sin(2.79*i+t))
			c.draw_set_transform(point,angle)
			Hive.sprite(c,Hive.MOTH,Vector2.ZERO,21,Color("9bffd1"))
		c.draw_set_transform(Vector2.ZERO)
		c.halo(p,20,Color(SHOOT,.86))
	else:
		Hive.sprite(c,Hive.GOLD if stage==2 else Hive.EGG,p,31 if stage==2 else 24,Color("c5ffbf"))
	# Highlights on the curved glass dome. The fittings obscure part of
	# the specimen so it reads as a keepsake under glass.
	c.View.sprite(c,3,p,94,Color("93b4be"))
	c.draw_arc(p,31,3.27,4.25,17,Color("ecffff85"),3,true)
	c.draw_arc(p,28,3.83,4.16,9,Color("e1faffad"),1.5,true)
	c.halo(p+Vector2(-18,-24),18,Color(glow,.57))

static func broadcast(c,p,t,record):
	var victory = cleared(record)
	var ink = GOLD if victory else c.AQUA
	c.halo(p,81,Color(ink,.48 if victory else .26))
	c.draw_circle(p+Vector2(4,6),41,Color("040b19b2"),true,-1,true)
	c.draw_circle(p,38,INK,true,-1,true)
	c.View.sprite(c,3,p,84,Color("cbbda0") if victory else Color("728fad"))
	c.draw_set_transform(p,t*.13)
	c.draw_texture_rect_region(c.Textures.fetch(c.STRUCTURES),Rect2(-30,-34,60,68),c.PADS[2][0],Color.WHITE if victory else Color("9ec8ee"))
	c.draw_set_transform(Vector2.ZERO)
	c.halo(p,20,Color(ink,.82))
	for i in 3:
		var angle = 1.572+(i-1)*.83
		c.draw_arc(p,37,angle-.24,angle+.24,10,ink if record.evidence(i) else INK,4.4,true)
	if victory and not c.options.values.reduced_motion and not c.options.values.low_flash:
		# The original call is finally out on the open channel.
		for i in 2:
			var k = fposmod((t+.36*i)/6.31,1.)*3
			if k<1:
				c.draw_arc(p,43+63*k,-1.48,-.28,35,Color(IVORY,.42*(1-k)),2.1,true)

static func standard(c,p,t,side):
	var k = .48+.17*sin(t*1.67)
	c.draw_set_transform(p)
	c.halo(Vector2(0,23),71,Color(GOLD,.38))
	c.poly([-22,-6,22,-6,22,77,0,95,-22,77],Color("04121cf1"))
	c.poly([-19,0,19,0,19,75,0,90,-19,75],BRASS)
	c.poly([-17,0,17,0,17,72,0,86,-17,72],Color("104151"))
	c.poly([-11,0,11,0,11,69,0,78,-11,69],Color("0d2639"))
	for sign_x in [-1,1]:
		c.line(sign_x*15,5,sign_x*15,70,Color(GOLD,k),1)
		for y in [50,56]:
			c.line(0,y+8,sign_x*12,y,BRASS,1.5)
	# A gold lantern in the same six-sided frame as the rescue flotilla.
	c.poly([0,13,-11,24,-9,43,0,48,9,43,11,24],GOLD)
	c.poly([0,18,-8,26,-6,40,0,45,6,40,8,26],INK)
	c.halo(Vector2(0,34),19,Color(GOLD,k+.32))
	c.poly([-4,33,1,25,1,30,4,29,4,37,0,41,-4,37],IVORY)
	c.box(-26,-6,52,8,INK)
	c.box(-25,-4,50,4,BRASS)
	c.box(-23,-4,46,1,IVORY)
	c.halo(Vector2(24*side,-4),18,Color(GOLD,k))
	c.draw_set_transform(Vector2.ZERO)

static func paint(c,t):
	var record = c.run.record
	var stage = specimen(record)
	if stage:
		nursery(c,c.CENTER+Vector2(-115,-160),t,stage)
	if record.evidence(0) or record.evidence(1) or cleared(record):
		broadcast(c,c.CENTER+Vector2(115,-160),t,record)
	if cleared(record):
		for side in [-1,1]:
			standard(c,c.CENTER+Vector2(side*182,-321),t,side)
