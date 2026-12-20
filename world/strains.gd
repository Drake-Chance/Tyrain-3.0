extends RefCounted

# A strain belongs to an individual living part. Each pair is a flat change
# to two named ship totals, applied before the safety limits in Biology.
const NATIVE = 0
const FERAL = 1
const TIDAL = 2
const NAMES = ["Native","Feral","Tidal"]
const TINT = [Color("b4f65f"),Color("ff6a66"),Color("53e7ff")]
const FINISH = [Color.WHITE,Color(1.52,.65,.59),Color(.54,1.14,1.59)]
const LABELS = ["damage","missile","crit","fire rate","shield","hull","speed","range"]
const NEED = 3
const COST = 1
const EFFECT = [
	"Original stats and Brood abilities.",
	"Dash launches seven guided larvae.",
	"Charged fire blocks one shot per cell."
]
const CHANGES = [
	[],
	[[0,5,5,-22],[1,15,4,-19],[2,14,5,-23],[3,23,4,-17],[0,5,4,-24],
	 [3,21,5,-36],[6,91,4,-26],[2,13,7,-82],[1,12,5,-20],[0,4,6,-45]],
	[[4,26,0,-3],[5,35,1,-9],[4,29,2,-9],[4,38,3,-16],[4,45,6,-55],
	 [5,55,3,-16],[5,39,6,-46],[7,105,3,-12],[4,26,1,-7],[5,33,0,-2]]
]
var feral = 0
var tidal = 0
var shells = []
var flash = 0.0

static func id(item):
	return item.get("strain",NATIVE) if item else NATIVE

static func valid(item):
	if not item.has("strain"):
		return true
	var value = item.strain
	if not item.get("living",false) or typeof(value) not in [TYPE_INT,TYPE_FLOAT] or value!=int(value) or int(value) not in [FERAL,TIDAL]:
		return false
	item.strain = int(value)
	return true

static func change(item,strain):
	if strain==NATIVE:
		item.erase("strain")
	else:
		item.strain = strain

static func color(item):
	return TINT[id(item)]

static func count(parts,n):
	var total = 0
	for item in parts:
		if item and item.get("living",false) and id(item)==n:
			total += 1
	return total

static func modify(item,stats):
	var n = id(item)
	if n:
		var data = CHANGES[n][item.slot]
		stats[data[0]] += data[1]
		stats[data[2]] += data[3]

static func describe(slot,n):
	if not n:
		return "No stat changes"
	var v = CHANGES[n][slot]
	return "+%d%s %s   /   −%d%s %s"%[v[1],"%" if v[0] in [2,3] else "",LABELS[v[0]],-v[3],"%" if v[2] in [2,3] else "",LABELS[v[2]]]

func fit(parts):
	feral = count(parts,FERAL)
	tidal = count(parts,TIDAL)
	if tidal<NEED:
		reset()

func reset():
	shells.clear()
	flash = 0.0

func tick(dt):
	flash = maxf(0,flash-dt)
	for i in range(shells.size()-1,-1,-1):
		shells[i] -= dt
		if shells[i]<=0:
			shells.remove_at(i)

func dash(game):
	if feral<NEED:
		return
	for i in range(-3,4):
		var p = game.muzzle(7*i,-9)
		game.shoot(p,Vector2.UP.rotated(i*.60)*521,game.stats[0]*.69,false,true,"larva",game.Logbook.LIVING)
		game.shots.back().feral = true
	game.sfx("wing",game.pilot.x,1.24)

func charge(game,cells):
	if tidal<NEED:
		return
	# Each cell earns a separate six-second shell. Refresh only the oldest
	# when full, so a single cheap shot cannot extend all three.
	for i in cells:
		if shells.size()==3:
			shells.pop_front()
		shells.append(6.0)
	game.sfx("reform",game.pilot.x)

func intercept(game,b):
	if not shells or b.pos.distance_squared_to(game.pilot)>65*65:
		return false
	shells.pop_front()
	game.shots.erase(b)
	game.defense.clear_rounds("Tidal shells")
	flash = .21
	game.burst(b.pos,TINT[TIDAL],7)
	game.sfx("shield",b.pos.x)
	return true

func draw(c):
	if flash>0 and not c.options.values.low_flash:
		c.ring(c.pilot.x,c.pilot.y,65,Color(TINT[TIDAL],flash*3),5)
	if not shells:
		return
	c.ring(c.pilot.x,c.pilot.y,65,Color(TINT[TIDAL],.56),1.7)
	for i in shells.size():
		var a = -PI*.5+(i-(shells.size()-1)*.5)*.37
		var p = c.pilot+Vector2.from_angle(a)*65
		c.draw_circle(p,9,c.INK)
		c.draw_arc(p,7,-PI*.5,TAU*shells[i]/6-PI*.5,22,TINT[TIDAL],3,true)
		c.draw_circle(p,3,c.ICE)

# The curved spines and lobes use the same control points in the mount
# sprites, icons and the raised 3D shells. Distances are in part widths.
static func contour(n,t):
	if n==FERAL:
		return Vector3(.30+.43*t-.046*sin(t*PI),.19-.62*t,.184*pow(1-t,.73))
	return Vector3(.32+.28*sin(t*1.79),-.16+.64*t,.172*sin(PI*(.16+.84*t)))

static func fin(c,item,p,size):
	var n = id(item)
	var tint = TINT[n]
	for side in [-1,1]:
		var arm = PackedVector2Array()
		var vein = PackedVector2Array()
		for i in 9:
			var q = contour(n,i*.125)
			var point = p+Vector2(q.x*side,q.y)*size
			var offset = Vector2(q.z*size.x,0)
			arm.insert(0,point+offset)
			if i!=8:
				arm.append(point-offset)
			vein.append(point)
		c.draw_colored_polygon(arm,tint.darkened(.38))
		arm.append(arm[0])
		c.draw_polyline(arm,c.INK,maxf(1.2,size.x*.09),true)
		c.draw_polyline(arm,tint,maxf(.8,size.x*.036),true)
		c.draw_polyline(vein,tint.lightened(.28),maxf(.8,size.x*.035),true)
		if n==TIDAL:
			c.draw_circle(vein[4],maxf(.8,size.x*.083),c.ICE)
