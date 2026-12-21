extends RefCounted

const Sector = preload("res://world/rogue_map.gd")
const Challenge = preload("res://world/difficulty.gd")
const Tactics = preload("res://world/rogue_tactics.gd")
const Systems = preload("res://world/rogue_systems.gd")
const Deck = preload("res://world/rogue_environment.gd")
const Pursuit = preload("res://world/pursuit.gd")
const Bridge = preload("res://world/bridge.gd")
const Convoy = preload("res://world/orbital_convoy.gd")
const TideFight = preload("res://world/tide_fight.gd")
const Foundry = preload("res://world/foundry_battle.gd")
const Formation = preload("res://world/wing_formation.gd")
const Hull = preload("res://world/airframes.gd")
const MODES = ["fire","twin","scatter","arc","rail","drone"]
const PACK = ["dart","weaver","dive","heavy","rail"]
const HULL = [75,98,74,194,128]
const OFFICER_HULL = [0,2220,2550,3050,3550,3960]
const BOSS_HULL = {Sector.CINDER:7100,Sector.MERCY:8800,Sector.COURT:12800}
const SCALE = [19,23,16,33,30,51]
const DASH_TIME = .165
const DASH_RANGE = 208.0
const DASH_SAMPLES = 8
const SAFE_FLIGHT = 3.4
var map = Sector.new()
var systems = Systems.new()
var special = preload("res://world/explore_special.gd").new()
var links = preload("res://world/explore_links.gd").new()
var gear
var record
var level = 1
var stats
var pos = Vector2.ZERO
var face = Vector2.UP
var heading = Vector2.UP
var speed = Vector2.ZERO
var bank = 0.0
var recoil = 0.0
var damage_flash = 0.0
var impact_axis = Vector2.ZERO
var dash_trace = []
var safe_entry = false
var perfect_dash = false
var guard = false
var hull = 0.0
var shield = 0.0
var recovery = 0.0
var dash = 0.0
var blink = 0.0
var charge = 0.0
var invincible = 0.0
var cooldown = [0.0,0.0,0.0,0.0,0.0]
var wing = Vector2.ZERO
var wing_hp = 0.0
var wing_cd = 0.0
var wing_heal = 6.0
var wing_guard = 0.0
var wing_face = Vector2.UP
var enemies = []
var scenery = []
var pursuit = Pursuit.new()
var bridge = Bridge.new()
var convoy = Convoy.new()
var tide = TideFight.new()
var forge = Foundry.new()
var formation = Formation.new()
var rounds = []
var sparks = []
var beams = []
var noticed = ""
var notice_time = 0.0
var briefing = -1
var target
var path = []
var dashed = Vector2.UP
var salvos = 0
var resolving_hits = false
var reward_pending = false

func tell(msg):
	noticed = msg
	notice_time = 3.2

func refresh():
	stats = gear.stats()
	systems.inspect(self)
	special.fit(gear)
	links.fit(gear.equipped+gear.supports)
	if map.area==Sector.PORT:
		hull = stats[5]
		shield = stats[4]
	else:
		hull = minf(hull,stats[5])
		shield = minf(shield,stats[4])

func dock_crew():
	guard = false
	wing = pos+Vector2(-80,60)
	wing_hp = record.ROSTER[record.escort][3] if record.enlisted() else 0
	wing_guard = 1.0
	wing_cd = 0
	wing_heal = 6.0

func arrive(g,area,where=null):
	gear = g.gear
	level = g.difficulty
	record = gear.arcade
	map.build(area,record)
	scenery = Deck.build(area,record.taken)
	pursuit = Pursuit.new()
	bridge = Bridge.new()
	convoy = Convoy.new()
	tide = TideFight.new()
	forge = Foundry.new()
	formation.reset()
	record.visited |= 1<<area
	rounds.clear()
	sparks.clear()
	beams.clear()
	path.clear()
	enemies.clear()
	target = null
	briefing = -1
	notice_time = 0
	pos = where if where!=null else Sector.START[area]
	face = Vector2.UP if area in [0,1] else Vector2.RIGHT
	heading = face
	speed = Vector2.ZERO
	bank = 0
	recoil = 0
	damage_flash = 0
	impact_axis = Vector2.ZERO
	dash_trace.clear()
	perfect_dash = false
	safe_entry = area==Sector.DRIFT and where==null
	blink = 0
	invincible = SAFE_FLIGHT if safe_entry else 2.5 if where!=null else 1.5
	wing_guard = invincible
	wing_face = face
	if area==Sector.PORT:
		systems = Systems.new()
		salvos = 0
		cooldown.fill(0)
	refresh()
	special.arrive(self)
	links.arrive(self)
	wing = pos
	if area==Sector.PORT:
		charge = 0
		dash = 0
		recovery = 0
		dock_crew()
		return
	if area==Sector.SALT:
		tide.deploy(self)
		return
	if area==Sector.ASH:
		forge.deploy(self)
		return
	# Stable IDs prevent XP, loot or evidence duplication across visits.
	var rng = RandomNumberGenerator.new()
	rng.seed = 5311+area*87+record.cycle*971
	var groups = map.patrols()
	for i in groups.size():
		for j in (4 if area>=4 else 3):
			var p = groups[i]+Vector2.from_angle(2.094*j+i)*rng.randf_range(88,143)
			spawn("%d/%d.%d"%[area,i,j],p,rng.randi_range(0,4 if i>0 else 2))
	spawn(map.officer(),Sector.LOCKS[area],5)
	if map.inside():
		bridge.boss = spawn(map.boss(),Vector2(1600,0),5,true)
		bridge.won = record.taken.has(map.boss())
		spawn(map.jailer(),Sector.CELLS[area]+Vector2(140,0),5)
	pursuit.deploy(self)
	convoy.deploy(self)

