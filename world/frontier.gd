extends RefCounted

const Textures = preload("res://world/textures.gd")
const Challenge = preload("res://world/difficulty.gd")
const Routes = preload("res://routes.gd")
const Terrain = preload("res://world/field.gd")
const MAPS = ["res://assets/frontier/iona.png","res://assets/frontier/rail.png","res://assets/frontier/nacre.png","res://assets/frontier/yard.png"]
const FLEET = "res://assets/frontier/armada.png"
const OBJECTS = "res://assets/frontier/sites.png"
const ARMADA = [
	[Rect2(3,2,620,569),Vector2(314,274),245,Color("41ddff")],
	[Rect2(630,1,621,565),Vector2(941,276),255,Color("ff922c")],
	[Rect2(2,584,620,625),Vector2(312,847),268,Color("6aff8d")],
	[Rect2(629,577,622,649),Vector2(943,849),277,Color("ff3721")]
]
const BASE = [0,1,1,2]
const NAMES = ["Iona","Red Mesa","Nacre","The Boneyard"]
const BOSSES = ["Whitecap","Iron Marshal","Orchid","Sundown"]
const LIGHTS = [Color("72eaff"),Color("ffa453"),Color("dc8dff"),Color("ff6258")]
const TITLES = ["Below the shelf","The midnight train","Echo garden","The last drydock"]
const ORDERS = ["Break the ice mines","Destroy the freight cars","Destroy the bloom pods","Disable the coils"]
const BRIEF = [
	["A distress call is rising through the ice.","Each mine holds a piece of its source.","Crack them before they thaw."],
	["The last ore train is moving at night.","Follow the rails across the canyon.","Break the striped cars to stop delivery."],
	["The island is transmitting our call back.","The flowers open when you leave them","alive. Fire before they release spores."],
	["The yard is rebuilding the old fleet.","Shoot out its power coils before they","charge the flagship’s main battery."]
]
const LEGS = [
	["Polar approach","Drift ice","Landing strip","The fault","Research base","Open water"],
	["Depot west","Freight line","Crosswind","The junction","Sandstorm","Armored column"],
	["First echo","Spore cloud","The spiral","Pollination","Night garden","Last bloom"],
	["Lunar approach","Crane field","Wreckage","The breach","Salvage run","Reactivation"]
]
const WAVES = [
	["VWLDRX","LVWHDD","DHSLVA","RXHDWH","WVLSRD","HSLXHW"],
	["DHXLVD","SLRXHH","HRWLSA","WDXDLV","DDHVXS","XSDRLH"],
	["SLRWHL","DWVLRH","XVHLDA","RHSLVW","WHSHLD","DWHXRS"],
	["HSXDVW","XSDHLS","WXSDHA","SWHXLH","HSLSDX","SLXHDS"]
]
const INTERVAL = [4.15,4.35,4.45,4.65]
const GOAL = [12,8,14,7]
const PAYOUT = [1,0,3,2]
const TYPES = ["ice","freight","bloom","coil","engine"]
const SCALE = [111,163,115,127,163]
const TARGET_HP = [72,198,111,175,441]
const RADII = [34,32,36,46,33]
const PADS = [
	[Vector2(675,1180),Vector2(522,1180),Vector2(99,1168),Vector2(624,898),Vector2(94,631),Vector2(655,404),Vector2(189,197)],
	[Vector2(185,1547),Vector2(790,1512),Vector2(248,1236),Vector2(744,1100),Vector2(683,805),Vector2(306,566),Vector2(619,477),Vector2(161,166)],
	[Vector2(474,1250),Vector2(772,1042),Vector2(180,462),Vector2(474,358)],
	[Vector2(85,1043),Vector2(864,1054),Vector2(474,715),Vector2(85,470),Vector2(866,566)]
]

var pending = -1
var active = -1
var score = 0
var earned = false

static func record(world):
	return "frontier-"+str(world)

static func won(gear,world):
	for level in 4:
		if gear.records.get(Challenge.record(record(world),level),{}).get("wins",0)>0:
			return true
	return false

static func unlocked(gear,world):
	match world:
		0: return true
		1,2: return won(gear,0)
		3: return won(gear,1) or won(gear,2)
	return false

static func next(gear):
	for i in 4:
		if unlocked(gear,i) and not won(gear,i):
			return i
	return 3

func begin(game):
	active = pending if not game.drill.active and unlocked(game.gear,pending) else -1
	pending = -1
	score = 0
	earned = false
	if active>=0:
		game.sector = BASE[active]
		game.pending_story = false
		game.pending_secret = false

