extends RefCounted

# Flight passives brought back through a stargate fire in the pilot's local
# frame. Their counters belong to this expedition, never to the saved part.
const Bio = preload("res://world/biology.gd")
const Relics = preload("res://world/relics.gd")
const Affix = preload("res://world/affixes.gd")
const Signature = preload("res://world/trophies.gd")
const Bellwire = preload("res://world/bellwire.gd")
var mastery = preload("res://world/explore_mastery.gd").new()
var traits = Affix.new()
var relics = Relics.new()
var power = []
var streak = 0
var chain_time = 0.0
var overdrive = 0.0
var criticals = 0
var kills = 0
var missiles = 0
var shell = 0.0
var brood = 0
var living = []

func inspect(run):
	var gear = run.gear
	var parts = gear.equipped+gear.supports
	traits.fit(parts)
	mastery.fit(parts)
	living.clear()
	for part in parts:
		living.append(Bio.grade(part))
	brood = living.size()-living.count(0)
	power.clear()
	for id in Relics.NAMES.size():
		power.append(relics.power(run,id,0))
	power[5] += relics.power(run,5,1)

func tick(run,dt,g=null):
	mastery.tick(run,dt,g)
	shell = maxf(0,shell-dt)
	chain_time = maxf(0,chain_time-dt)
	overdrive = maxf(0,overdrive-dt)
	relics.tick(dt)
	if traits.active[Affix.ANCHOR] and run.map.area:
		var before = traits.idle
		traits.idle = before+dt if run.speed.length_squared()<324 else 0
		if before<.7 and traits.idle>=.7:
			signal_trait(run,Affix.ANCHOR)

func signal_trait(run,id):
	run.burst(run.pos-Vector2(0,34),20,Affix.COLORS[id],.66,Affix.NAMES[id])

func graze(run,g,b):
	if b.has("passed") or run.invincible>0:
		return
	var offset = b.pos-run.pos
	if offset.length_squared()>52*52 or offset.dot(b.v)<=0:
		return
	b.passed = true
	g.sfx("flyby",720+offset.x*11,clampf(b.v.length()/325,.8,1.18))
	var n = traits.active[Affix.SLIPSTREAM]
	if n:
		traits.grazes += 1
		if traits.grazes>=4:
			traits.grazes = 0
			overdrive = maxf(overdrive,1+.5*n)
			signal_trait(run,Affix.SLIPSTREAM)

func damage(run,b,e):
	var bonus = 0.0
	var grade = traits.active
	if b.has("primary"):
		if grade[Affix.LUNGE] and run.pos.distance_to(e.pos)<=260:
			bonus += .35+.1*grade[Affix.LUNGE]
		if grade[Affix.ANCHOR] and traits.idle>=.7:
			bonus += .25+.1*grade[Affix.ANCHOR]
	elif grade[Affix.CULL] and b.has("missile") and e.hp<=e.max*.35:
		bonus = .35+.15*grade[Affix.CULL]
	return mastery.damage(run,b,e,b.power*(1+bonus))

func flare(run,id):
	if relics.last!=id or relics.last_time<=0:
		run.burst(run.pos-Vector2(0,34),20,Relics.HUE,.66,Relics.NAMES[id])
		relics.last = id
		relics.last_time = 1.9

func repair(run,amount):
	if run.hull<=0:
		return
	var before = run.hull
	run.hull = minf(run.stats[5],before+amount)
	if run.hull>before:
		run.burst(run.pos,24,"a6f575",.49,"+%d"%ceili(run.hull-before))

func hatch(run,count,damage):
	var e = run.nearest(run.pos,580)
	if not e:
		return
	var aim = run.pos.direction_to(e.pos)
	for i in count:
		run.fire(run.pos,aim.rotated((i-(count-1)*.5)*.49),515,damage,"larva",false,e)

func pulse(run):
	mastery.pulse(run)
	if run.gear.core==0:
		run.shield = minf(run.stats[4],run.shield+40)
		run.volley(run.pos,run.face,8,TAU/8,693,run.stats[0]*2,"arc")
	# Wing and rear living parts answer the area command in free flight.
	for i in [8,9]:
		if living[i]:
			hatch(run,3+living[i],run.gear.power(run.gear.supports[i-8]))
	if living[10]:
		run.fire(run.pos,-run.face,145,35+10*living[10],"spore")
	if power[4]:
		run.volley(run.pos,-run.face,power[4],.21,820,run.gear.power(run.gear.supports[2])*.67,"buck")
		flare(run,4)
	if power[5]:
		run.shield = minf(run.stats[4],run.shield+power[5])
		flare(run,5)

func dash(run,g):
	mastery.dash(run)
	Bellwire.explore(run,g)
	var salvo = traits.active[Affix.SALVO] if run.gear.equipped[1] else 0
	if run.gear.core!=1 and not living[6] and not power[0] and not salvo:
		return
	# Firing a newly equipped Crosswind is an intentional attack, just as
	# a pulse or manual salvo is. A standard dash leaves the approach quiet.
	run.safe_entry = false
	if run.gear.core==1:
		run.dash *= .75
		for side in [-1,1]:
			var p = run.pos+run.dashed.orthogonal()*26*side
			if run.map.clear_ray(run.pos,p):
				run.fire(p,run.dashed,1400,run.stats[0]*1.7,"slug")
	if living[6]:
		run.volley(run.pos,-run.dashed,3,.57,145,35+10*living[6],"spore")
	if salvo:
		var mark = run.nearest(run.pos,625)
		if mark:
			var fx = "bomb" if run.gear.equipped[1].has("vault") else "rocket"
			for i in salvo+1:
				run.fire(run.pos,run.dashed.rotated((i-salvo*.5)*.42),780,run.stats[1]*.76,fx,false,mark).missile = true
			signal_trait(run,Affix.SALVO)
	if power[0]:
		var e = run.nearest(run.pos,625)
		for i in power[0]:
			var ray = run.dashed.rotated((i-(power[0]-1)*.5)*.67)
			run.fire(run.pos,ray,675,run.stats[0]*.72,"rocket",false,e)
		flare(run,0)
		g.sfx("rocket")