func spawn(id,p,kind,boss=false):
	if record.taken.has(id):
		return
	var elite = kind==5
	var base = BOSS_HULL[map.area] if boss else OFFICER_HULL[map.area] if elite else HULL[kind]
	if id==map.jailer():
		base = roundi(base*.57)
	var hp = roundi(base*(.84+map.area*.085)*Challenge.HULL[level]/1.24*(1+.22*mini(12,record.cycle)))
	var title = Sector.BOSSES[map.area] if boss else Sector.OFFICERS[map.area] if elite else ""
	if id==map.jailer():
		title = "Ministry jailer"
	enemies.append({"id":id,"pos":p,"home":p,"hp":hp,"max":hp,"title":title,"class":kind,
		"ace":-1,"escort":-1,"ward":false,"linked":false,"dormant":false,"stun":0.0,
		"freight":false,"guard_ship":false,"tide":-1,
		"kind":"ace" if elite else PACK[kind],"boss":boss,"elite":elite,"radius":78 if boss else SCALE[kind],
		"locked":false,"tilt":0.0,"flash":0.0,"age":0.0,"phase":0,"cd":.25+fposmod(p.y*.032,.48),
		"aim":Vector2.DOWN,"engaged":false,"enraged":false,"windup":0.0,"duration":0.0,
		"style":Tactics.style(map.area,id==map.jailer(),boss) if elite else "",
		"rays":[],"hint":"","power":0.0,"rush":0.0,"motion":Vector2.ZERO,"touch":0.0,"alert":0.0})
	return enemies.back()

func dash_travel(before,after):
	return DASH_RANGE*(before-after)*(.4+.6*(before+after))

func steer(v,dt):
	# Translation always answers the input on this tick. Banking and the hull's
	# heading catch up independently, so reversing a strafe never skates wide.
	var old = pos
	var travel = maxf(220,stats[6])*dt
	if v.length_squared()>.001:
		path.clear()
	if blink>0:
		# Integrate a punchy initial impulse with a softer landing. Keep the
		# travelled distance independent of simulation rate and cap at a click.
		var before = blink/DASH_TIME
		blink = maxf(0,blink-dt)
		var after = blink/DASH_TIME
		travel = dash_travel(before,after)
		dash_trace.append(pos)
		if dash_trace.size()>DASH_SAMPLES:
			dash_trace.pop_front()
		v = dashed
	elif not dash_trace.is_empty():
		dash_trace.pop_front()
	if path.is_empty():
		pos = map.slide(pos,v.limit_length()*travel,20)
	else:
		# Spend excess travel distance on the next segment. No overshoot
		# oscillation or cutting a corner at an intermediate waypoint.
		# A subpixel remainder can be smaller than Vector2 precision at the
		# edge of the deck. Carry the route into the next frame in that case.
		while travel>.001 and not path.is_empty():
			var next = path[0]
			var delta = next-pos
			var step = delta.limit_length(travel)
			var moved = map.slide(pos,step,20)
			if moved==pos and delta.length_squared()>.0001:
				path.clear()
				blink = 0
				break
			pos = moved
			if pos.distance_squared_to(next)>.0001:
				break
			pos = next
			path.pop_front()
			travel -= step.length()
			if path.is_empty():
				blink = 0
	speed = (pos-old)/dt

func turn(dt):
	var delta = heading.angle_to(face)
	var step = clampf(delta,-dt*23,dt*23)
	heading = heading.rotated(step).normalized()
	var turn_force = clampf(delta*1.35,-1,1)
	var strafe = speed.dot(-heading.orthogonal())/maxf(220,stats[6])
	var lean = clampf(turn_force+.68*strafe,-1,1)
	bank = move_toward(bank,lean,dt*(10 if bank*lean<0 else 7))

func boost(g,input):
	if dash>0:
		return
	if input!=Vector2.ZERO:
		path.clear()
	dashed = input.normalized() if input!=Vector2.ZERO else pos.direction_to(path[0]) if path else face
	if dashed==Vector2.ZERO:
		dashed = heading
	blink = DASH_TIME
	dash_trace.clear()
	perfect_dash = false
	invincible = maxf(invincible,.31)
	wing_guard = maxf(wing_guard,.4)
	dash = Hull.DASH[gear.airframe]*(.5 if gear.legendary(6) else 1.0)
	if record.lantern.saved(Sector.DRIFT):
		dash *= .88
	if map.area:
		systems.dash(self,g)
	burst(pos,51,"71d4ff",.21,"",null,"dash",dashed)
	g.sfx("dash")

func pulse(g):
	if charge>0 or map.area==0:
		return
	safe_entry = false
	charge = 8.5 if record.lantern.saved(Sector.CINDER) else 10.0
	g.sfx("nova")
	invincible = maxf(invincible,.48)
	wing_guard = maxf(wing_guard,.48)
	burst(pos,430,"64dffe",.42,"",null,"pulse")
	systems.pulse(self)
	Deck.pulse(self,g)
	pursuit.pulse(self)
	tide.pulse(self)
	if guard and record.enlisted() and wing_hp>0:
		var restored = minf(16,record.ROSTER[record.escort][3]-wing_hp)
		wing_hp += restored
		if restored>0:
			burst(wing,42,"60ecbb",.57,"+%d"%ceili(restored),null,"guard")
	rounds = rounds.filter(func(b): return not b.bad or pos.distance_to(b.pos)>440)
	for e in enemies:
		if e.pos.distance_to(pos)<440 and map.clear_ray(pos,e.pos):
			hit(e,stats[0]*3.2)

func burst(p,r,tint,life=.23,words="",end=null,kind="",axis=Vector2.ZERO):
	sparks.append({"pos":p,"r":r,"color":Color(tint),"time":life,"life":life,"words":words,
		"end":end,"kind":kind,"axis":axis})

