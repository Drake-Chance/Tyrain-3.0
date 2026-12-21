extends RefCounted

# Shared by the course chart and the moving ship. A hauler's local nose
# points down, and all sockets are in pixels at the 62 px collision radius.
const Sector = preload("res://world/rogue_map.gd")
const Textures = preload("res://world/textures.gd")
const Fleet = preload("res://world/convoy.gd")
const GOLD = Color("ffba5d")
const MINT = Color("6effcf")
const INK = Color("050b17")
const DRIVES = [Vector2(-36,-53),Vector2(36,-53)]
const REACTOR = "res://assets/engines.png"
const HULL = "res://assets/freeport.png"
const CARGO = "res://assets/structures.png"
const PATHS = [REACTOR,HULL,CARGO,Fleet.ART]
const LOCKER = Rect2(85,67,482,483)
const RAIDER = Rect2(705,55,466,570)
const PLAYFIELD = Rect2(0,80,1440,726)
const PLATE = Vector2(184,52)

static func badge(c,p,r,tint=GOLD):
	# A split tail. At radar scale the two separated drives remain visible.
	var tip = PackedVector2Array()
	for point in [Vector2(0,-1),Vector2(1,-.18),Vector2(1,.12),
			Vector2(0,-.45),Vector2(-1,.12),Vector2(-1,-.18)]:
		tip.append(p+point*r)
	c.draw_colored_polygon(tip,tint)
	for side in [-1,1]:
		var pos = p+Vector2(side*.56-.29,.23)*r
		c.draw_rect(Rect2(pos,Vector2(.58,.7)*r),tint)
	if r>8:
		c.draw_circle(p+Vector2(0,.17*r),.16*r,MINT)

static func plate(p,pilot,forward,radio=false,boarding=false):
	# Project the label's nearest edge onto the bow. This makes it
	# follow a bend without jumping from the hauler's flank to its nose.
	var half = PLATE*.5
	var margin = 154.0 if boarding else 86.0
	var preferred = p+forward*(margin+half.dot(forward.abs()))
	var x = clampf(p.x,106,1334)
	var y = clampf(p.y,116,774)
	var front_y = signf(forward.y if forward.y else -1)
	var front_x = signf(forward.x if forward.x else -1)
	var candidates = [preferred]
	var blocked = [Rect2(1152,105,264,134),Rect2(22,106,245,107),
		Rect2(pilot-Vector2(56,58),Vector2(112,116))]
	if radio:
		blocked.append(Rect2(20,575,472,110))
	# Near a corner the minimap or a radio transmission can block
	# both short placements. Try one step farther out before giving up.
	for extra in [0,78,154]:
		var vertical = Vector2(x,p.y+front_y*(margin+half.y+extra))
		var flank = Vector2(p.x+front_x*(margin+half.x+extra),y)
		candidates.append_array([flank,vertical] if absf(forward.x)>.56 else [vertical,flank])
		candidates.append_array([Vector2(x,2*p.y-vertical.y),Vector2(2*p.x-flank.x,y)])
		for center in candidates:
			var rect = Rect2((center-half).round(),PLATE)
			if PLAYFIELD.encloses(rect.grow(3)) and not blocked.any(func(panel):return panel.intersects(rect)):
				return rect
		candidates.clear()
	return Rect2(Vector2(x,y)-half,PLATE)

static func motor_source(area,size):
	var cell = size/Vector2(4,3)
	var column = 1 if area==Sector.DRIFT else 2
	return Rect2(Vector2(column*cell.x,0),cell).grow(-2)

static func fuselage(c,basis,tint):
	# Breakwater's heavy transport provides the keel and armored cab.
	var texture = Textures.fetch(HULL)
	var k = texture.get_width()/1254.0
	var crop = Rect2(Vector2(620,121)*k,Vector2(634,325)*k)
	c.draw_set_transform_matrix(basis.rotated_local(PI*.5))
	c.draw_texture_rect_region(texture,Rect2(-68,-42,144,84),crop,tint)

