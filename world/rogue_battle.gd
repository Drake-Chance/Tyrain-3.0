extends RefCounted

const Sector = preload("res://world/rogue_map.gd")
const Challenge = preload("res://world/difficulty.gd")
const MODES = ["fire","twin","scatter","arc","rail","drone"]
const PACK = ["dart","weaver","dive","heavy","rail"]
const HULL = [61,82,52,155,112,620]
const SCALE = [19,23,16,33,30,51]
var map = Sector.new()
var gear
var record
var level = 1
var stats
var pos = Vector2.ZERO
var face = Vector2.UP
var speed = Vector2.ZERO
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

func tell(msg):
	noticed = msg
	notice_time = 3.2

func refresh():
	stats = gear.stats()
	if map.area==Sector.PORT:
		hull = stats[5]
		shield = stats[4]
	else:
		hull = minf(hull,stats[5])
		shield = minf(shield,stats[4])

func dock_crew():
	wing = pos+Vector2(-80,60)
	wing_hp = record.ROSTER[record.escort][3] if record.enlisted() else 0
	wing_guard = 1.0

func arrive(g,area,where=null):
	gear = g.gear
	level = g.difficulty
	record = gear.arcade
	map.build(area,record)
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
	speed = Vector2.ZERO
	blink = 0
	invincible = 1.5
	refresh()
	wing = pos
	if area==Sector.PORT:
		charge = 0
		dash = 0
		recovery = 0
		dock_crew()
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
		spawn(map.boss(),Vector2(1600,0),5,true)
		spawn(map.jailer(),Sector.CELLS[area]+Vector2(140,0),5)

func spawn(id,p,kind,boss=false):
	if record.taken.has(id):
		return
	var elite = kind==5
	var base = (2300 if map.area==Sector.COURT else 1450) if boss else HULL[kind]
	var hp = roundi(base*(.84+map.area*.085)*Challenge.HULL[level]/1.24*(1+.22*mini(12,record.cycle)))
	var title = Sector.BOSSES[map.area] if boss else Sector.OFFICERS[map.area] if elite else ""
	if id==map.jailer():
		title = "Ministry jailer"
	enemies.append({"id":id,"pos":p,"home":p,"hp":hp,"max":hp,"title":title,"class":kind,
		"kind":"ace" if elite else PACK[kind],"boss":boss,"elite":elite,"radius":78 if boss else SCALE[kind],
		"locked":false,"tilt":0.0,"flash":0.0,"age":0.0,"phase":0,"cd":.65+fposmod(p.y*.032,1.0),
		"aim":Vector2.DOWN,"engaged":false})

func steer(v,dt):
	if v.length_squared()>.001:
		path.clear()
	else:
		while not path.is_empty() and pos.distance_to(path[0])<8:
			path.pop_front()
		if not path.is_empty():
			v = pos.direction_to(path[0])
	var travel = maxf(220,stats[6])
	if blink>0:
		v = dashed
		travel = 1090
	speed = v.limit_length()*travel
	var new_pos = map.slide(pos,speed*dt,20)
	if pos==new_pos and not path.is_empty():
		path.clear()
	pos = new_pos

func boost(g,input):
	if dash>0:
		return
	dashed = input.normalized() if input!=Vector2.ZERO else pos.direction_to(path[0]) if path else face
	blink = .17
	invincible = maxf(invincible,.31)
	dash = g.Hull.DASH[gear.airframe]*(.5 if gear.legendary(6) else 1.0)
	g.sfx("dash")

func pulse(g):
	if charge>0 or map.area==0:
		return
	charge = 10.0
	g.sfx("nova")
	invincible = .48
	burst(pos,430,"64dffe",.42)
	rounds = rounds.filter(func(b): return not b.bad or pos.distance_to(b.pos)>440)
	for e in enemies:
		if e.pos.distance_to(pos)<440 and map.clear_ray(pos,e.pos):
			hit(e,stats[0]*3.2)

func burst(p,r,tint,life=.23,words="",end=null):
	sparks.append({"pos":p,"r":r,"color":Color(tint),"time":life,"life":life,"words":words,"end":end})

func nearest(p,reach,skip=[]):
	var found
	var best = reach
	for e in enemies:
		if e.hp<=0 or e.id in skip:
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