func on_station(e):
	if map.area==Sector.ASH:
		return e.dormant
	if bridge.active and not e.elite and e.escort<0 and e.alert<=0 and e.pos.distance_squared_to(pos)>170*170:
		return true
	return pursuit.reserve(e,pos) or convoy.reserve(e,pos)

func nearest(p,reach,skip=[]):
	if convoy.exposed and convoy.hauler.id not in skip and p.distance_to(convoy.hauler.pos)<reach:
		return convoy.hauler
	var found
	var best = reach
	for e in enemies:
		if e.hp<=0 or e.dormant or e.id in skip or on_station(e):
			continue
		var dist = e.pos.distance_to(p)
		if dist<best and map.clear_ray(p,e.pos):
			best = dist
			found = e
	return found

func fire(p,dir,velocity,amount,fx,bad=false,seek=null):
	var crit = not bad and randf()*100<stats[2]
	var b = {"pos":p,"v":dir*velocity,"power":amount*(3 if crit and gear.legendary(2) else 2 if crit else 1),
		"bad":bad,"fx":fx,"age":0.0,"crit":crit,"tail":[],"guided":seek!=null,"seek":seek,"struck":[]}
	rounds.append(b)
	return b

func volley(p,dir,n,spacing,velocity,amount,fx,bad=false):
	for j in n:
		fire(p,dir.rotated((j-(n-1)*.5)*spacing),velocity,amount,fx,bad)

func acquire():
	if safe_entry:
		return null
	if convoy.exposed:
		return convoy.hauler
	var other = nearest(pos,555)
	if not target or target.hp<=0 or is_same(target,other) or target.has("state") or target.dormant or on_station(target):
		return other
	# Steady the sight on crossing enemies. Break lock for a closer threat.
	var gap = pos.distance_to(target.pos)
	if gap<578 and (not other or gap<pos.distance_to(other.pos)+46) and map.clear_ray(pos,target.pos):
		return target
	return other

func weapons(g,dt,aim,shoot):
	for i in 5:
		cooldown[i] -= dt
	target = acquire()
	if not scenery.is_empty():
		target = Deck.focus(self,aim,target)
	if target and target.get("focused",false) and pos!=target.pos:
		face = pos.direction_to(target.pos)
	elif aim!=Vector2.ZERO:
		face = aim.normalized()
	elif target and shoot:
		var lead = target.motion*minf(.32,pos.distance_to(target.pos)/1050)
		if pos!=target.pos+lead:
			face = pos.direction_to(target.pos+lead)
	elif speed.length_squared()>0:
		face = speed.normalized()
	if not shoot or (not target and aim==Vector2.ZERO):
		return
	if cooldown[0]<=0:
		recoil = 1.0
		var gun = gear.equipped[0]
		var model = gun.model if gun else 0
		var tier = gear.rank(gun)
		var d = stats[0]
		salvos += 1
		cooldown[0] = [.155,.18,.265,.295,.48,.235][model]/(1.0+.01*stats[3])
		var pitch = (.82 if systems.living[0] else 1.0+.035*tier)*[1,1.017,.99,1.008,.974][salvos%5]
		if systems.living[0]:
			g.sfx("symbiote",720,.91+.045*tier)
		g.sfx(MODES[model],720,pitch)
		var first = rounds.size()
		match model:
			0: volley(pos,face,3 if tier>0 and salvos%(4-tier)==0 else 1,.13,1010,d,"bolt")
			1:
				for side in [-1,1]:
					fire(pos+face.orthogonal()*side*12,face,1130,d*.67,"bolt")
					if tier>0 and salvos%(4-tier)==0:
						fire(pos+face.orthogonal()*side*21,face,1130,d*.52,"bolt")
			2: volley(pos,face,5+tier*2,.105,920,d*.46,"pellet")
			3: fire(pos,face,1100,d*1.6,"arc")
			4:
				fire(pos,face,1400,d*3.25,"slug")
				if tier>0:
					for side in [-1,1]:
						var origin = pos+face.orthogonal()*side*(tier*28+32)
						if map.clear_ray(pos,origin):
							fire(origin,face,1400,d*1.75,"slug")
			5: volley(pos,face,5 if tier>0 and salvos%(4-tier)==0 else 3,.095,880,d*.60,"drone")
		for i in range(first,rounds.size()):
			rounds[i].primary = true
			links.arm(rounds[i],0)
		systems.salvo(self)
		if gear.legendary(0):
			for side in [-1,1]:
				var extra = fire(pos,face.rotated(side*.32),850,d*.55,"bolt")
				extra.primary = true
				links.arm(extra,0)
	if not target:
		return
	var rack = gear.equipped[1]
	if rack and cooldown[1]<=0:
		cooldown[1] = [.86,1.05,1.42][rack.model]
		var count = 1 if rack.model==2 else 1+rack.model+gear.rank(rack)
		if gear.legendary(1):
			count *= 2
		for i in count:
			var course = pos.direction_to(target.pos).rotated((i-(count-1)*.5)*.34)
			var shot = fire(pos,course,610,stats[1]*[1,.68,1.5][rack.model],
				"bomb" if rack.model==2 else "rocket",false,target)
			systems.arm_missile(self,shot)
			links.arm(shot,1)
			if rack.model==2:
				shot.radius = 155+40*gear.rank(rack)
		systems.rack(self)
		g.sfx("rocket",720,.86 if rack.model==2 else 1.0)
	for i in 3:
		var part = gear.supports[i]
		if not part or cooldown[2+i]>0:
			continue
		var p = pos+face.orthogonal()*(i*2-1)*24 if i<2 else pos
		if i<2 and Systems.Bellwire.Loot.fitted(part):
			p = Systems.Bellwire.emitter(self,i)
		if not map.clear_ray(pos,p):
			continue
		var other = nearest(p,465)
		if not other:
			continue
		cooldown[2+i] = [.61,.88,1.05][part.model] if i<2 else [.44,.65,1.12][part.model]
		if gear.core==3:
			cooldown[2+i] /= 1.55
		var amount = gear.power(part)
		var fx = ["needle","repair","arc"][part.model] if i<2 else ["needle","buck","spore"][part.model]
		var n = 3 if fx=="buck" else 2 if fx=="needle" else 1
		var ray = p.direction_to(other.pos)
		var start = rounds.size()
		volley(p,ray,n,.08,800,amount*(.66 if n>1 else 1),fx)
		for j in range(start,rounds.size()):
			rounds[j].support = true
			links.arm(rounds[j],2+i)
		systems.mastery.support(self,i,p,ray)

