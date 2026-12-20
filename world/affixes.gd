extends RefCounted

# Epic field drops and three fixed vault specimens carry these traits. Keep counters here so
# switching to a second copy cannot renew the single-use rescue.
enum { LUNGE, ANCHOR, SLIPSTREAM, WILDFIRE, SALVO, SCAVENGER, REPRIEVE, CULL }
const CROWN = [LUNGE,SALVO,CULL,ANCHOR,REPRIEVE,WILDFIRE,SLIPSTREAM,SCAVENGER,SALVO,CULL]
const SPECIMENS = ["Tideglass","Caldera","Afterimage"]
const SLOTS = [2,1,6]
const TRAITS = [SLIPSTREAM,SALVO,REPRIEVE]
const NAMES = ["Lunge","Anchor","Slipstream","Wildfire","Salvo","Scavenger","Reprieve","Cull"]
const COLORS = [Color("ff715c"),Color("62e5ff"),Color("88efad"),Color("ffae49"),Color("f585e8"),Color("7cffdf"),Color("ffdc88"),Color("b294ff")]
const PATHS = [
	[[-3,4],[0,-4],[3,4],[0,1],[-3,4]],
	[[-4,0],[0,4],[4,0],[0,4],[0,-4],[-2,-2],[2,-2]],
	[[-4,3],[1,0],[-4,-3],[0,-3],[4,0],[0,3]],
	[[-4,1],[0,-4],[0,-1],[3,-2],[4,2],[0,4],[-4,1]],
	[[-4,3],[-2,-3],[0,1],[2,-3],[4,3]],
	[[-4,-3],[-4,0],[0,4],[4,0],[4,-3],[0,1],[-4,-3]],
	[[-4,0],[4,0],[0,0],[0,-4],[0,4]],
	[[-3,-4],[3,-4],[-3,4],[3,4],[-3,-4]]
]
var active = [0,0,0,0,0,0,0,0]
var idle = 0.0
var grazes = 0
var kills = 0
var spent = false
var flash = 0.0
var color = Color.WHITE
var near = false

static func valid(item):
	if item.has("crown"):
		var rank = item.crown
		if typeof(rank) not in [TYPE_INT,TYPE_FLOAT] or rank!=int(rank) or int(rank) not in range(7) or item.level<4+int(rank):
			return false
		if not item.get("living",false) or item.has("vault") or item.has("relic") or item.has("signature") or typeof(item.get("affix")) not in [TYPE_INT,TYPE_FLOAT] or item.affix!=CROWN[item.slot]:
			return false
		item.affix = int(item.affix)
		item.crown = int(rank)
		return true
	if item.has("vault"):
		var index = item.vault
		if typeof(index) not in [TYPE_INT,TYPE_FLOAT] or index!=int(index) or int(index) not in range(3):
			return false
		item.vault = int(index)
		if not item.get("living",false) or item.has("relic") or item.has("signature") or item.slot!=SLOTS[item.vault] or typeof(item.get("affix")) not in [TYPE_INT,TYPE_FLOAT] or item.affix!=TRAITS[item.vault]:
			return false
		item.affix = int(item.affix)
		return true
	if not item.has("affix"):
		return true
	var value = item.affix
	if item.tier!=2 or typeof(value) not in [TYPE_INT,TYPE_FLOAT] or value!=int(value) or int(value) not in range(NAMES.size()):
		return false
	item.affix = int(value)
	return true

static func mark(item):
	if item.tier==2 and not item.has("affix"):
		item.affix = randi_range(0,NAMES.size()-1)
	return item

static func grade(item):
	return 1+floori((item.level-1)/3.0)

static func detail(item):
	var n = grade(item)
	match item.affix:
		LUNGE: return "+%d%% gun damage within 260 units."%(35+n*10)
		ANCHOR: return "Hold still 0.7s for +%d%% gun damage."%(25+10*n)
		SLIPSTREAM: return "Graze 4 shots for %.1fs of overdrive."%(1.0+.5*n)
		WILDFIRE: return "Every 5th kill fires %d shards."%(6+n*2)
		SALVO: return "Dash fires %d missiles with a rack."%(n+1)
		SCAVENGER: return "Loot recharges both wings by %d%%."%(10+n*10)
		REPRIEVE: return "At 30%% hull, repair %d once per flight."%(28+12*n)
		CULL: return "+%d%% missiles against foes at 35%% HP or less."%(35+15*n)
	return ""

static func label(item):
	return NAMES[item.affix]+" "+str(grade(item))+"   /   "+detail(item)

static func emblem(c,item,center,size):
	var color = COLORS[item.affix]
	c.draw_circle(center,size+1.6,c.INK)
	c.ring(center.x,center.y,size,color,1.25)
	var points = PackedVector2Array()
	for p in PATHS[item.affix]:
		points.append(center+Vector2(p[0],p[1])*size*.16)
	c.draw_polyline(points,color,maxf(1.3,size*.18),true)