func setup(game):
	if active<0:
		return
	var field = game.field
	field.planes.clear()
	field.targets.clear()
	# Two long descents. The railway travels continuously beneath the train.
	for leg in (7 if active==1 else 6):
		if active!=1 and leg in [2,5]:
			continue
		var flip = leg%2==1
		var speed = Terrain.HEIGHT/(INTERVAL[active]*6)
		var y = -Terrain.HEIGHT*(leg+1)+(975 if active==1 else 610)
		var plane = {"flip":flip,"first":leg==0 or (leg==3 and active!=1),"last":leg in [1,4] and active!=1,
			"speed":speed,"base":y,"y":y,"sites":[],"planet":active}
		for j in PADS[active].size():
			var pos = PADS[active][j]/Terrain.MAP*Vector2(1440,Terrain.HEIGHT)
			if flip:
				pos.x = 1440-pos.x
			var kind = ["gun","cache","fuel","gun","fuel"][(j+leg*2)%5]
			if active==3 and j in [0,2,4]:
				kind = "coil"
			if active==1 and (leg==6 or (j+leg)%2==0):
				continue
			if kind=="coil":
				field.add_site(plane,pos,"gun")
				var target = plane.sites.back()
				target.kind = "coil"
				target.hp = roundi(TARGET_HP[3]*Challenge.HULL[game.difficulty])
				target.max = target.hp
				target.radius = RADII[3]
				target.objective = true
			else:
				field.add_site(plane,pos,kind)
		field.planes.append(plane)
	if active==1:
		field.planes.back().last = true
	field.position_planes(0)
	field.radio(ORDERS[active]+"    /    Bonus chip at "+str(GOAL[active]))

func count(game):
	if active<0:
		return
	score += 1
	if score==GOAL[active]:
		var chip = PAYOUT[active]
		game.bank_chip(chip)
		earned = true
		game.score += 6500
		game.gear.scrap += 150
		game.field.radio("Bonus secured    /    "+game.gear.builds.NAMES[chip]+" chip    +150 scrap")
		game.sfx("secret")
		game.persist()

func formation(game):
	var w = game.wave-1
	var b = game.beat
	var x = [288,1015,543,1155,765,302][(b+w*2)%6]
	if active==0 and b in [1,3,5]:
		var mine = game.spawn_enemy("ice",x)
		mine.cd = 4.0
	elif active==1 and b==1 and w in [0,1,3,5]:
		game.field.radio("Armored train   /   Break the striped cars")
		game.spawn_enemy("engine",720)
		for j in 3:
			game.spawn_enemy("freight",720,-(j+1)*154)
	elif active==2 and b in [0,2,4]:
		var bloom = game.spawn_enemy("bloom",x)
		bloom.cd = 3.7
	if b==4 and w!=2:
		game.fleet.encounter(game)

func move(game,e,dt):
	match e.kind:
		"ice":
			e.pos.y += dt*148
			e.pos.x = e.x+sin(e.age*1.45)*143
			e.tilt += dt*.74
			if e.cd<=0:
				game.fan(e,9,e.age,218,TAU/9.0,10)
				game.sfx("blast")
				game.explode(e.pos,87)
				game.enemies.erase(e)
				return
		"freight","engine":
			e.pos.y += dt*155
			if e.kind=="engine" and e.pos.y>80 and e.pos.y<570 and e.cd<=0:
				game.fan(e,4,Vector2.DOWN.angle_to(e.pos.direction_to(game.pilot)),267,.24,13)
				e.cd = 1.3
		"bloom":
			e.pos.y += dt*(136 if e.pos.y<180 or e.age>6.5 else 38)
			e.pos.x = e.x+sin(e.age*1.21)*116
			e.tilt = e.age*(.45 if e.cd>1 else 2)
			if e.cd<=0:
				game.fan(e,12,e.age,166,TAU/12.0,9)
				e.cd = 2.9
				game.sfx("arc")

static func trains(e):
	return e.kind=="engine" or e.kind=="freight"

static func hit_train(e,point,padding):
	# A train car is three times as long as it is wide.
	var delta = point-e.pos
	delta.y -= clampf(delta.y,-46,46)
	return delta.length_squared() < (e.radius+padding)*(e.radius+padding)

static func armored(e):
	return e.kind=="engine" and fmod(e.age,3.5)<1.91

static func blocked(e,shot):
	return armored(e) and shot.v.y<0 and absf(shot.v.x)<-shot.v.y*.52 and shot.pos.y>e.pos.y