func escort(g,dt):
	if not record.enlisted():
		return
	var goal = pos-heading*49 if guard else pos-heading*67+heading.orthogonal()*54
	if not map.passable(goal,18) or not map.clear_ray(pos,goal,18):
		goal = pos
	var crossing = formation.crossing() and not guard
	if crossing:
		goal = formation.station(self,goal)
	wing = formation.follow(self,goal,dt)
	wing_guard -= dt
	wing_cd -= dt
	formation.tick(self,dt)
	if guard or safe_entry:
		wing_face = heading
		return
	var e = nearest(wing,535)
	if not e:
		wing_face = face
		return
	var id = record.escort
	wing_face = wing.direction_to(e.pos)
	if id==1:
		wing_heal -= dt
		if wing_heal<=0:
			wing_heal = 6
			var restored = minf(4,stats[5]-hull)
			if restored>0 and hull>0:
				hull += restored
				burst(pos,38,"6afab4",.6,"+%d"%ceili(restored))
	if wing_cd<=0:
		wing_cd = [.32,.46,.84][id]
		volley(wing,wing_face,[2,1,3][id],.085,920,[11,15,32][id]*(1+.08*record.cycle),"drone")
		g.sfx("wing",720+wing.x-pos.x)

func toggle_guard(g):
	if not record.enlisted() or not map.area:
		return
	guard = not guard
	if guard:
		formation.stop()
	var name = record.ROSTER[record.escort][0]
	tell(name+(" in cover    /    Sharing shields    /    Pulse repairs" if guard else " back on attack"))
	burst(wing,52,"60ecbb",.35,"",null,"guard")
	g.sfx("mirror" if guard else "charge")

func hurt(g,amount,axis=Vector2.ZERO):
	if invincible>0:
		return
	impact_axis = axis.normalized()
	recovery = Challenge.RECOVERY[level]
	invincible = .32
	amount = systems.mastery.absorb(self,amount)
	var absorb = minf(amount,shield)
	shield -= absorb
	hull = maxf(0,hull-(amount-absorb))
	if shield<=0 and absorb>0:
		systems.fracture(self)
	systems.rescue(self,g)
	damage_flash = .48 if shield>0 else 1.0
	g.sfx("shield" if shield>0 else "fracture" if absorb>0 else "hit")
	burst(pos,48,"4ee4ff" if shield>0 else "ff5244",.23,"",null,"shield" if shield>0 else "hull")

func hurt_escort(g,amount):
	if not record.enlisted() or wing_guard>0:
		return
	wing_guard = .47
	if guard and wing.distance_to(pos)<98:
		# Weapons offline. The escort can divert power to a defensive field,
		# but a separated wing must get back into formation to benefit.
		amount *= .55
		if shield>0:
			var absorb = minf(amount,shield)
			amount -= absorb
			shield -= absorb
			recovery = Challenge.RECOVERY[level]
			burst(pos,1,"62d9ff",.3,"",wing,"guard")
			g.sfx("shield")
			if amount<=0:
				return
	var warning = record.ROSTER[record.escort][3]*.4
	if wing_hp>warning and wing_hp-amount<=warning and wing_hp>amount and not guard:
		tell(record.ROSTER[record.escort][0]+" in danger    /    Cover [C] or [LS]")
		g.sfx("critical")
	wing_hp = maxf(0,wing_hp-amount)
	burst(wing,48,"ffbd50",.23,"",null,"hull")
	if wing_hp>0:
		return
	tell(record.ROSTER[record.escort][0]+" lost in action    /    Permanent")
	var lost = record.escort
	formation.stop()
	record.casualty(map.area)
	guard = false
	g.persist()
	g.sfx("sunder")
	burst(wing,94,"ff6539",.55,"",null,"blast",wing_face)
	sparks.back().wingmate = lost
	sparks.back().grade = record.service.rank(lost)

func hit(e,amount):
	if e.hp<=0 or e.dormant:
		return 0
	if e.freight:
		return convoy.damage(self,amount)
	if e.boss and (bridge.armor or bridge.screen):
		amount = bridge.plating(self,amount)
	if tide.screen and is_same(e,tide.target):
		amount *= .58
	if forge.link and e.get("press",-1)>=0:
		amount *= 1.0-Foundry.PLATING
	if e.ward:
		amount *= .35
	elif e.stun>0:
		amount *= 1.5
	var dealt = maxf(1,roundf(amount))
	e.hp -= forge.absorb(self,dealt) if forge.coil>0 and e.get("press",-1)>=0 else dealt
	e.flash = .07
	e.alert = 2.25
	return dealt

func crossing_time(start,end,angle,size):
	var first = start.rotated(angle)/size
	var delta = end.rotated(angle)/size-first
	if delta.is_zero_approx():
		return -1.0
	var t = clampf(-first.dot(delta)/delta.length_squared(),0,1)
	return t if (first+delta*t).length_squared()<19*19 else -1.0