func fit(parts):
	active.fill(0)
	for part in parts:
		if part and part.has("affix"):
			active[part.affix] = maxi(active[part.affix],grade(part))
	if not active[ANCHOR]:
		idle = 0
	if not active[LUNGE]:
		near = false
	if not active[SLIPSTREAM]:
		grazes = 0
	if not active[WILDFIRE]:
		kills = 0

func reset():
	grazes = 0
	spent = false
	flash = 0
	kills = 0
	idle = 0
	near = false

func spark(game,index):
	flash = .42
	color = COLORS[index]
	game.burst(game.pilot,color,5)
	game.popup(game.pilot+Vector2(0,-52),NAMES[index].to_upper(),color)

func tick(game,dt):
	flash -= dt
	if active[ANCHOR]:
		var previous = idle
		idle = idle+dt if game.velocity.length_squared()<18*18 else 0
		if previous<.7 and idle>=.7:
			spark(game,ANCHOR)
	if active[LUNGE]:
		var enemy = game.nearest(game.pilot)
		near = enemy!=null and enemy.pos.distance_squared_to(game.pilot)<=260*260

func damage(game,target,amount,channel):
	if channel==game.Logbook.GUN:
		var factor = 1.0
		if active[LUNGE] and target.pos.distance_squared_to(game.pilot)<=260*260:
			factor += .35+.10*active[LUNGE]
		if active[ANCHOR] and idle>=.7:
			factor += .25+.10*active[ANCHOR]
		return amount*factor
	if channel==game.Logbook.MISSILES and active[CULL] and target.hp<=target.max*.35:
		return amount*(1.35+.15*active[CULL])
	return amount

func dodge(game,shot):
	if shot.has("passed") or game.immune>0:
		return
	var distance = shot.pos-game.pilot
	if distance.length_squared()<=52*52 and distance.dot(shot.v)>0:
		shot.passed = true
		# A pass belongs to the left or right ear relative to the cockpit,
		# even if the ship itself is against an edge of the screen.
		game.sfx("flyby",720+distance.x*11,clampf(shot.v.length()/325.,.8,1.18))
		if not active[SLIPSTREAM]:
			return
		grazes += 1
		if grazes>=4:
			grazes = 0
			game.overdrive = maxf(game.overdrive,1.0+.5*active[SLIPSTREAM])
			spark(game,SLIPSTREAM)

func hit(game):
	grazes = 0
	if active[REPRIEVE] and not spent and game.hull<=game.stats[5]*.30:
		spent = true
		game.restore_hull("Reprieve",minf(game.stats[5],game.hull+28+12*active[REPRIEVE]))
		var jets = game.gear.equipped[6]
		if jets and jets.has("vault"):
			for i in 8:
				var ray = Vector2.from_angle(TAU*i/8)
				game.biology.mine(game,game.pilot+ray*43,ray,grade(jets))
		spark(game,REPRIEVE)

func down(game,e):
	if active[WILDFIRE] and not e.boss:
		kills += 1
		if kills>=5:
			kills = 0
			var count = 6+2*active[WILDFIRE]
			for i in count:
				game.shoot(e.pos,Vector2.from_angle(i*TAU/count)*634,game.stats[0]*.93,false,false,"pellet",game.Logbook.POWERS)
			game.popup(e.pos,"WILDFIRE",COLORS[WILDFIRE])

func dash(game):
	if active[SALVO] and game.gear.equipped[1] and game.nearest(game.pilot):
		var count = active[SALVO]+1
		var caldera = game.gear.equipped[1].has("vault")
		for i in count:
			var angle = (i-(count-1)*.5)*.42
			game.shoot(game.pilot,Vector2.UP.rotated(angle)*780,game.stats[1]*.76,false,true,"bomb" if caldera else "rocket",game.Logbook.MISSILES)
			if caldera:
				game.shots.back().brood = true
		spark(game,SALVO)

func collect(game):
	if not active[SCAVENGER]:
		return
	var gained = false
	for i in 2:
		if game.gear.supports[i] and game.support.charge[i]<1:
			game.support.charge[i] = minf(1,game.support.charge[i]+.1+.1*active[SCAVENGER])
			gained = true
	if gained:
		spark(game,SCAVENGER)

func draw(game):
	var center = game.pilot
	if flash>0:
		var f = flash/.42
		game.ring(center.x,center.y,53+(1-f)*29,Color(color,f*.64),2)
	if active[ANCHOR] and idle>0:
		game.draw_arc(center,59,PI*.17,PI*(.17+.66*minf(1,idle/.7)),30,COLORS[ANCHOR],2.5,true)
	if active[LUNGE] and near:
		for side in [-1,1]:
			var p = center+Vector2(side*42,-35)
			game.draw_line(p,p+Vector2(-side*12,-12),COLORS[LUNGE],3,true)
	if active[SLIPSTREAM]:
		for i in 4:
			var p = center+Vector2(-12+i*8,48)
			game.draw_circle(p,3.8,game.INK)
			game.draw_circle(p,2.7,COLORS[SLIPSTREAM] if i<grazes else game.STEEL)
