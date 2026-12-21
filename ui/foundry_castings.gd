extends RefCounted

# Machined parts, in local coordinates around the 59 px collision hull.
# Fixed surfaces are baked once. Each moving cheek can detach on defeat.
const Metal = preload("res://ui/bridge_metal.gd")
const INK = Color("070c1b")
const STEEL = Color("667692")
const ALLOY = Color("b8c6d9")
const SHADE = Color("303246")
const GOLD = Color("ffc261")
const COLORS = [Color("ce92ff"),Color("69e9ff")]
const DARK = [Color("603b8f"),Color("12648e")]
static var pieces = {}
var mold = Metal.new()
var side = 1

func p(x,y):
	return Vector2(side*x,y)

func quad(a,b,c,d,top,bottom):
	mold.triangle(a,b,c,top,top,bottom)
	mold.triangle(c,d,a,bottom,bottom,top)

func rivet(x,y):
	var q = p(x,y)
	mold.band(q,1.8,0,TAU,9,INK,3.6)
	mold.band(q-Vector2(.4,.6),1.15,0,TAU,8,ALLOY,2.3)
	mold.band(q-.5*Vector2.ONE,.47,0,TAU,6,STEEL,.94)

func strip(x,y,width,high,low):
	quad(p(x,y),p(x+width,y),p(x+width,y+2),p(x,y+2),high,low)

func girder(i):
	var accent = COLORS[i]
	# Two rails and a saddle shared by the twin presses.
	quad(p(0,-51),p(25,-42),p(31,35),p(0,49),INK,INK)
	quad(p(0,-48),p(23,-40),p(26,33),p(0,46),ALLOY,SHADE)
	quad(p(0,-44),p(21,-36),p(23,31),p(0,43),DARK[i],INK)
	quad(p(10,-41),p(22,-37),p(24,30),p(14,33),STEEL,INK)
	quad(p(23,-37),p(27,-32),p(28,13),p(24,20),accent,DARK[i])
	for j in 4:
		strip(1,-42+4*j,8,INK,STEEL)

func hammer():
	# A broad, squared forging head, with an exposed central striking edge.
	quad(p(0,-17),p(55,-14),p(48,12),p(0,20),INK,INK)
	quad(p(0,-14),p(52,-12),p(45,10),p(0,17),ALLOY,STEEL)
	quad(p(0,-11),p(48,-9),p(43,8),p(0,14),SHADE,INK)
	quad(p(0,-9),p(47,-7),p(44,1),p(0,4),DARK[0],COLORS[0])
	quad(p(0,5),p(43,2),p(42,7),p(0,13),DARK[0],INK)
	quad(p(0,13),p(46,8),p(45,10),p(0,16),Color("fbe5ff"),COLORS[0])
	for i in 3:
		var x = 16+i*8
		quad(p(x,-9),p(x+4,-9),p(x+8,2),p(x+4,2),INK,DARK[0])
		quad(p(x,7),p(x+4,7),p(x+3,9),p(x,10),GOLD,SHADE)
	quad(p(39,-20),p(59,-9),p(49,9),p(36,7),INK,INK)
	quad(p(41,-16),p(56,-8),p(48,6),p(39,5),ALLOY,SHADE)
	mold.triangle(p(43,-11),p(54,-7),p(46,4),GOLD,Color("ad5331"),INK)
	rivet(46,-5)

func shield():
	# A flared, horned anvil. Alternating facets frame the turret wells.
	quad(p(0,-43),p(66,-28),p(48,12),p(0,27),INK,INK)
	quad(p(8,-40),p(62,-26),p(47,10),p(0,23),ALLOY,INK)
	quad(p(0,-32),p(53,-26),p(47,7),p(0,21),STEEL,SHADE)
	quad(p(2,-38),p(61,-26),p(52,-13),p(15,-20),DARK[1],COLORS[1])
	quad(p(4,-38),p(58,-26),p(56,-24),p(6,-33),Color("defff8"),DARK[1])
	mold.triangle(p(62,-26),p(42,20),p(20,8),DARK[1],INK,INK)
	quad(p(22,23),p(53,-6),p(51,3),p(28,30),INK,INK)
	quad(p(22,20),p(51,-6),p(46,4),p(26,26),DARK[1],COLORS[1])
	for j in 3:
		var x = 31+j*6
		quad(p(x,-31),p(x+3,-30),p(x+1,-24),p(x-3,-24),DARK[1],INK)
	rivet(52,-20)
	rivet(19,-28)

static func plate(kind,side_x):
	var key = Vector2i(kind,side_x)
	if not pieces.has(key):
		var build = new()
		build.side = side_x
		match kind:
			0,1: build.girder(kind)
			2: build.hammer()
			3: build.shield()
		pieces[key] = build.mold.mesh()
	return pieces[key]
