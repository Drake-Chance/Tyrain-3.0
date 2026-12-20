extends RefCounted

# Weapons recovered from Overrun squadrons use conventional ammunition.
# Each extra effect is credited to the hardpoint that fired it.
const NAMES = ["Sentry","Backdraft","Stormglass"]
const SLOTS = [8,1,0]
const MODELS = [1,1,3]
const TINT = [Color("62daff"),Color("ff7958"),Color("eb89ff")]
const EFFECTS = ["Wing command blocks shots for 3s","Every other salvo fires blast rockets","Every third volley forks into 3 arcs"]
var screens = [0.0,0.0]

static func valid(item):
	if not item.has("signature"):
		return true
	var id = item.signature
	if typeof(id) not in [TYPE_FLOAT,TYPE_INT] or int(id)!=id or int(id) not in range(3):
		return false
	item.signature = int(id)
	return item.slot==SLOTS[int(id)] and item.model==MODELS[int(id)] and item.tier==3 and not item.has("living") and not item.has("relic")

static func weapon(gear,id,rank):
	var part = gear.roll(SLOTS[id],3,MODELS[id])
	part.signature = id
	part.locked = true
	part.level = mini(10,rank+5)
	return part

static func fitted(part,id):
	return part and part.get("signature",-1)==id

static func emblem(c,item,center,span):
	if not item.has("signature"):
		return
	var hue = TINT[item.signature]
	for side in [-1,1]:
		var a = center+Vector2(side*.24,.36)*span
		var b = center+Vector2(side*.45,.09)*span
		var d = center+Vector2(side*.37,-.29)*span
		for segment in [[a,b],[b,d]]:
			c.draw_line(segment[0],segment[1],c.INK,maxf(2.0,span*.106),true)
			c.draw_line(segment[0],segment[1],hue,maxf(1.1,span*.045),true)
		c.draw_circle(d,maxf(1,span*.061),c.ICE)

func reset():
	screens.fill(0.0)

func tick(game,dt):
	for i in 2:
		if not fitted(game.gear.supports[i],0):
			screens[i] = 0
		elif screens[i]>0:
			screens[i] -= dt

func block(game,bullet):
	for i in 2:
		if screens[i]>0 and bullet.pos.distance_squared_to(game.support.position[i])<122*122:
			game.burst(bullet.pos,TINT[0],4)
			game.shots.erase(bullet)
			game.defense.clear_rounds("Sentry")
			return true
	return false

func draw(game):
	for i in 2:
		if screens[i]<=0:
			continue
		var p = game.support.position[i]
		var hue = TINT[0]
		game.draw_circle(p,122,Color(hue,.08))
		game.ring(p.x,p.y,122,Color(hue,.52),2)
		game.draw_arc(p,122,-PI/2,-PI/2+TAU*screens[i]/3.0,48,hue,4,true)

static func split(game):
	if not fitted(game.gear.equipped[0],2) or game.arsenal.volley%3!=0:
		return
	for side in [-1,1]:
		game.shoot(game.muzzle(side*25,-20),Vector2.UP.rotated(side*.29)*959,game.stats[0]*1.4,false,false,"arc")
		game.shots.back().jumps = 1+game.gear.rank(game.gear.equipped[0])
