extends RefCounted

# A shipping tag or the locker manifest gives away the lift on Cinder Maru.
# Both clues point at the same optional hold, even for existing warrants.
const ZONE = 7
const LIFT = Vector2(554,480)
const START = Vector2(-1600,0)
const EXIT = Vector2(-1820,0)
const CENTER = Vector2(1190,0)
const CACHE = [Vector2(-25,-760),Vector2(-25,760)]
const PAIR = ["Hammer","Anvil"]
const LIFT_ID = "2/lift"
const RECORDING = "7/recorder"
const SAFE = "2/cache/2"
const WITNESS = "2/witness"
const NORTH = "7/cache/1"
const SOUTH = "7/cache/2"

# Both galleries teach the existing three-chip threshold. Keep their rolls
# fixed so hovering a route never spends RNG or promises different gear.
static func crate(gear,key):
	var north = key==NORTH
	var stats = {"5":14,"6":18} if north else {"2":3,"3":6}
	var item = {"tier":2,"chip":2,"xp":0,"mods":stats,"level":maxi(4,gear.arcade.parts_level()),
		"slot":4 if north else 0,"model":1 if north else 3,"base":53 if north else 12}
	return gear.Salvage.prepare(gear,item,gear.Salvage.LOCKER)

static func id(i):
	return "7/press/%d"%i

static func available(state):
	return state.taken.has(WITNESS) or state.taken.has(SAFE) or state.seen(ZONE)

static func won(state):
	return state.taken.has(id(0)) and state.taken.has(id(1))

# Three parallel routes meet in the same open chamber. Keep the center
# of each doorway on the navigation graph for clicks and stick steering.
static func layout(map):
	for i in 15:
		map.paths.add_point(i,Vector2(i%5-2,i/5-1)*map.ROOM)
	for i in 15:
		var p = map.paths.get_point_position(i)
		var col = i%5
		if i>=5:
			if col==0 or col>=3:
				map.paths.connect_points(i,i-5)
			if not col:
				for dx in [-400,150]:
					map.walls.append(Rect2(p+Vector2(dx,-342),Vector2(250,44)))
			elif col<3:
				map.walls.append(Rect2(p+Vector2(-400,-342),Vector2(800,44)))
		if col:
			map.paths.connect_points(i,i-1)
			if col<4:
				for dy in [-320,138]:
					map.walls.append(Rect2(p+Vector2(-424,dy),Vector2(48,182)))