func salvo(run):
	mastery.salvo(run)
	if living[0] and run.salvos%3==0:
		hatch(run,2,run.stats[0]*(.35+.12*living[0]))
	if living[3] and run.shield<=0:
		run.cooldown[0] /= 1.3+.1*living[3]
	if run.gear.core==4 and run.salvos%4==0:
		run.volley(run.pos,run.face,3,.22,954,run.stats[0]*.96,"arc")
	if run.gear.core==5 and run.salvos%5==0:
		hatch(run,2,run.stats[0]*(1+.12*brood))
	if power[7] and run.salvos%4==0:
		var bolt = run.fire(run.pos,run.face,1030,run.stats[0]*.86,"arc")
		bolt.jumps = power[7]
	if overdrive>0:
		run.cooldown[0] *= .58

func arm_missile(run, shot):
	shot.missile = true
	var rack = run.gear.equipped[1]
	if Signature.fitted(rack,1) and missiles%2==1:
		shot.fx = "bomb"
		shot.radius = 126+24*run.gear.rank(rack)

func rack(run):
	missiles += 1
	mastery.rack(run)
	if run.gear.airframe==2 and missiles%3==0:
		for side in [-1,1]:
			run.fire(run.pos,run.face.rotated(side*.35),728,run.stats[1]*.7,"rocket",false,run.target).missile = true
	if run.gear.core==2:
		run.cooldown[1] /= 1.6

func fracture(run):
	mastery.fracture(run)
	if living[4] and shell<=0:
		shell = 4.0
		hatch(run,4+living[4],run.stats[4]*.35)
	if power[9]:
		# Mark shots expired. Their array cannot be resized during hit testing.
		for b in run.rounds:
			if b.bad and run.pos.distance_to(b.pos)<=power[9]:
				b.age = 10
		run.burst(run.pos,power[9],"ce94ff",.26,"",null,"pulse")
		flare(run,9)

func rescue(run,g):
	traits.grazes = 0
	var n = traits.active[Affix.REPRIEVE]
	if n and not traits.spent and run.hull<=run.stats[5]*.3:
		traits.spent = true
		run.hull = minf(run.stats[5],run.hull+28+12*n)
		if run.gear.equipped[6] and run.gear.equipped[6].has("vault"):
			run.volley(run.pos,run.face,8,TAU/8,145,35+10*n,"spore")
		signal_trait(run,Affix.REPRIEVE)
	if power[3] and not relics.rescued and run.hull<=0:
		relics.rescued = true
		run.hull = ceilf(run.stats[5]*power[3]*.01)
		run.invincible = 2
		flare(run,3)
		g.sfx("recover")

func fragments(run,b,id,count,speed,scale,fx):
	# The blast has already paid its direct damage. Its outward spray is
	# for the surrounding pack, even on targets larger than the spray.
	for i in count:
		var ray = Vector2.from_angle(i*TAU/count+b.age)
		var piece = run.fire(b.pos,ray,speed,b.power*scale,fx)
		piece.struck.append(id)

func impact(run,b,id):
	if b.crit and living[2]:
		criticals += 1
		var faster = overdrive>0 and run.gear.equipped[2].has("vault")
		if criticals%(3 if faster else 6)==0:
			repair(run,1+living[2])
	if b.fx=="bomb" and living[1]:
		fragments(run,b,id,6,759,.29,"spine")
	if b.fx=="bomb" and power[1]:
		fragments(run,b,id,power[1],662,.16,"buck")
	if b.crit and power[2]:
		relics.charge += 1
		if relics.charge>=5:
			relics.charge = 0
			mastery.recharge(run,.01*power[2])
			flare(run,2)

func kill(run,e):
	var n = traits.active[Affix.WILDFIRE]
	if n and not e.boss:
		traits.kills += 1
		if traits.kills>=5:
			traits.kills = 0
			var count = 6+2*n
			run.volley(e.pos,run.face,count,TAU/count,634,run.stats[0]*.93,"pellet")
			signal_trait(run,Affix.WILDFIRE)
	if power[8]:
		streak = streak+1 if chain_time>0 else 1
		chain_time = 3.0
		if streak%10==0:
			overdrive = power[8]
			flare(run,8)
	if living[5]:
		repair(run,living[5])
	if brood>=2:
		kills += 1
		if kills%8==0:
			hatch(run,brood+1,run.stats[0]*.8)
			if brood>=4:
				repair(run,12)

func collect(run):
	mastery.collect(run)
	var n = traits.active[Affix.SCAVENGER]
	if n and mastery.recharge(run,.1+.1*n):
		signal_trait(run,Affix.SCAVENGER)
	if living[7]:
		repair(run,6+2*living[7])
	if power[6] and run.charge>0:
		run.charge = maxf(0,run.charge-power[6])
		flare(run,6)