func crossings(origin,seconds,dt=0.0):
	# A quick boost and a closing shot can trade places between two ticks.
	# Sweep only rounds already in flight, over the active part of the dash,
	# in the same elliptical hitbox used for direct projectile collisions.
	if origin==pos or not map.clear_ray(origin,pos):
		return
	var angle = -Vector2.UP.angle_to(heading)
	var size = Hull.COMBAT[gear.airframe]
	for b in rounds:
		if not b.bad:
			continue
		var travel = b.v*seconds*links.speed(self,b.pos,dt)
		var t = crossing_time(b.pos-origin,b.pos+travel-pos,angle,size)
		if t<=0:
			continue
		var impact = b.pos+travel*t
		if map.clear_ray(b.pos,impact) and map.clear_ray(origin.lerp(pos,t),impact):
			b.crossed = true

func razor_crossing(b,dt):
	# Razor turns an incoming shot into a thorn well before it reaches the
	# hull. Call for support only if the boost would have crossed that shot.
	if b.v.dot(speed)>=0 or perfect_dash or guard or formation.cooldown>0 or not record.enlisted():
		return false
	var offset = b.tail.back()-dash_trace.back() if b.tail and dash_trace else b.pos-pos
	if offset.dot(speed)<=0 or offset.dot(b.v)>=0:
		return false
	if b.get("crossed",false):
		return true
	# A boost slows down quickly. Follow that curve through the current
	# leg, since a straight projection misreads oblique shots.
	var axis = pos.direction_to(path[0]) if path else speed.normalized()
	var limit = pos.distance_to(path[0]) if path else DASH_RANGE
	var angle = -Vector2.UP.angle_to(heading)
	var size = Hull.COMBAT[gear.airframe]
	var start = pos
	var shot = b.pos
	var left = blink
	while left>0:
		var step = minf(left,maxf(dt,1./120))
		var d = dash_travel(left/DASH_TIME,(left-step)/DASH_TIME)
		if d>limit:
			step *= limit/d
		var end = start+axis*minf(d,limit)
		var next = shot+b.v*step*links.speed(self,shot,blink-left+maxf(dt,1./120))
		var t = crossing_time(shot-start,next-end,angle,size)
		if t>0 and b.age+blink-left+step*t<=3.6:
			var pilot = start.lerp(end,t)
			var impact = shot.lerp(next,t)
			return map.passable(pilot,20) and map.clear_ray(pos,pilot,20) and map.clear_ray(b.pos,impact) and map.clear_ray(pilot,impact)
		if d>=limit:
			break
		start = end
		shot = next
		left -= step
		limit -= d
	return false

func slip(g,crossed=false):
	# One reward per dash, only while passing through live fire.
	if (blink<=0 and not crossed) or perfect_dash:
		return
	perfect_dash = true
	dash = maxf(0,dash-.6)
	charge = maxf(0,charge-1)
	burst(pos,66,"ffdb72",.46,"Perfect dodge",null,"dodge",dashed)
	g.sfx("mirror")
	formation.begin(self)

# Returns from Mirror, burst fragments and wingmate crossfire can start
# right against a wall. Trace both the segment and final contact.
func trace_shot(b):
	return map.area==Sector.ASH or b.has("crossfire") or b.has("special") or b.has("link_flare")

func collide(g,b,dt=1./60):
	if b.bad:
		if special.active==1 and special.reflect(self,g,b):
			return false
		var thorns = systems.mastery.traits.razor.remaining if blink>0 else 0
		if systems.mastery.intercept(self,g,b):
			if thorns>0 and thorns>systems.mastery.traits.razor.remaining and razor_crossing(b,dt):
				formation.begin(self)
			return true
		var crossed = b.erase("crossed")
		if crossed or Hull.hit(gear.airframe,(b.pos-pos).rotated(-Vector2.UP.angle_to(heading)),19):
			if invincible<=0:
				hurt(g,b.power,b.v)
				return true
			slip(g,crossed)
		if record.enlisted() and b.pos.distance_to(wing)<20 and wing_guard<=0:
			hurt_escort(g,b.power)
			return true
		var hazard = Deck.intersect(self,b)
		if hazard:
			Deck.hit(self,g,hazard,b.power)
			return true
		systems.graze(self,g,b)
		return false
	var fixture = Deck.intersect(self,b)
	if fixture and impact(g,b,fixture,true):
		return true
	for e in enemies:
		if e.hp<=0 or e.dormant or b.pos.distance_to(e.pos)>e.radius+5 or e.id in b.struck:
			continue
		if trace_shot(b) and not map.clear_ray(b.pos,e.pos):
			continue
		if impact(g,b,e):
			return true
	return false

func impact(g,b,e,fixture=false):
	# Secondary fire cannot seed another reaction or damage an objective
	# that the player did not aim at.
	if b.has("special"):
		return not fixture and special.impact(self,g,b,e)
	if b.has("link_flare"):
		if fixture or not links.legal(self,e):
			return false
		hit(e,b.power)
		return true
	var amount = systems.damage(self,b,e)
	if fixture:
		Deck.hit(self,g,e,amount)
	else:
		amount = links.react(self,g,b,e,amount)
		amount = hit(e,amount)
		if e.freight and amount==0:
			# A plate can absorb a shot, but cannot trigger on-hit bonuses.
			burst(b.pos,13,"6d9abb",.13,"",null,"shield",b.v.normalized())
			return true
	systems.impact(self,b,e.id)
	b.struck.append(e.id)
	g.sfx("impact",720+e.pos.x-pos.x)
	var label = str(roundi(amount)) if b.crit and g.options.values.damage_numbers else ""
	burst(b.pos,17 if b.crit else 9,"ffdc71" if b.crit else "a7f4ff",
		.46 if label else .14,label,null,"impact",b.v.normalized())
	if b.fx=="slug":
		return false
	if b.fx=="repair":
		shield = minf(stats[4],shield+1)
	if b.fx in ["bomb","spore"]:
		var radius = b.get("radius",136)
		burst(e.pos,radius,"ff9b47",.23,"",null,"blast")
		for other in enemies:
			if not is_same(other,e) and e.pos.distance_to(other.pos)<radius and map.clear_ray(e.pos,other.pos):
				hit(other,systems.damage(self,b,other)*.65)
	if b.fx=="arc":
		var start = e.pos
		for i in b.get("jumps",2+gear.rank(gear.equipped[0])):
			var other = nearest(start,228,b.struck)
			if not other:
				break
			burst(start,1,"b69bff",.16,"",other.pos)
			hit(other,systems.damage(self,b,other)*.57)
			b.struck.append(other.id)
			start = other.pos
	return true