func weapons(g,dt,aim,shoot):
	for i in 5:
		cooldown[i] -= dt
	target = nearest(pos,555)
	if aim!=Vector2.ZERO:
		face = aim.normalized()
	elif target and shoot:
		face = pos.direction_to(target.pos)
	elif speed.length_squared()>0:
		face = speed.normalized()
	if not shoot or (not target and aim==Vector2.ZERO):
		return
	if cooldown[0]<=0:
		var gun = gear.equipped[0]
		var model = gun.model if gun else 0
		var tier = gear.rank(gun)
		var d = stats[0]
		salvos += 1
		cooldown[0] = [.155,.18,.265,.295,.48,.235][model]/(1.0+.01*stats[3])
		g.sfx(MODES[model])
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
						fire(pos+face.orthogonal()*side*(tier*28+32),face,1400,d*1.75,"slug")
			5: volley(pos,face,5 if tier>0 and salvos%(4-tier)==0 else 3,.095,880,d*.60,"drone")
		if gun and gun.get("living",false) and salvos%3==0 and target:
			for side in [-1,1]:
				fire(pos,face.rotated(side*.37),500,d*.95,"larva",false,target)
		if gear.legendary(0):
			for side in [-1,1]:
				fire(pos,face.rotated(side*.32),850,d*.55,"bolt")
	if not target:
		return
	var rack = gear.equipped[1]
	if rack and cooldown[1]<=0:
		cooldown[1] = [.86,1.05,1.42][rack.model]
		var count = (2 if rack.model==1 else 1)+gear.rank(rack)
		if gear.legendary(1):
			count *= 2
		for i in count:
			var heading = pos.direction_to(target.pos).rotated((i-(count-1)*.5)*.34)
			fire(pos,heading,610,stats[1]*[1,.68,1.5][rack.model],"bomb" if rack.model==2 else "rocket",false,target)
		g.sfx("rocket")
	for i in 3:
		var part = gear.supports[i]
		if not part or cooldown[2+i]>0:
			continue
		var p = pos+face.orthogonal()*(i*2-1)*24 if i<2 else pos
		var other = nearest(p,465)
		if not other:
			continue
		cooldown[2+i] = [.61,.88,1.05][part.model] if i<2 else [.44,.65,1.12][part.model]
		var amount = gear.power(part)
		var fx = ["needle","repair","arc"][part.model] if i<2 else ["needle","buck","spore"][part.model]
		var n = 3 if fx=="buck" else 2 if fx=="needle" else 1
		volley(p,p.direction_to(other.pos),n,.08,800,amount*(.66 if n>1 else 1),fx)

func escort(g,dt):
	if not record.enlisted():
		return
	var goal = pos-face*67+face.orthogonal()*54
	if not map.passable(goal,18) or not map.clear_ray(pos,goal,18):
		goal = pos
	var next = wing.move_toward(goal,dt*maxf(495,stats[6]+72))
	if not map.clear_ray(wing,next,14) or wing.distance_to(pos)>225:
		# Use the pilot's side of a hatch if the trailing ship clipped its jamb.
		next = pos
	wing = next
	wing_guard -= dt
	wing_cd -= dt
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
			hull = minf(stats[5],hull+4)
			burst(pos,38,"6afab4",.6,"+4")
	if wing_cd<=0:
		wing_cd = [.32,.46,.84][id]
		volley(wing,wing_face,[2,1,3][id],.085,920,[11,15,32][id]*(1+.08*record.cycle),"drone")
		g.sfx("wing",720+wing.x-pos.x)

func hurt(g,amount):
	if invincible>0:
		return
	recovery = Challenge.RECOVERY[level]
	invincible = .32
	var absorb = minf(amount,shield)
	shield -= absorb
	hull = maxf(0,hull-(amount-absorb))
	g.sfx("shield" if shield>0 else "hit")
	burst(pos,48,"4ee4ff" if shield>0 else "ff5244")

func hurt_escort(g,amount):
	if not record.enlisted() or wing_guard>0:
		return
	wing_guard = .47
	wing_hp = maxf(0,wing_hp-amount)
	burst(wing,48,"ffbd50")
	if wing_hp>0:
		return
	tell(record.ROSTER[record.escort][0]+" lost in action    /    Permanent")
	record.casualty()
	g.persist()
	g.sfx("sunder")
	burst(wing,94,"ff6539",.55)

func hit(e,amount):
	if e.hp<=0:
		return
	e.hp -= maxf(1,roundf(amount))
	e.flash = .07
	e.engaged = true

