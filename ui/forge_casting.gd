extends RefCounted

# A sunken press floor surrounded by a single casting trough. Bearings
# and trusses are below the player. The entire casting bay is traversable.
const Steel = preload("res://ui/forge_steel.gd")
const Heat = Steel.Heat
const Rooms = preload("res://ui/explore_fx_rooms.gd")
const Ash = Steel.Ash
const HOT = Color("ff9d4f")
const COLD = Color("62d9df")
const SMOKE = Color("050b1787")
const PLUM = Color("736678")
const EDGE = 516.
const BAND = 58.
static var rails = {}

# Wrap a steel walkway around the trough with no cut across the flight
# path. Four independent meshes replace hundreds of moving components.
static func race(radius,width,count,truss):
	if rails.has(radius):
		return rails[radius]
	var verts = PackedVector2Array()
	var uv = PackedVector2Array()
	var indices = PackedInt32Array()
	var rect = Steel.BRACE if truss else Steel.SILL
	var extent = Steel.ROCK_SIZE if truss else Steel.DECK_SIZE
	for i in count:
		for j in 6:
			var f = j*.2
			var v = Vector2.from_angle(TAU*(i+f)/count)
			var a = verts.size()
			for sign_r in [0,1]:
				var texel = Vector2(f,sign_r) if truss else Vector2(sign_r,f)
				uv.append((rect.position+texel*rect.size)/extent)
				verts.append(v*(radius+(sign_r-.5)*width))
			if j:
				indices.append_array([a-2,a-1,a,a,a-1,a+1])
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	rails[radius] = mesh
	return mesh

static func bearing(c,p,t,tint):
	var steel = c.Textures.fetch(Heat.DECK)
	var bridge = c.Textures.fetch(Heat.ROCK)
	var pose = Transform2D(0,p)
	c.draw_mesh(race(EDGE+BAND+20,51,36,true),bridge,pose,Color("8c7d82"))
	c.draw_mesh(race(EDGE-BAND-23,54,32,true),bridge,pose,Color("a8907c"))
	c.draw_arc(p,EDGE+BAND,0,TAU,156,Color(tint,.38),4)
	c.draw_arc(p,EDGE-BAND,0,TAU,144,Color(tint,.29),5)
	if not Steel.SCREEN.grow(350).has_point(p):
		return
	c.draw_mesh(race(321,35,26,false),steel,pose,Color("716176"))
	c.draw_mesh(race(255,51,23,false),steel,Transform2D(t*.029,p),Color("817788"))
	c.draw_arc(p,318,0,TAU,92,SMOKE,19)
	c.draw_arc(p,245,0,TAU,88,Color("35526b"),4)
	c.draw_arc(p,225,0,TAU,88,Color("071224ad"),7)
	for i in 12:
		var a = i*TAU/12
		var q = p+Vector2.from_angle(a)*318.
		if not Steel.SCREEN.has_point(q):
			continue
		c.draw_arc(p,318,a-.094,a+.094,6,Color(tint,.23),3)
		c.draw_arc(p,318,a-.031,a+.031,3,Color(tint,.67),3.6)
		c.halo(q,56,Color(tint,.19))
	# The die is sunk below a dark safety glass panel. Avoid active
	# markers here, where the electrical tether crosses both machines.
	c.draw_set_transform(p-Vector2(0,25),0,Vector2.ONE*1.58)
	Rooms.insignia(c,Color(tint,.12))
	c.draw_set_transform(Vector2.ZERO)
	Steel.stencil(c,p+Vector2(0,56),"CASTING BAY",tint)

