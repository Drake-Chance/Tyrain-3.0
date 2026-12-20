extends RefCounted

# Flight cores are permanent trophies. A ship routes power through one
# at a time. Its cost is always included in previews and saved ship totals.
const NAMES = ["Rebound","Redline","Battery","Tandem","Prism arc","Chrysalis"]
const NOTES = [
	["Pulse restores 40 shield and releases","an eight-shot counterattack.","−20% gun fire rate"],
	["Dash fires two piercing rail shots.","Recharges 25% faster.","−30 shield capacity"],
	["Launch missiles 60% more often.","The volley keeps its normal payload.","−28% gun fire rate"],
	["Wing and rear weapons fire 55% faster.","Wing commands recharge 30% faster.","−8 main gun damage"],
	["Every fourth main volley splits into","three lightning arcs.","−35% missile damage"],
	["Every fifth volley hatches two larvae.","Each living part adds 12% larva damage.","−48 hull"]
]

static func valid(id,owned):
	return typeof(id) in [TYPE_INT,TYPE_FLOAT] and id==int(id) and (id==-1 or (id>=0 and id<NAMES.size() and owned[int(id)]))

static func apply(stats,id):
	match id:
		0: stats[3] -= 20
		1: stats[4] -= 30
		2: stats[3] -= 28
		3: stats[0] -= 8
		4: stats[1] = roundi(stats[1]*.65)
		5: stats[5] -= 48

static func pulse(game):
	if game.gear.core!=0 or game.fleet.ending:
		return
	game.restore_shield("Rebound core",minf(game.stats[4],game.shield+40))
	for i in 8:
		game.shoot(game.pilot,Vector2.UP.rotated(TAU*i/8)*693,game.stats[0]*2,false,false,"arc",game.Logbook.CORE)
		game.shots.back().jumps = 1
	game.popup(game.pilot,"REBOUND",game.AQUA)

static func dash(game):
	if game.gear.core!=1:
		return
	for side in [-1,1]:
		game.arsenal.rail(game,game.muzzle(side*26,-9,2),game.stats[0]*1.7,game.Logbook.CORE)
	game.sfx("rail")

static func volley(game):
	if game.gear.core==4 and game.arsenal.volley%4==0:
		for i in [-1,0,1]:
			game.shoot(game.muzzle(i*24,-18),Vector2.UP.rotated(i*.22)*954,game.stats[0]*.96,false,false,"arc",game.Logbook.CORE)
			game.shots.back().jumps = 2
		game.sfx("arc")
	if game.gear.core==5 and game.arsenal.volley%5==0:
		var brood = game.biology.active[3]
		game.biology.hatch(game,game.pilot,2,game.stats[0]*(1+.12*brood),game.Logbook.CORE)