func collide(g,b):
	if b.bad:
		if b.pos.distance_to(pos)<19 and invincible<=0:
			hurt(g,b.power)
			return true
		if record.enlisted() and b.pos.distance_to(wing)<20 and wing_guard<=0:
			hurt_escort(g,b.power)
			return true
		return false
	for e in enemies:
		if e.hp<=0 or b.pos.distance_to(e.pos)>e.radius+5 or e.id in b.struck:
			continue
		hit(e,b.power)
		b.struck.append(e.id)
		g.sfx("impact",720+e.pos.x-pos.x)
		if b.crit and g.options.values.damage_numbers:
			burst(e.pos,12,"ffdc71",.46,str(roundi(b.power)))
		if b.fx=="slug":
			continue
		if b.fx=="repair":
			shield = minf(stats[4],shield+1)
		if b.fx in ["bomb","spore"]:
			burst(e.pos,136,"ff9b47")
			for other in enemies:
				if other!=e and e.pos.distance_to(other.pos)<136 and map.clear_ray(e.pos,other.pos):
					hit(other,b.power*.65)
		if b.fx=="arc":
			var start = e.pos
			for i in 2+gear.rank(gear.equipped[0]):
				var other = nearest(start,228,b.struck)
				if not other:
					break
				burst(start,1,"b69bff",.16,"",other.pos)
				hit(other,b.power*.57)
				b.struck.append(other.id)
				start = other.pos
		return true
	return false

func projectiles(g,dt):
	for i in range(rounds.size()-1,-1,-1):
		var b = rounds[i]
		b.age += dt
		b.tail.append(b.pos)
		if b.tail.size()>4:
			b.tail.pop_front()
		if b.guided and b.seek.hp>0:
			b.v = b.v.lerp(b.pos.direction_to(b.seek.pos)*640,dt*9)
		b.pos += b.v*dt
		if b.age>(3.6 if b.bad else 1.16) or not map.passable(b.pos) or collide(g,b):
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
				hurt(g,beam.damage)
			if record.enlisted() and Geometry2D.get_closest_point_to_segment(wing,beam.a,beam.b).distance_to(wing)<25:
				hurt_escort(g,beam.damage)

func lock_on(g,e,dir,damage):
	var length = 0
	while length<936 and map.passable(e.pos+dir*(length+12)):
		length += 12
	beams.append({"owner":e,"a":e.pos,"b":e.pos+dir*length,"damage":damage,"time":.96,"live":false})
	g.sfx("lock",720+e.pos.x-pos.x)

func attack(g,e):
	var aim = e.aim
	var hot = e.hp<e.max*.5
	var rate = Challenge.RATE[level]/1.18
	var v = (237+map.area*13)*Challenge.SPEED[level]
	var power = (9+map.area*1.45)*Challenge.DAMAGE[level]*(1+.07*mini(10,record.cycle))
	var index = e.phase
	e.phase += 1
	if e.boss:
		e.cd = (.92 if hot else 1.3)/rate
		if index%3==2:
			for angle in ([-.5,0,.5] if map.area==Sector.COURT else [0]):
				lock_on(g,e,aim.rotated(angle),power*2)
		elif map.area==Sector.CINDER or index%3==1:
			var spokes = 20 if hot else 13
			for j in spokes:
				fire(e.pos,aim.rotated(j*TAU/spokes+index*.32),v*.8,power,"flak",true)
		else:
			for scale in [1.0,.64]:
				volley(e.pos,aim,9 if hot else 6,.19,v*scale,power,"shard",true)
	elif e.elite:
		e.cd = (1.1 if hot else 1.48)/rate
		if index%3==2:
			lock_on(g,e,aim,power*1.9)
		else:
			volley(e.pos,aim,7 if hot else 5,.18,v,power,"shard",true)
	else:
		e.cd = [1.51,1.85,1.1,2.25,2.85][e["class"]]/rate
		match e.kind:
			"rail": lock_on(g,e,aim,power*1.5)
			"heavy": volley(e.pos,aim,5,.16,v*.84,power,"flak",true)
			"weaver": volley(e.pos,aim,3,.18,v,power,"shard",true)
			_: fire(e.pos,aim,v*1.1,power,"tracer",true)
	g.sfx("turret",720+e.pos.x-pos.x)

