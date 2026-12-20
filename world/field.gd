extends RefCounted

# Positions are relative to the source paintings. Objects and their wrecks travel on
# the same plane as the terrain, independently of camera sway and formation timing.
const HEIGHT = 2560.0
const SPEED = 112.0
const MAP = Vector2(941,1672)
const SITES = [
	[Vector2(714,1382),Vector2(141,753),Vector2(708,312)],
	[Vector2(773,1049),Vector2(412,823),Vector2(134,354)],
	[Vector2(753,1241),Vector2(147,784),Vector2(778,329)]
]
const NAMES = ["Ghost Current","Magma Siphon","Blackout"]
const TARGET = ["relay","fuel","gun"]
const ORDERS = ["Destroy 4 listening posts","Ignite 5 fuel depots","Silence 6 gun batteries"]
const QUOTA = [4,5,6]
const PAYOUT = [0,3,4]
const PATROLS = ["VLDWRXVLDHRWDXAL","DSXWHDVLHRVHDHAS","XHVRWDLXSWDXRHAS"]
const RAID_TIME = 78.0
const INTERVAL = 4.5
const AMBER = Color("ffca58")
const KEYS = ["cache","gun","relay","fuel"]

var dread = preload("res://world/dreadnought.gd").new()
var battery = preload("res://world/batteries.gd").new()
var convoy = preload("res://world/convoy.gd").new()
var sector = 0
var covert = false
var clock = 0.0
var planes = []
var targets = []
var broken = 0
var progress = 0
var discovered = false
var cleared = false
var notice = ""
var alert = 0.0

func begin(zone, secret):
	convoy.reset()
	battery.reset()
	sector = zone
	covert = secret
	clock = 0
	broken = 0
	progress = 0
	discovered = false
	cleared = false
	alert = 0
	notice = ""
	targets.clear()
	planes.clear()
	if covert:
		for index in 3:
			add_plane(0,index)
	else:
		for start in [6,98]:
			for index in 2:
				add_plane(start,index)
	position_planes(0)

func add_plane(start,index):
	var flip = (index+int(start>90))%2==1
	var plane = {"flip":flip,"first":index==0,"last":index==(2 if covert else 1),"base":-start*SPEED-(index+1)*HEIGHT,"y":0.0,"sites":[]}
	for n in 3:
		var pos = SITES[sector][n]/MAP*Vector2(1440,HEIGHT)
		if flip:
			pos.x = 1440-pos.x
		var kind = ["cache","relay","gun"][n] if index==0 else ["gun","fuel","cache"][n]
		if start>90:
			kind = ["fuel","gun","relay"][n] if index==0 else ["cache","gun","fuel"][n]
		if covert:
			kind = TARGET[sector] if n!=index else ["gun","cache","fuel"][sector]
		if kind=="fuel" and not (covert and sector==1):
			for j in [-1,1]:
				add_site(plane,pos+Vector2(39*j,j*6),kind)
		else:
			add_site(plane,pos,kind)
	planes.append(plane)

func add_site(plane,pos,kind):
	var hp = {"relay":105,"fuel":40,"cache":52,"gun":115}[kind]+sector*10
	plane.sites.append({"kind":kind,"local":pos,"pos":Vector2.ZERO,"max":hp,"hp":hp,
		"objective":covert and kind==TARGET[sector],"age":0.0,"flash":0.0,
		"cd":1.5,"radius":29 if kind=="fuel" else 40,"aim":0.0})

# Unlike the fixed sector timeline, the start of an operation depends on how
# quickly its escort wave is cleared. The ground follows that actual start.
func operation_landscape(start,phase):
	var speed = 88.0
	var terrain = {"flip":phase==1,"first":true,"last":true,"speed":speed,
		"base":-(start-.9)*speed-HEIGHT,"y":-HEIGHT,"sites":[],"campaign":true}
	planes.append(terrain)

