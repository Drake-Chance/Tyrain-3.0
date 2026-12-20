extends RefCounted

# One branch per physical level-ten item. Counters live on the ship for the
# entire sortie. A refit can change effects but cannot reset their cooldowns.
const PRICE = 120
const TINT = [Color("ffa356"),Color("62dfff")]
const NAMES = [
	["Rapid fire","Heavy charge"],
	["Cluster","Siege"],
	["First strike","Execution"],
	["Fast charge","Reserve"],
	["Rebound","Shockwave"],
	["Plating","Regrowth"],
	["Afterburn","Phase"],
	["Salvager","Fuel cell"],
	["Echo","Relay"],
	["Crossfire","Tail guard"]
]
const DESCRIPTION = [
	["Fire the main gun 25% faster.","Charged shots deal 50% more damage."],
	["Fire three extra rockets with each salvo.","Deal 45% more missile damage to large targets."],
	["Deal 25% more weapon damage above 70% HP.","Deal 35% more weapon damage below 35% HP."],
	["Fill the charge cells 40% faster.","A pulse restores two charge cells."],
	["Each cell fired restores 8 shield.","Breaking your shield clears nearby rounds."],
	["Reduce damage to the hull by 20%.","Repair 4 hull per second after 5s without a hit."],
	["Dashing grants 0.8s of overdrive.","Dash protection lasts 0.65s instead of 0.35s."],
	["Earn 20 extra scrap per field pickup.","Each field part collected fills a charge cell."],
	["Wing command launches four extra rockets.","Wing command recharges the other wing by 40%."],
	["Fire an extra burst in the opposite direction.","Intercept one round from behind every 2s."]
]
const NOTES = [
	["Best for steady fire and volley effects.","Hold three cells for a single heavy hit."],
	["Each rocket deals 48% missile damage.","Affects elites, stations, carriers and guardians."],
	["The target’s health determines the bonus.","Works with guns, missiles and support fire."],
	["Works with every type of main gun.","A fitted main gun can bank up to three cells."],
	["A full burst restores up to 24 shield.","Clears a radius of 240 around the ship."],
	["Shield absorption stays the same.","Regrowth pauses under corrosion."],
	["Longer overdrive timers take priority.","Use the extra time to cross a wide beam."],
	["Only equipment collected in flight counts.","Requires a fitted main gun."],
	["Each rocket deals 80% wing damage.","Use commands in sequence to shorten both waits."],
	["The extra burst deals 60% rear gun damage.","Covers rounds below the ship within 112 units."]
]
var branch = []
var guard = 0.0
var flash = 0.0
var safe = 0.0
var wave = 0.0

static func valid(item):
	if not item.has("mastery"):
		return true
	var value = item.mastery
	if item.level!=10 or typeof(value) not in [TYPE_INT,TYPE_FLOAT] or int(value)!=value or int(value) not in [0,1]:
		return false
	item.mastery = int(value)
	return true

static func name(item):
	return NAMES[item.slot][item.mastery]

static func seal(c,center,id,size):
	var hue = TINT[id]
	var points = PackedVector2Array()
	var sides = 3 if id==0 else 4
	for i in sides+1:
		points.append(center+Vector2.from_angle(-PI*.5+i*TAU/sides)*size)
	c.draw_circle(center,size+1,c.INK)
	c.draw_polyline(points,hue,maxf(1.4,.26*size),true)
	c.draw_circle(center,maxf(1,size*.22),hue)

func fit(parts):
	branch.clear()
	for part in parts:
		branch.append(part.get("mastery",-1) if part else -1)

func reset():
	guard = 0
	flash = 0
	safe = 0
	wave = 0

func damage(game,target,amount,channel):
	if channel<0 or channel>4:
		return amount
	if channel==game.Logbook.MISSILES and branch[1]==1 and (target.elite or target.kind in ["pod","rival","officer","hive","specialist","warden","seal"] or target.has("deck")):
		amount *= 1.45
	if (branch[2]==0 and target.hp>target.max*.7):
		amount *= 1.25
	if branch[2]==1 and target.hp<target.max*.35:
		amount *= 1.35
	return amount

func bank(game,count):
	if game.charged.enabled(game):
		game.charged.reserve = minf(3,game.charged.reserve+count)

func dash(game):
	if branch[6]==0:
		game.overdrive = maxf(game.overdrive,.8)
	elif branch[6]==1:
		game.immune = maxf(game.immune,.65)

func pickup(game):
	if branch[7]==0:
		game.gear.scrap += 20
	elif branch[7]==1:
		bank(game,1)

func hit(game,amount):
	safe = 0
	if branch[5]==0 and amount>game.shield:
		amount = game.shield+(amount-game.shield)*.80
	if branch[4]==1 and game.shield>0 and amount>=game.shield:
		wave = .42
		# The shot loop iterates a snapshot. Flag removed rounds so they
		# cannot graze, hit or trigger a second reaction in the same step.
		for shot in game.shots.duplicate():
			if shot.bad and shot.pos.distance_squared_to(game.pilot)<240*240:
				shot.dispelled = true
				game.shots.erase(shot)
				game.defense.clear_rounds("Shockwave")
	return amount

func tick(game,dt):
	guard -= dt
	flash -= dt
	wave -= dt
	safe += dt
	if branch[5]==1 and safe>=5 and game.hull>0 and game.hive.corrosion<=0:
		game.restore_hull("Regrowth",minf(game.stats[5],game.hull+dt*4))

func intercept(game,b):
	if branch[10]!=1 or guard>0 or b.pos.y<game.pilot.y or b.v.y>=0:
		return false
	if b.pos.distance_squared_to(game.pilot)>112*112:
		return false
	guard = 2.0
	flash = .27
	game.burst(b.pos,TINT[1],9)
	game.sfx("ping")
	game.shots.erase(b)
	game.defense.clear_rounds("Tail guard")
	return true

func salvo(game):
	if branch[1]!=0:
		return
	for i in range(-1,2):
		game.shoot(game.flight_fx.tube(game,i if i else (1 if game.arsenal.salvos%2 else -1)),Vector2.UP.rotated(i*.67)*716,game.stats[1]*.48,false,true,"rocket",game.Logbook.MISSILES)

func command(game,i):
	if branch[8+i]==0:
		var power = game.gear.power(game.gear.supports[i])
		for j in 4:
			game.shoot(game.support.position[i],Vector2.UP.rotated((j-1.5)*.73)*784,power*.80,false,true,"rocket",game.Logbook.LEFT+i)
	elif branch[8+i]==1 and game.gear.supports[1-i]:
		game.support.charge[1-i] = minf(1,game.support.charge[1-i]+.40)

func draw(c):
	if wave>0:
		var t = wave/.42
		c.ring(c.pilot.x,c.pilot.y,240*(1-t*.7),Color(TINT[1],t*.72),4)
	if branch[10]==1 and (guard<=0 or flash>0):
		c.draw_arc(c.pilot,108,.42,PI-.42,28,Color(TINT[1],.92 if flash>0 else .32),4 if flash>0 else 2,true)