func boss_attack(game,e):
	var t = e.cycle
	var rage = e.hp<e.max*.5
	var aim = Vector2.DOWN.angle_to(e.pos.direction_to(game.pilot))
	var speed = 294 if rage else 252
	e.cycle += 1
	e.cd = .98 if rage else 1.32
	match active:
		0:
			if t%4==3:
				for i in [-1,1]:
					game.warning_beam(e,clampf(game.pilot.x+i*106,38,1402))
				e.cd = 1.94
			else:
				for side in [-1,1]:
					var origin = e.pos+Vector2(side*55,95)
					for i in range(-2,3):
						game.shoot(origin,Vector2.DOWN.rotated(aim+side*.29+i*.104)*speed,12,true,false,"shard")
		1:
			for d in [-1,1]:
				for j in 3:
					var origin = e.pos+Vector2(60*d+j*10-10,80)
					var ray = Vector2.DOWN.rotated(aim+d*(.09+j*.32))
					game.shoot(origin,ray*(speed+j*20),14,true,false,"seeker" if t%3==1 and j==2 else "torpedo")
			game.sfx("rocket")
		2:
			var count = 21 if rage else 16
			game.fan(e,count,t*.28,speed*.70,TAU/count,11)
			if t%3==1:
				game.spawn_enemy("bloom",390 if t%2 else 1050)
		3:
			if t%5==2:
				var width = 1 if earned else 2 if score>=3 else 3
				for i in range(-width,width+1):
					var x = game.pilot.x+i*179
					if x>30 and x<1410:
						game.warning_beam(e,x)
				e.cd = 1.85
			else:
				game.fan(e,9 if not rage else 11,aim,speed+40,.134,13)
				game.fan(e,17,t*.29,speed*.69,TAU/17,10)

func weather(game):
	if game.options.values.reduced_motion:
		return
	var t = game.elapsed
	var tint = LIGHTS[active]
	for i in 58:
		var origin = Vector2(fposmod(i*1247.81,1520),fposmod(i*137.76,990))
		var speed = .67+.1*(i%9)
		var v = [Vector2(84,145),Vector2(-435,108),Vector2(22,66),Vector2(38,184)][active]*speed
		var p = origin+t*v
		p.x += 17*sin(t*1.43+i*27)
		p = Vector2(fposmod(p.x,1520)-40,fposmod(p.y,990)-45)
		if active==2:
			game.halo(p,7+i%5,Color(tint,.42))
		elif active==0:
			game.draw_circle(p,speed*1.8,Color(game.ICE,.36))
		else:
			game.draw_line(p,p-v*(.25 if active==1 else .05),Color(tint,.12),speed*1.7,true)

static func sprite(game,id,p,angle,size):
	var src = Rect2((id%3)*512+3,(id/3)*512+3,506,506)
	var r = Rect2(-size*.5,-size*.5,size,size)
	game.draw_set_transform(p+Vector2(7,11),angle)
	game.draw_texture_rect_region(Textures.fetch(OBJECTS),r,src,Color("020410ad"))
	game.draw_set_transform(p,angle)
	game.draw_texture_rect_region(Textures.fetch(OBJECTS),r,src)
	game.draw_set_transform(Vector2.ZERO)

static func art(game,e):
	var id = TYPES.find(e.kind)
	var p = e.pos
	sprite(game,id,p,e.get("tilt",0),SCALE[id])
	if e.flash>0 and not game.options.values.low_flash:
		game.halo(p,58,Color(game.ICE,.6))
	var c = Color("ffdc71")
	if e.kind in ["ice","bloom"] and e.cd<1.1:
		game.ring(p.x,p.y,50+e.cd*20,game.RED,2)
		game.halo(p,47,Color(game.ORANGE,.7))
	if armored(e):
		var nose = p+Vector2(0,47)
		var shield = Color("61dfff")
		game.draw_arc(nose,51,.56,PI-.56,28,Color(shield,.34),9,true)
		game.draw_arc(nose,51,.56,PI-.56,28,shield,2.5,true)
		game.halo(nose+Vector2(0,48),46,Color(shield,.6))
	if e.kind!="engine":
		for side in [-1,1]:
			var x = p.x+side*45
			game.line(x,p.y-13,x,p.y+13,c,3)
			game.line(x,p.y-13,x-side*6,p.y-18,c,3)
			game.line(x,p.y+13,x-side*6,p.y+18,c,3)
	if e.hp<e.max:
		var h = -83 if trains(e) else 50
		game.meter(p.x-33,p.y+h,66,float(e.hp)/e.max,c,4)