func projectiles(g,dt):
	for i in range(rounds.size()-1,-1,-1):
		var b = rounds[i]
		b.age += dt
		b.tail.append(b.pos)
		if b.tail.size()>4:
			b.tail.pop_front()
		if b.guided and b.seek.hp>0:
			b.v = b.v.lerp(b.pos.direction_to(b.seek.pos)*640,dt*9)
		var travel = b.v*dt
		if b.bad and links.zones:
			travel *= links.speed(self,b.pos)
		if trace_shot(b) and not map.clear_ray(b.pos,b.pos+travel):
			rounds.remove_at(i)
			continue
		b.pos += travel
		# Salt spray scatters blind fire before it can sink installations
		# beyond the horizon. Charged and guided ordnance keeps its reach.
		if map.area==Sector.SALT and not b.bad and not b.guided and not b.has("charged") and b.age*b.v.length()>TideFight.SPRAY_RANGE:
			burst(b.pos,16,"9be8ff",.22,"",null,"spray",b.v.normalized())
			rounds.remove_at(i)
			continue
		if b.age>(3.6 if b.bad else 1.16) or not map.passable(b.pos) or collide(g,b,dt):
			rounds.remove_at(i)
	for i in range(beams.size()-1,-1,-1):
		var beam = beams[i]
		beam.time -= dt
		if beam.time<-.2 or beam.owner.hp<=0:
			beams.remove_at(i)
		elif beam.time<=0:
			if not beam.live:
				g.sfx("laser")
				beam.live = true
			if Geometry2D.get_closest_point_to_segment(pos,beam.a,beam.b).distance_to(pos)<24:
				slip(g)
				hurt(g,beam.damage,beam.b-beam.a)
			if record.enlisted() and Geometry2D.get_closest_point_to_segment(wing,beam.a,beam.b).distance_to(wing)<25:
				hurt_escort(g,beam.damage)

func lock_on(g,e,dir,damage):
	var length = 0
	while length<936 and map.passable(e.pos+dir*(length+12)):
		length += 12
	beams.append({"owner":e,"a":e.pos,"b":e.pos+dir*length,"damage":damage,"time":.96,"live":false})
	g.sfx("lock",720+e.pos.x-pos.x)

func attack(g,e):
	var start = rounds.size()
	var v = (239+map.area*13)*Challenge.SPEED[level]
	var rate = Challenge.RATE[level]/1.18
	e.cd = Tactics.wait_time(e,rate)
	e.phase += 1
	match e.hint:
		"Rush":
			e.rush = Tactics.RUSH_TIME
			burst(e.pos,41,"ffb96a",.19,"",null,"dash",e.aim)
			g.sfx("dash",720+e.pos.x-pos.x)
		"Lances":
			for ray in e.rays:
				lock_on(g,e,ray,e.power)
		_:
			var flak = e.hint=="Flak ring" or e.kind=="heavy"
			var fx = "flak" if flak else "tracer" if e.kind=="dart" else "shard"
			var velocity = v*(.82 if flak else 1.13 if e.kind=="dart" else 1.0)
			for ray in e.rays:
				fire(e.pos,ray,velocity,e.power,fx,true)
				if e.hint=="Barrage":
					fire(e.pos,ray,velocity*.62,e.power,fx,true)
	if e.ace>=0 or e.escort>=0:
		for i in range(start,rounds.size()):
			rounds[i].hunter = true
	elif e.boss:
		for i in range(start,rounds.size()):
			rounds[i].flagship = true
	elif e.guard_ship:
		for i in range(start,rounds.size()):
			rounds[i].convoy = true
	elif e.get("tide",-1)>=0:
		for i in range(start,rounds.size()):
			rounds[i].coast = e.id
	g.sfx("turret",720+e.pos.x-pos.x)
	Tactics.clear(e)

func phase_change(g,e):
	e.enraged = true
	e.phase = 0
	e.cd = .57
	Tactics.clear(e)
	burst(e.pos,e.radius*1.8,"ffb253",.47,"",null,"pulse")
	if e.get("tide",-1)!=3:
		g.sfx("alarm",720+e.pos.x-pos.x)
	if notice_time<=0 and e.boss:
		tell(e.title+"    /    Overdrive")

func charge_attack(g,e):
	var power = (9+map.area*1.45)*Challenge.DAMAGE[level]*(1+.07*mini(10,record.cycle))
	Tactics.arm(e,power)
	if e.hint=="Rush":
		g.sfx("charge",720+e.pos.x-pos.x)

