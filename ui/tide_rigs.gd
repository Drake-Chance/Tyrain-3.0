extends RefCounted

# The same sockets drive the survey models, live structures and torn-off
# assemblies. Local +Y is the forward axis. All measurements in world pixels.
const Textures = preload("res://world/textures.gd")
const ART = ["res://assets/structures.png","res://assets/engines.png",
	"res://assets/powerplants.png","res://assets/artillery.png"]
const COLORS = [Color("ffa45a"), Color("e094ff"), Color("bbf580"), Color("ff675a")]
const DARK = Color("080e1c")
const FOOT = [0,Rect2(85,67,482,483)]
const GUN = [0,Rect2(705,55,466,570)]
const BOWL = [0,Rect2(76,643,490,553)]
const TANK = [0,Rect2(657,658,559,529)]
const DRIVE = [1,Rect2(362,0,362,362)]
const GRIP = [1,Rect2(724,362,362,362)]
const CLAMP = [1,Rect2(362,362,362,362)]
const COIL = [2,Rect2(362,0,362,362)]
const EYE = [2,Rect2(724,0,362,362)]
const HEART = [2,Rect2(1086,0,362,362)]
const RIM = [2,Rect2(362,362,362,362)]
const LENS = [2,Rect2(724,362,362,362)]
const SPORE = [2,Rect2(1086,362,362,362)]
const CUTTER = [3,Rect2(0,0,443,443)]
const SPOUT = [3,Rect2(443,443,443,443)]
const LUNG = [3,Rect2(1330,0,443,443)]
const KEEL = [2,Rect2(362,724,362,362)]
const RAM = [2,Rect2(724,724,362,362)]

static func piece(c,basis,id,size,tint):
	c.draw_set_transform_matrix(basis)
	var rect = Rect2(-size*.5,size)
	c.draw_texture_rect_region(Textures.fetch(ART[id[0]]),rect,id[1].grow(-2),tint)

static func studs(c,basis,spread,color):
	c.draw_set_transform_matrix(basis)
	for side in [-1,1]:
		var point = Vector2(side*spread,0)
		c.draw_line(point-Vector2(0,10),point+Vector2(0,10),DARK,7,true)
		c.draw_line(point-Vector2(0,8),point+Vector2(0,8),color,3,true)
		c.draw_line(point-Vector2(0,6),point,color.lightened(.62),1.5,true)

static func arm(c,basis,index,tint):
	match index:
		0:
			piece(c,basis,SPOUT,Vector2(52,58),tint)
		1:
			piece(c,basis,CUTTER,Vector2(117,111),tint)
		2:
			piece(c,basis,LUNG,Vector2(71,75),tint)

static func sockets(index,k,t):
	# The three rams, twin shears and seed pods extend on separate cycles.
	var frames = []
	var n = 2 if index==1 else 3
	for i in n:
		if index==1:
			var slide = (i*2-1)*(43+7*k)
			frames.append(Transform2D(0,Vector2(slide,-7-8*k)))
		else:
			var a = i*TAU/3.0
			var pulse = 3*sin(t*2.5+a)
			var distance = (51 if index==0 else 44)+pulse+8*k
			frames.append(Transform2D(a,Vector2.UP.rotated(a)*distance))
	return frames

static func pump(c,basis,index,k,t,tint,vent=0.0):
	if index==0:
		piece(c,basis,BOWL,Vector2(131,143),tint)
	else:
		var color = Color("e1c6ef") if index==1 else Color("ccb994")
		piece(c,basis,FOOT,Vector2.ONE*117,tint*color)
	if index==1:
		for side in [-1,1]:
			piece(c,basis.translated_local(Vector2(43*side,32)),CLAMP,Vector2(74,85),tint)
	elif index==2:
		for i in 3:
			var mount = basis.rotated_local(PI*(1+2*i)/3.0)
			piece(c,mount.translated_local(Vector2(0,-55)),COIL,Vector2.ONE*45,tint)
	for frame in sockets(index,k+vent,t):
		arm(c,basis*frame,index,tint)
	var core = basis.rotated_local(t*(.33+.12*index))
	piece(c,core,[RIM,LENS,SPORE][index],Vector2.ONE*(87-8*k),tint)
	c.draw_set_transform_matrix(basis)
	c.draw_circle(Vector2.ZERO,20+vent*11,DARK,true,-1,true)
	c.draw_arc(Vector2.ZERO,17+vent*12,0,TAU,36,COLORS[index]*tint,2.5,true)
	for i in 6:
		var a = t*1.9+i*TAU/6.0
		c.draw_arc(Vector2.ZERO,11+vent*14,a,a+.82,6,COLORS[index]*tint,4,true)
	c.draw_circle(Vector2.ZERO,5,COLORS[index].lightened(.54)*tint,true,-1,true)
	var n = 2 if index==1 else 3
	for i in n:
		var angle = i*TAU/n+PI*.5
		c.draw_arc(Vector2.ZERO,38,angle-.26,angle+.26,11,COLORS[index]*tint,2.5,true)
	if vent:
		piece(c,basis,HEART,Vector2.ONE*(52+7*vent),tint)

static func rail(side,k,open):
	return side*(55+8*k+7*open)

static func pontoon(c,basis,side,k,open,tint):
	var spread = rail(side,k,open)
	var mount = basis.translated_local(Vector2(spread,-34))
	piece(c,mount.rotated_local(PI),DRIVE,Vector2(93,103),tint)
	piece(c,mount.translated_local(Vector2(0,46)),COIL,Vector2(63,81),tint)
	studs(c,mount.translated_local(Vector2(0,2)),24,COLORS[3]*tint)
	var claw = basis.translated_local(Vector2(spread,42+8*k)).rotated_local(side*(.21-.35*open))
	piece(c,claw,GRIP,Vector2(83,104),tint)

static func dredge(c,basis,k,t,open,tint,vent=0.0):
	piece(c,basis.translated_local(Vector2(0,-14)),KEEL,Vector2(130,193),tint)
	piece(c,basis.translated_local(Vector2(0,38)).rotated_local(PI),RAM,Vector2(122,146),tint)
	for side in [-1,1]:
		pontoon(c,basis,side,k+vent,open,tint)
	piece(c,basis.translated_local(Vector2(0,43+7*k)).rotated_local(PI),SPOUT,Vector2(74,102),tint)
	piece(c,basis.translated_local(Vector2(0,-61)),COIL,Vector2(58,78),tint)
	piece(c,basis,TANK,Vector2(114,114),tint)
	piece(c,basis.rotated_local(-t*.41),RIM,Vector2.ONE*111,tint*Color("ff9257"))
	if vent:
		piece(c,basis,HEART,Vector2.ONE*(69+19*vent),tint)
	else:
		piece(c,basis.rotated_local(PI),EYE,Vector2.ONE*(75+11*k),tint)
	studs(c,basis,45,Color("ffdb8a")*tint)

static func battery(c,basis,tint):
	piece(c,basis.translated_local(Vector2(0,6)),GUN,Vector2(58,71),tint)