static func catwalk(c,p,v,tint,west):
	c.draw_set_transform(p,v.angle())
	var half = 81 if west else 53
	# The west apron meets the service bridge. The other three terminate
	# in tapered lifting plates with recessed warning paint.
	var left = -145
	var right = 145
	c.poly([left+27,-half,left,-half+27,left,half-27,left+27,half,
		right-26,half,right,half-25,right,-half+25,right-26,-half],Steel.INK)
	Steel.tile(c,Steel.TREAD,Rect2(-122,-half,244,2*half),Color("8a8b9d"))
	for side in [-1,1]:
		var y = side*half
		Steel.tile(c,Steel.BRACE,Rect2(-123,y-14,246,28),PLUM,Heat.ROCK)
		c.box(-122,y-20*side,244,2,Color(tint,.49))
		c.halo(Vector2(0,y),78,Color(tint,.16))
		if not (side==1 and west):
			var count = 6 if west else 3
			Steel.warning(c,Vector2(122*side,-8*count),Vector2.DOWN,count,Steel.BRASS)
		for edge in [-1,1]:
			var bolt = Vector2(edge*107,y)
			c.box(bolt.x-6,y-14,12,28,Steel.INK)
			c.box(bolt.x-4,y-11,8,22,Steel.STEEL)
			c.box(bolt.x-2,y-6,4,12,Color(tint,.59))
	c.draw_set_transform(Vector2.ZERO)

static func brace(c,p,v,tint):
	c.draw_set_transform(p,v.angle())
	c.box(-69,-24,162,58,SMOKE)
	Steel.tile(c,Steel.BRACE,Rect2(-81,-25,167,50),Color("856b64"),Heat.ROCK)
	for x in [-68,68]:
		Steel.tile(c,Steel.SILL,Rect2(x-15,-34,30,68),Color("ad968e"))
		c.box(x-3,-11,6,22,Color(tint,.61))
	c.draw_set_transform(Vector2.ZERO)

static func feeder(c,p,corner):
	# Heavy paired ducts carry the four corner pours into the circular
	# trough. These lie behind the race and far below passing aircraft.
	var direction = p.direction_to(corner)
	var at = corner-direction*202
	if not Steel.SCREEN.grow(215).has_point(at):
		return
	c.draw_set_transform(at,direction.angle()+PI*.5)
	c.box(-43,-207,90,429,SMOKE)
	Steel.tile(c,Steel.DUCT,Rect2(-36,-201,72,402),Color("7b676b"),Heat.PLANT)
	for y in [-64,96]:
		c.box(-44,y-12,88,29,Steel.INK)
		c.box(-40,y-9,80,19,Steel.STEEL)
		c.box(-32,y-6,64,3,PLUM)
	c.draw_set_transform(Vector2.ZERO)

static func furnace(c,p,t,won,tint):
	if not Steel.SCREEN.grow(95).has_point(p):
		return
	c.draw_set_transform(p)
	c.cut_panel(Rect2(-117,-96,239,212),Color("02081492"),19)
	Steel.tile(c,Steel.TREAD,Rect2(-113,-93,226,196),Color("867b75"))
	Steel.tile(c,Steel.KILN,Rect2(-94,-88,188,179),Color("736f81") if won else Color("d09a81"),Heat.ROCK)
	for side in [-1,1]:
		var y = side*92
		Steel.tile(c,Steel.BRACE,Rect2(-113,y-16,226,32),Color("8d7070"),Heat.ROCK)
		c.box(-54,y-6,108,10,Steel.INK)
		Steel.warning(c,Vector2(-48,y-1),Vector2.RIGHT,6,Color(tint,.51))
	c.draw_set_transform(Vector2.ZERO)
	if won:
		Steel.cooler(c,p,49,0,tint,Color("6a8392"))
	else:
		Steel.flare(c,p,HOT,t)

static func paint(c,d,t):
	var p = Ash.CENTER+d
	if p.x>2330:
		return
	var won = Ash.won(c.run.record)
	var tint = COLD if won else HOT
	for side in [-1,1]:
		for edge in [-1,1]:
			var corner = p+Vector2(side*571,edge*718)
			feeder(c,p,corner)
			furnace(c,corner,t+side+edge*.33,won,tint)
	bearing(c,p,t,tint)
	for i in 16:
		var v = Vector2.from_angle(i*TAU/16)
		var q = p+v*EDGE
		if not Steel.SCREEN.grow(59).has_point(q):
			continue
		if i%4==0:
			catwalk(c,q,v,tint,i==8)
		else:
			brace(c,q,v,tint)