static func containers(c,basis,area,tint):
	var heavy = area==Sector.REACH
	var shell = Textures.fetch(Fleet.ART)
	# Convert the deck vehicle housings into cargo cylinders and paired
	# railguns. Keep the clamps, without their ground chassis.
	var src = Rect2(674,516,188,483) if heavy else Rect2(683,7,170,492)
	c.draw_set_transform_matrix(basis)
	for sign_x in [-1,1]:
		var x = 36*sign_x
		c.draw_line(Vector2(x,-18),Vector2(x,31),INK*tint,40,true)
		c.draw_line(Vector2(x,-18),Vector2(x,31),Color("97725d")*tint,37,true)
		var edge = x+19*sign_x
		c.draw_line(Vector2(edge,-14),Vector2(edge,28),Color("e8c1a3")*tint,1.5,true)
		c.draw_line(Vector2(edge,17),Vector2(edge,25),Color("ff544c")*tint,3,true)
		var arm = Vector2(x,-1)
		c.draw_line(arm,arm+Vector2(-18*sign_x,29),INK*tint,9,true)
		c.draw_line(arm,arm+Vector2(-18*sign_x,29),Color("968075")*tint,4,true)
	for sign_x in [-1,1]:
		var side = basis.translated_local(Vector2(36*sign_x,12)).rotated_local(PI)
		c.draw_set_transform_matrix(side)
		c.draw_texture_rect_region(shell,Rect2(-17,-34,34,68),src,tint)

static func engines(c,basis,area,drives,tint):
	var sheet = Textures.fetch(REACTOR)
	var src = motor_source(area,sheet.get_size())
	for i in 2:
		var socket = DRIVES[i]+Vector2(0,15)
		var pose = basis.translated_local(socket).rotated_local(PI)
		var ink = tint if drives[i]>0 else Color("584455")*tint
		c.draw_set_transform_matrix(pose)
		c.draw_texture_rect_region(sheet,Rect2(-25,-33,50,66),src,ink)

static func vault(c,basis,area,hatch,tint):
	var sheet = Textures.fetch(CARGO)
	var heavy = area==Sector.REACH
	c.draw_set_transform_matrix(basis)
	if heavy:
		c.draw_texture_rect_region(sheet,Rect2(-21,27,42,51),RAIDER,tint)
	c.draw_texture_rect_region(sheet,Rect2(-22,-25,44,44),LOCKER,Color("a4adbd")*tint)
	# Armored shutters pull apart when the second turbine fails.
	var outer = Color("ab4231") if heavy else Color("aa7e42")
	for side in [-1,1]:
		var arm = Vector2(side*(12+hatch*14),-20)
		c.draw_line(arm,arm+Vector2(0,35),INK,12,true)
		c.draw_line(arm,arm+Vector2(0,35),outer,9,true)
		for y in [5,27]:
			var pin = arm+Vector2(-4,y)
			c.draw_line(pin,pin+Vector2(8,0),Color("42282a"),5,true)
			c.draw_line(pin,pin+Vector2(8,0),Color("ffd296"),3,true)
	c.draw_set_transform_matrix(basis.translated_local(Vector2(0,-4)).rotated_local(PI))
	c.draw_circle(Vector2.ZERO,12,INK,true,-1,true)
	badge(c,Vector2.ZERO,8.6,MINT if hatch>0 else GOLD)

static func body(c,basis,area,drives,hatch,tint):
	fuselage(c,basis,tint)
	containers(c,basis,area,tint)
	engines(c,basis,area,drives,tint)
	vault(c,basis,area,hatch,tint)

static func model(c,p,r,area,angle=0.0,drives=[1.0,1.0],hatch=0.0):
	var basis = Transform2D(angle+PI,p).scaled_local(Vector2.ONE*r/62)
	body(c,basis,area,drives,hatch,Color.WHITE)
	c.draw_set_transform(Vector2.ZERO)
