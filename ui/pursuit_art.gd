extends RefCounted

# The chart and the live encounter share exactly the same airframes and
# regalia. These two entry points only need a CanvasItem.
const Textures = preload("res://world/textures.gd")
const Rivals = preload("res://world/rivals.gd")
const Hardware = preload("res://world/hardware.gd")
const GOLD = Color("ffc36a")
const INK = Color("040917")
const COLORS = [Color("ff6244"),Color("ffb13c"),Color("6ee6ff"),Color("cc86ff"),Color("ff567f")]
const FRAME = [1,2,3,4,0]
const NOZZLES = [
	[Vector2(37,-81)],[Vector2(28,-63)],
	[Vector2(0,-71),Vector2(48,-39)],[Vector2(21,-75)],[Vector2(0,-83),Vector2(30,-60)]
]
const SIZE = [Vector2(166,193),Vector2(176,145),Vector2(202,167),Vector2(181,182),Vector2(157,157)]

# Atlas column, row, material. The forward direction in the rival atlas
# is down, while equipment artwork faces up.
const TURBINE = Vector3i(2,0,2)
const LANCE = Vector3i(1,0,3)
const BLADE = Vector3i(0,2,1)
const ROCKETS = Vector3i(2,1,3)
const BREACH = Vector3i(2,0,1)
const EMITTER = Vector3i(0,0,1)
const ION = Vector3i(0,0,0)
const PRONG = Vector3i(0,0,3)
const ORB = Vector3i(2,1,1)
const RAIL = Vector3i(2,0,0)
const SIGHT = Vector3i(2,2,0)

# Positions are in hundredths of the collision radius. A nonzero lateral
# offset installs a pair of mirror mounts, with a separate gun cant.
const MOUNTS = [
	[[TURBINE,Vector4(36,-54,47,60),.16],[LANCE,Vector4(51,2,57,106),.16],[BLADE,Vector4(0,60,51,86),0]],
	[[ROCKETS,Vector4(67,0,81,113),0],[BREACH,Vector4(0,6,52,54),0]],
	[[ION,Vector4(33,29,39,79),-.26],[EMITTER,Vector4(46,-8,69,69),0],[ION,Vector4(0,28,45,99),0]],
	[[PRONG,Vector4(49,24,68,122),.12],[ORB,Vector4(0,-7,79,79),0]],
	[[RAIL,Vector4(72,-4,51,70),-PI*.5],[LANCE,Vector4(0,49,55,105),0],
		[TURBINE,Vector4(0,-63,52,54),0],[SIGHT,Vector4(0,0,74,74),0]]
]

static func badge(c,p,r,ink=GOLD):
	# A notched crown and red enamel center survive at radar scale.
	var outline = PackedVector2Array()
	for offset in [Vector2(-1,-.62),Vector2(-.4,-.24),Vector2(0,-.95),Vector2(.4,-.24),
			Vector2(1,-.62),Vector2(.64,.55),Vector2(0,.94),Vector2(-.64,.55)]:
		outline.append(p+offset*r)
	c.draw_colored_polygon(outline,ink)
	if r>=6:
		c.draw_circle(p+Vector2.DOWN*r*.12,r*.4,INK)
		c.draw_circle(p+Vector2.DOWN*r*.12,r*.24,Color("ff4b53"))

static func art_paths(index):
	var paths = [Rivals.ART]
	for part in MOUNTS[index]:
		var path = Hardware.ATLAS[part[0].z]
		if not path in paths:
			paths.append(path)
	return paths

static func hull_source(index):
	var id = FRAME[index]
	var origin = Vector2(id%3,floori(id/3.0))*512
	return Rect2(origin+Vector2.ONE*4,Vector2.ONE*504)

static func frame(c,basis,index,tint):
	var size = SIZE[index]
	c.draw_set_transform_matrix(basis)
	c.draw_texture_rect_region(Textures.fetch(Rivals.ART),Rect2(-size*.5,size),hull_source(index),tint)

static func mount(c,basis,tile,dimensions,angle,tint):
	var atlas = Textures.fetch(Hardware.ATLAS[tile.z])
	var cell = atlas.get_size()/Vector2(4,2 if tile.z==3 else 3)
	var source = Rect2(Vector2(tile.x,tile.y)*cell+Vector2(3,4),cell-Vector2(6,8))
	var size = Vector2(dimensions.z,dimensions.w)
	var dest = Rect2(-size*.5,size)
	for side in [-1,1]:
		var anchor = Vector2(dimensions.x*side,dimensions.y)
		c.draw_set_transform_matrix(basis.translated_local(anchor).rotated_local(PI+angle*side))
		c.draw_texture_rect_region(atlas,dest,source,tint)
		if dimensions.x==0:
			break

static func body(c,basis,index,tint):
	c.draw_set_transform_matrix(basis)
	if index==0:
		# Cross-braces run continuously underneath both lance housings.
		for side in [-1,1]:
			c.draw_line(Vector2(0,24),Vector2(53*side,-11),Color("391122"),24,true)
			c.draw_line(Vector2(0,24),Vector2(53*side,-11),Color("c05536"),15,true)
			c.draw_line(Vector2(0,24),Vector2(53*side,-11),Color("ffb066"),4,true)
	elif index==3:
		for i in 6:
			var a = i*TAU/6
			c.draw_arc(Vector2.ZERO,85,a+.033,a+1.014,15,INK,15,true)
			c.draw_arc(Vector2.ZERO,85,a+.033,a+1.014,15,Color("a997b2"),9,true)
			c.draw_arc(Vector2.ZERO,85,a+.033,a+1.014,15,Color("511e7c"),5,true)
			c.draw_arc(Vector2.ZERO,85,a+.033,a+.27,6,Color("ffcdff"),3,true)
	frame(c,basis,index,tint)
	for module in MOUNTS[index]:
		mount(c,basis,module[0],module[1],module[2],tint)
	c.draw_set_transform_matrix(basis)
	c.draw_circle(Vector2.ZERO,10,INK,true,-1,true)
	c.draw_circle(Vector2.ZERO,7,COLORS[index],true,-1,true)
	c.draw_circle(Vector2.ZERO,3,Color.WHITE,true,-1,true)

static func model(c,p,r,index,angle=0.0):
	if index not in range(FRAME.size()):
		return
	var basis = Transform2D(angle+PI,p).scaled_local(Vector2.ONE*r*.01)
	body(c,basis,index,Color.WHITE)
	c.draw_set_transform(Vector2.ZERO)