func rush(g,e,dt):
	var dt_move = minf(e.rush,dt)
	e.rush -= dt_move
	var step = e.aim*Tactics.RUSH_RANGE*dt_move/Tactics.RUSH_TIME
	var moved = map.slide(e.pos,step,e.radius)
	# Stop at the bulkhead instead of veering off the marked attack line.
	if not moved.is_equal_approx(e.pos+step):
		e.rush = 0
		return
	e.pos = moved
	if e.touch>0:
		return
	if e.pos.distance_to(pos)<e.radius+14:
		hurt(g,e.power,e.aim)
		slip(g)
		e.touch = .6
	elif record.enlisted() and e.pos.distance_to(wing)<e.radius+12:
		hurt_escort(g,e.power)
		e.touch = .6

func maneuver(e,dist,dt):
	if e.escort==2:
		pursuit.orbit(self,e,dt)
		return
	var motion = Tactics.motion(e,pos,dist)
	for other in enemies:
		if is_same(e,other) or other.dormant:
			continue
		if e.pos.distance_squared_to(other.pos)<pow(e.radius+other.radius+22,2):
			motion -= e.pos.direction_to(other.pos)*.86
	var thrust = 75 if e.boss else Tactics.SPEED[e["class"]]
	if e.enraged:
		thrust *= 1.25
	e.pos = map.slide(e.pos,motion.limit_length()*thrust*dt,e.radius)

func patrol(g,e,dt):
	if e.get("press",-1)>=0:
		return
	if map.area==Sector.SALT and (e.tide>=0 or e.dormant):
		if e.tide==4:
			TideFight.battery(self,g,e,dt)
		return
	if e.boss and is_same(e,bridge.boss):
		bridge.tick(self,g,dt)
		return
	e.flash -= dt
	e.touch -= dt
	e.alert -= dt
	e.age += dt
	e.motion = Vector2.ZERO
	var dist = e.pos.distance_to(pos)
	if e.rush>0:
		rush(g,e,dt)
		return
	var reserved = on_station(e)
	if reserved or (dist>695 and e.alert<=0) or not map.clear_ray(e.pos,pos):
		if reserved:
			e.cd = maxf(e.cd,.85)
		if e.engaged:
			Tactics.clear(e)
			e.engaged = false
		if reserved and convoy.active and convoy.give_way(self,e,dt):
			return
		if e.pos!=e.home:
			var step = e.pos.move_toward(e.home,dt*87)-e.pos
			e.pos = map.slide(e.pos,step,e.radius)
		return
	if not e.engaged:
		e.engaged = true
		if e.elite:
			g.sfx("arrival")
		e.cd = maxf(e.cd,.35)
	if e.elite and not e.enraged and e.hp<=e.max*.5:
		phase_change(g,e)
	# Projectiles and a rush are committed to the marked line. Moving
	# across the path after lock is safe, even on Ace difficulty.
	if e.windup>0:
		e.windup -= dt
		if e.windup<=0:
			attack(g,e)
		return
	var old = e.pos
	maneuver(e,dist,dt)
	e.motion = (e.pos-old)/dt
	var goal = pos
	if record.enlisted() and not guard and not e.elite and e.phase%4==2 and map.clear_ray(e.pos,wing):
		goal = wing
	elif level>=2:
		goal += speed.limit_length(480)*.21
	if e.pos!=goal:
		e.aim = e.pos.direction_to(goal)
	e.tilt = Vector2.DOWN.angle_to(e.aim)/(.31 if e.elite else 1.0)
	e.cd -= dt
	if e.cd<=0 and dist<612 and absf(e.pos.y-pos.y)<320:
		if Tactics.next(e)!="Rush" or dist<325:
			charge_attack(g,e)

const Salvage = preload("res://world/salvage.gd")

func loot(g,drop,p,source=Salvage.FIELD):
	Salvage.prepare(gear,drop,source)
	var name = gear.title(drop)
	var dst = gear.free_slot()
	var note = "  /  Stash" if dst>=gear.RESERVE else ""
	if gear.filtered(drop):
		gear.scrap += gear.price(drop)
		note = "  /  Salvaged +%d"%gear.price(drop)
		systems.collect(self)
	elif not gear.collect(drop):
		name += "  /  Sold +%d"%gear.price(drop)
		systems.collect(self)
	else:
		systems.collect(self)
		if dst<0:
			name += "  /  Queued"
	burst(p,28,gear.COLORS[drop.tier],1.6,name+note,null,"loot")
	g.sfx("loot")

func supply(g,site):
	if record.taken.has(site.id):
		return
	record.taken[site.id] = true
	map.sites.erase(site)
	gear.scrap += 21
	var item = Sector.Ash.crate(gear,site.id) if map.area==Sector.ASH else gear.roll(gear.priority_slot,2 if randf()<.25 else 1)
	item.level = maxi(item.level,record.parts_level())
	loot(g,item,site.pos,Salvage.LOCKER)
	hull = minf(stats[5],hull+25)
	tell("Locker opened    /    +21 scrap and hull repairs")
	g.persist()

func rescue(g,site):
	if not record.taken.has(map.jailer()) or record.taken.has(site.id):
		tell("Defeat the Ministry jailer to free this witness")
		return false
	map.sites.erase(site)
	record.taken[site.id] = true
	gear.scrap += 85
	if record.witnesses()==3:
		var slot = gear.priority_slot if gear.priority_slot>=0 else 0
		var gift = gear.graft(slot)
		gift.level = maxi(record.parts_level(),4)
		loot(g,gift,pos,Salvage.WITNESS)
	g.sfx("recover")
	g.persist()
	return true

# A single detonation can destroy several ships and the next battery.
# Commit that whole frame once. Standalone interactions still save at once.
func save_reward(g):
	if resolving_hits:
		reward_pending = true
	else:
		g.persist()

