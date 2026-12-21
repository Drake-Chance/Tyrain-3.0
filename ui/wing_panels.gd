extends RefCounted

# A shared set of machined surfaces for the roster, berth and flight.
# Mirror half a wing about the cockpit, then cache the finished plate.
const Metal = preload("res://ui/bridge_metal.gd")
const COLORS = [Color("63dcff"),Color("6dffc3"),Color("ffc45f")]
const DEEP = [Color("1a477c"),Color("077068"),Color("99441d")]
const INK = Color("090e1d")
const EDGE = Color("d4e3f1")
const RIM = Color("63778b")
const GOLD = Color("ffdb70")
static var plates = {}
static var bridges = {}
var skin = Metal.new()
var side = 1
var paint
var dark

func p(x,y):
	return Vector2(x*side,y)

func quad(a,b,c,d,start,end):
	skin.triangle(a,b,c,start,start,end)
	skin.triangle(c,d,a,end,end,start)

func stripes(grade,x,y):
	for i in grade:
		var h = y+i*6.5
		quad(p(x,h+3),p(x+13,h),p(x+13,h+5),p(x,h+8),INK,INK)
		quad(p(x,h+3),p(x+13,h),p(x+13,h+3.8),p(x,h+6.8),Color("ffed96"),Color("ffa548"))

func interceptor(grade):
	# The forward spar runs all the way to the blade tip. An opening
	# between the flaps leaves a fork visible even at flight scale.
	quad(p(7,-34),p(44,5),p(50,42),p(5,20),INK,INK)
	quad(p(10,-28),p(42,6),p(48,37),p(8,16),EDGE,RIM)
	quad(p(10,-26),p(41,8),p(47,34),p(7,11),dark,dark.darkened(.46))
	quad(p(10,-15),p(42,12),p(45,31),p(9,6),paint,dark)
	skin.triangle(p(13,-10),p(40,12),p(29,14),EDGE,paint,RIM)
	quad(p(14,13),p(32,23),p(25,40),p(9,33),INK,INK)
	quad(p(14,15),p(30,24),p(24,38),p(11,33),RIM,dark)
	skin.triangle(p(37,8),p(44,14),p(47,32),EDGE,paint,paint)
	skin.triangle(p(8,-43),p(15,-15),p(5,-3),EDGE,dark,INK)
	stripes(grade,28,14)

func medic(grade):
	# A long rescue fork surrounds two round induction pods.
	quad(p(6,-37),p(45,-18),p(43,19),p(8,33),INK,INK)
	quad(p(8,-33),p(43,-16),p(40,17),p(8,29),EDGE,dark)
	quad(p(11,-26),p(41,-12),p(39,15),p(9,20),paint,dark)
	skin.triangle(p(13,-30),p(29,-22),p(15,-6),EDGE,RIM,dark)
	quad(p(19,12),p(42,1),p(38,31),p(25,43),INK,INK)
	quad(p(22,14),p(40,5),p(36,29),p(26,39),EDGE,dark)
	quad(p(25,22),p(38,13),p(34,29),p(27,35),paint,dark)
	var node = p(33,-5)
	skin.band(node,10,0,TAU,32,INK,15)
	skin.band(node,13,0,TAU,32,EDGE,5)
	skin.band(node,12,0,TAU,32,dark,3)
	skin.band(node,8,0,TAU,32,paint,3)
	stripes(grade,24,13)

func gunship(grade):
	# Broad, square shoulders and slotted orange ceramic shields.
	quad(p(7,-29),p(40,-29),p(50,20),p(4,32),INK,INK)
	quad(p(14,-26),p(38,-26),p(48,18),p(6,29),EDGE,RIM)
	quad(p(10,-22),p(37,-22),p(45,14),p(10,26),dark,INK)
	quad(p(21,-18),p(37,-18),p(43,13),p(14,20),paint,dark)
	quad(p(21,19),p(46,14),p(40,34),p(17,38),INK,INK)
	quad(p(22,21),p(43,17),p(38,32),p(16,35),EDGE,RIM)
	quad(p(21,25),p(41,21),p(37,31),p(16,34),paint,dark)
	for i in 4:
		var y = -14+i*5
		quad(p(30,y),p(36+i,y),p(36+i,y+3),p(30,y+3),INK,dark)
	stripes(grade,28,4)

func visor(index):
	if index==1:
		var hub = Vector2(0,-3)
		for band in [[13,INK,5],[13,RIM,3],[12,EDGE,1],[6,INK,12]]:
			skin.band(hub,band[0],0,TAU,40,band[1],band[2])
		for i in 6:
			var a = i*PI/3
			skin.band(hub,13,a+.11,a+.7,10,paint,1.6)
		for i in 4:
			var stem = Vector2.from_angle(i*PI*.5)
			var cross_bar = stem.orthogonal()*2.75
			var tip = hub+stem*8
			quad(hub-cross_bar,hub+cross_bar,tip+cross_bar,tip-cross_bar,Color.WHITE,paint)
		return
	var nose = -13 if index==0 else 8
	for sx in [-1,1]:
		side = sx
		var center = Vector2(0,nose)
		quad(center+p(0,-15),center+p(8,-5),center+p(7,11),center+p(0,14),INK,INK)
		quad(center+p(0,-13),center+p(6,-5),center+p(5,10),center+p(0,12),RIM,dark)
		quad(center+p(0,-12),center+p(5,-4),center+p(4,8),center+p(0,10),paint,INK)
		if sx<0:
			skin.triangle(center+p(0,-10),center+p(4,-4),center+p(2,5),Color.WHITE,paint,dark)

static func bridge(index):
	if not bridges.has(index):
		var builder = new()
		builder.paint = COLORS[index]
		builder.dark = DEEP[index]
		builder.visor(index)
		bridges[index] = builder.skin.mesh()
	return bridges[index]

static func plate(index,grade,fragment=0):
	var key = index*3+grade+fragment*9
	if not plates.has(key):
		var builder = new()
		builder.paint = COLORS[index]
		builder.dark = DEEP[index]
		for sx in [-1,1]:
			if fragment and fragment!=sx:
				continue
			builder.side = sx
			match index:
				0: builder.interceptor(grade)
				1: builder.medic(grade)
				2: builder.gunship(grade)
		plates[key] = builder.skin.mesh()
	return plates[key]