func patrol(g,e,dt):
	e.flash -= dt
	e.age += dt
	var dist = e.pos.distance_to(pos)
	if dist>695 or not map.clear_ray(e.pos,pos):
		e.engaged = false
		e.pos = map.slide(e.pos,e.pos.direction_to(e.home)*minf(65*dt,e.pos.distance_to(e.home)),e.radius)
		return
	if not e.engaged:
		e.engaged = true
		if e.elite:
			g.sfx("arrival")
		e.cd = maxf(e.cd,.73)
	var goal = wing if record.enlisted() and e.phase%4==2 and map.clear_ray(e.pos,wing) else pos
	if level>=2 and goal==pos:
		goal += speed*.21
	e.aim = e.pos.direction_to(goal)
	e.tilt = Vector2.DOWN.angle_to(e.aim)/(.31 if e.elite else 1.0)
	var offset = 0 if e.kind=="dive" else 265 if e.elite else 212
	var rate = 224 if e.kind=="dive" else 56 if e.boss else 97
	var dir = e.pos.direction_to(pos)
	var motion = dir*clampf((dist-offset)/88,-.85,1)
	motion += dir.orthogonal()*sin(e.age*1.7+e.home.x)*.57
	for other in enemies:
		if e==other:
			continue
		if e.pos.distance_squared_to(other.pos)<pow(e.radius+other.radius+22,2):
			motion -= e.pos.direction_to(other.pos)*.86
	e.pos = map.slide(e.pos,motion.limit_length()*rate*dt,e.radius)
	if dist<e.radius+16:
		hurt(g,14*Challenge.DAMAGE[level])
	if record.enlisted() and e.pos.distance_to(wing)<e.radius+11:
		hurt_escort(g,10*Challenge.DAMAGE[level])
	e.cd -= dt
	if e.cd<=0 and dist<615:
		attack(g,e)

func loot(g,drop,p):
	var name = gear.title(drop)
	var dst = gear.free_slot()
	var note = "  /  Stash" if dst>=gear.RESERVE else ""
	if not gear.collect(drop):
		name += "  /  Sold +%d"%gear.price(drop)
	elif dst<0:
		name += "  /  Queued"
	burst(p,28,gear.COLORS[drop.tier],1.6,name+note)
	g.sfx("loot")

func supply(g,site):
	if record.taken.has(site.id):
		return
	record.taken[site.id] = true
	map.sites.erase(site)
	gear.scrap += 21
	var item = gear.roll(gear.priority_slot,2 if randf()<.25 else 1)
	item.level = record.parts_level()
	loot(g,item,site.pos)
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
		loot(g,gift,pos)
	g.sfx("recover")
	g.persist()
	return true

func defeat(g,e):
	record.taken[e.id] = true
	var value = (125 if e.boss else 50 if e.elite else 5)*(2 if gear.legendary(7) else 1)
	gear.scrap += value
	if gear.reward(roundi((47 if e.boss else 20 if e.elite else 4)*Challenge.XP[level]))>0:
		refresh()
		g.sfx("up")
	if gear.legendary(3):
		shield = minf(shield+5,stats[4])
	if gear.legendary(5):
		hull = minf(hull+2,stats[5])
	charge = maxf(0,charge-.48)
	burst(e.pos,e.radius*1.7,"ff833c",.38)
	burst(e.pos+Vector2(0,34),6,"ffd28c",.8,"+%d"%value)
	g.sfx("rupture" if e.elite else "blast",720+e.pos.x-pos.x)
	if e.elite or randf()<.105+minf(.065,stats[7]*.00024):
		var slot = gear.priority_slot if e.elite else -1
		var item = gear.roll(slot,3 if e.boss else 2 if e.elite else -1)
		item.level = mini(10,record.parts_level()+int(e.elite))
		loot(g,item,e.pos)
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
	g.persist()

func tick(g,dt,v,aim,shoot):
	notice_time -= dt
	invincible -= dt
	recovery -= dt
	blink -= dt
	dash = maxf(0,dash-dt)
	charge = maxf(0,charge-dt)
	for i in range(sparks.size()-1,-1,-1):
		sparks[i].time -= dt
		if sparks[i].time<=0:
			sparks.remove_at(i)
	steer(v,dt)
	if map.area==0:
		if speed!=Vector2.ZERO:
			face = speed.normalized()
		wing = pos+Vector2(-80,60)
		return
	if recovery<=0:
		shield = minf(stats[4],shield+dt*Challenge.REGEN[level]*(1.75 if gear.legendary(4) else 1.0))
	weapons(g,dt,aim,shoot)
	escort(g,dt)
	for e in enemies:
		if e.hp>0:
			patrol(g,e,dt)
	projectiles(g,dt)
	for i in range(enemies.size()-1,-1,-1):
		var e = enemies[i]
		if e.hp<=0:
			enemies.remove_at(i)
			defeat(g,e)