func defeat(g,e):
	if not e.guard_ship:
		if record.taken.has(e.id):
			return
		record.taken[e.id] = true
		var boss = e.boss or e.get("tide",-1)==3 or e.get("press",-1)>=0
		if record.enlisted() and record.service.kill(record.escort,6 if boss else 3 if e.elite else 1):
			burst(wing,54,"ffdb72",.66,"",null,"service",wing_face)
			sparks.back().wingmate = record.escort
			sparks.back().grade = record.service.rank(record.escort)
		var xp = 47 if boss else 20 if e.elite else 4
		if gear.reward(roundi(xp*Challenge.XP[level]))>0:
			refresh()
			g.sfx("up")
	if gear.legendary(3):
		shield = minf(shield+5,stats[4])
	if gear.legendary(5) and hull>0:
		hull = minf(hull+2,stats[5])
	systems.kill(self,e)
	charge = maxf(0,charge-(1.25 if gear.airframe==3 else .48))
	if e.guard_ship:
		# Reinforcements return on the next visit. Only the cargo pays out.
		convoy.escorts.erase(e)
		burst(e.pos,51,"ff833c",.38,"",null,"blast")
		g.sfx("blast",720+e.pos.x-pos.x)
		return
	if e.ace>=0:
		pursuit.complete(self,g)
		save_reward(g)
		return
	if e.get("press",-1)>=0:
		forge.complete(self,g,e)
		save_reward(g)
		return
	if e.get("tide",-1) in [0,1,2,3]:
		tide.complete(self,g,e)
		save_reward(g)
		return
	if e.escort>=0:
		pursuit.escorts.erase(e)
	if map.area==Sector.SALT and e.tide<0:
		tide.escorts.erase(e)
	var value = (125 if e.boss else 50 if e.elite else 5)*(2 if gear.legendary(7) else 1)
	gear.scrap += value
	if e.boss:
		bridge.complete(self)
		burst(e.pos,e.radius*1.7,"ff833c",.96,"",null,"flagship",e.aim)
		sparks.back().ace = map.area
	elif e.get("tide",-1)==4:
		TideFight.disarm(self,e)
		burst(e.pos,e.radius*1.9,"ff9543",.61,"",null,"battery",e.aim)
	else:
		burst(e.pos,e.radius*1.7,"ff833c",.38,"",null,"blast")
	g.sfx("rupture" if e.elite else "blast",720+e.pos.x-pos.x)
	if e.elite or randf()<.105+minf(.065,stats[7]*.00024):
		var slot = gear.priority_slot if e.elite else -1
		var item = gear.roll(slot,3 if e.boss else 2 if e.elite else -1)
		item.level = mini(10,record.parts_level()+int(e.elite))
		loot(g,item,e.pos,Salvage.BOSS if e.boss else Salvage.OFFICER if e.elite else Salvage.FIELD)
		if e.boss:
			bridge.salvage = item
	if e.boss:
		briefing = [Sector.CINDER,Sector.MERCY,Sector.COURT].find(map.area)
		if briefing==2:
			record.wins += 1
			gear.spores += 3
		g.sfx("secret")
	elif e.id==map.jailer():
		tell("Detention pod unlocked    /    Fly close and press E")
	elif e.elite:
		map.layout()
		tell("Bridge unlocked    /    +%d scrap"%value if map.inside() else "Court access granted" if map.area==Sector.REACH else "Patrol leader down    /    +%d scrap"%value)
	save_reward(g)

func age_sparks(dt):
	for i in range(sparks.size()-1,-1,-1):
		sparks[i].time -= dt
		if sparks[i].time<=0:
			sparks.remove_at(i)

func tick(g,dt,v,aim,shoot):
	notice_time -= dt
	invincible -= dt
	recovery -= dt
	recoil = maxf(0,recoil-dt*10)
	damage_flash = maxf(0,damage_flash-dt*5)
	dash = maxf(0,dash-dt)
	charge = maxf(0,charge-dt)
	age_sparks(dt)
	var origin = pos
	var burn = minf(blink,dt)
	steer(v,dt)
	if burn>0 and not perfect_dash and invincible>0:
		crossings(origin,burn,dt)
	systems.tick(self,dt,g)
	if map.area==0:
		if speed!=Vector2.ZERO:
			face = speed.normalized()
		turn(dt)
		wing = pos+Vector2(-80,60)
		return
	# Approach to the first stargate stays quiet until the player commits.
	if safe_entry:
		invincible = SAFE_FLIGHT
		wing_guard = SAFE_FLIGHT
		safe_entry = absf(pos.x)<225 and pos.y>=225 and aim==Vector2.ZERO
	if recovery<=0:
		shield = minf(stats[4],shield+dt*Challenge.REGEN[level]*(1.75 if gear.legendary(4) else 1.0))
	if not safe_entry:
		pursuit.tick(self,g,dt,aim)
		links.tick(self,g,dt)
		special.tick(self,g,dt)
	convoy.tick(self,g,dt,aim)
	if map.area==Sector.SALT:
		tide.tick(self,g,dt)
	elif map.area==Sector.ASH:
		forge.tick(self,g,dt,origin,burn>0)
	weapons(g,dt,aim,shoot and not safe_entry)
	turn(dt)
	escort(g,dt)
	if not safe_entry:
		for e in enemies:
			if e.hp>0 and e.ace<0 and e.escort<0 and not e.freight and not e.guard_ship:
				patrol(g,e,dt)
	if bridge.active:
		bridge.mine.tick(self,g,dt,origin,burn)
	resolving_hits = true
	projectiles(g,dt)
	if not scenery.is_empty():
		Deck.tick(self,g,dt)
	for i in range(enemies.size()-1,-1,-1):
		var e = enemies[i]
		if e.hp<=0:
			enemies.remove_at(i)
			defeat(g,e)
	convoy.board(self,g,dt)
	resolving_hits = false
	if reward_pending:
		reward_pending = false
		g.persist()