func position_planes(elapsed):
	clock = elapsed
	targets.clear()
	for plane in planes:
		plane.y = plane.base+elapsed*plane.get("speed",SPEED)
		if plane.get("campaign",false):
			# Ease into a low pass over the landmark, then accelerate away.
			# Progress is monotone, so scenery never moves backward.
			var fraction = clampf((plane.y+HEIGHT)/(HEIGHT+900.0),0,1)
			plane.y += 178*sin(TAU*fraction)
		if plane.y>1000 or plane.y+HEIGHT<0:
			continue
		for target in plane.sites:
			if target.has("convoy") and not convoy.locate(target,plane,elapsed):
				target.pos = Vector2(-1000,-1000)
				continue
			target.pos = target.local+Vector2(0,plane.y)
			if target.hp>0 and target.pos.y>=86 and target.pos.y<879 and target.pos.x>=0 and target.pos.x<=1440:
				targets.append(target)

func radio(text):
	notice = text
	alert = 3.8

func tick(game,dt):
	position_planes(game.leg_time if game.gauntlet.active else game.elapsed)
	if game.siege.active>=0:
		targets = targets.filter(func(target): return not game.siege.covers(target.pos))
	alert -= dt
	battery.tick(game,dt)
	for target in targets:
		target.flash -= dt
		if target.age==0 and not covert and target.kind=="relay" and not game.gear.maps[sector]:
			radio("Encrypted signal    /    Fire on the gold dish")
		target.age += dt
		if target.has("convoy"):
			convoy.tick(game,target,dt)
			continue
		if target.kind!="gun" or target.pos.y>=620:
			continue
		if game.standard_sector() and (game.difficulty>0 or game.command.rank):
			battery.track(game,target,dt)
			continue
		target.cd -= dt
		if target.cd>.42:
			target.aim = Vector2.DOWN.angle_to(target.pos.direction_to(game.pilot))
		if target.cd<=0:
			game.fan(target,3,target.aim,233,.28,10)
			target.cd = 2.1
	dread.tick(game,dt)

func hit(game,shot):
	# Guided weapons stay on air targets. Direct fire can strafe structures.
	if shot.guided:
		return
	for target in targets:
		if target.hp>0 and shot.pos.distance_squared_to(target.pos)<pow(target.radius+5,2):
			game.shots.erase(shot)
			game.burst(shot.pos,AMBER,5)
			if shot.get("crit",false):
				game.relics.critical(game)
				game.biology.critical(game)
			strike(game,target,shot.damage,shot.get("channel",game.Logbook.GUN))
			game.arsenal.impact(game,shot,target)
			return

func strike(game,target,damage,channel=0):
	if target.hp<=0 or (target.has("freighter") and not dread.exposed(target.freighter)):
		return
	game.recorder.hit(target,damage,channel)
	target.hp -= damage
	target.flash = .07
	if target.hp>0:
		return
	if target.kind=="gun":
		battery.silence(game,target)
	broken += 1
	game.gear.scrap += 10
	game.score += 500
	game.explode(target.pos,target.radius*2.2,target,true)
	game.sfx("detonate" if target.kind=="fuel" else "blast",target.pos.x,.91)
	if target.has("freighter"):
		dread.down(game,target)
	elif target.has("convoy"):
		convoy.down(game,target)
	elif target.kind=="coil":
		game.frontier.count(game)
	elif target.objective and covert:
		progress += 1
		if progress>=QUOTA[sector] and not cleared:
			cleared = true
			radio("Targets down    /    Survive to extraction")
			game.sfx("up")
		if progress==6 and not game.gear.vaults[sector]:
			game.vault.reveal(game,target.pos)
	if target.kind=="cache":
		game.drops.append({"pos":target.pos,"item":game.field_part(2 if covert else 1)})
	elif target.kind=="relay" and not covert:
		if not game.gear.maps[sector]:
			game.gear.maps[sector] = true
			discovered = true
			game.sfx("secret")
			radio("Secret mission unlocked    /    "+NAMES[sector])
		else:
			game.drops.append({"pos":target.pos,"power":"boost"})
	elif target.kind=="fuel":
		# One tank can ignite its partner and catch passing aircraft.
		for nearby in targets.duplicate():
			if nearby.hp>0 and nearby.pos.distance_to(target.pos)<180:
				strike(game,nearby,110,game.Logbook.SURFACE)
		for ship in game.enemies.duplicate():
			if ship.pos.distance_to(target.pos)<210:
				game.strike(ship,85,game.Logbook.SURFACE)
	elif target.kind=="gun":
		game.drops.append({"pos":target.pos,"power":"repair"})
	game.persist()
