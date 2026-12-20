extends RefCounted

const Textures = preload("res://world/textures.gd")
const ART = "res://assets/guardians.png"
const DEPTHS = "res://assets/depths.png"
const NAMES = ["Undertemple","Iron Hollow","Amethyst Choir"]
const WARDENS = ["Abyssal crab","Cinder drake","Oracle"]
const HINTS = ["Slip through the gaps in the tide.","Keep moving out of the molten circles.","Cross the laser sights before they fire."]
const TINT = [Color("4fffe0"),Color("ff995a"),Color("fd92ff")]
const LIMIT = 90
const CORE = -1
var pending = -1
var active = -1
var gate = Vector2.ZERO
var life = 0.0
var found = false
var core = null
var seals = []
var vents = []
var phase = 0
var broken = 0
var cycle = 0
var volley = 0.0
var hazard = 0.0
var ending = 0.0

func begin(game):
	active = pending if pending in range(3) and game.gear.vaults[pending] and not game.drill.active and not game.school.active else -1
	if not game.drill.active:
		pending = -1
	gate = Vector2.ZERO
	life = 0
	found = false
	core = null
	seals.clear()
	vents.clear()
	phase = 0
	broken = 0
	cycle = 0
	volley = 2.5
	hazard = 4.5
	ending = 0
	if active>=0:
		game.pending_story = false
		game.pending_secret = false
		game.frontier.pending = -1
		game.siege.pending = -1
		game.hive.pending = false
		game.command.pending = 0
		game.sector = active

func reveal(game,pos):
	# Leave room to turn back even if the final objective was behind the pilot.
	gate = Vector2(clampf(pos.x,106,1334),clampf(pos.y,175,565))
	life = 10.0
	game.field.radio("All six destroyed    /    Fly through the gold ring")
	game.sfx("secret")

func claim(game,dt):
	if life<=0:
		return
	life -= dt
	gate.y = minf(758,gate.y+dt*57)
	if gate.distance_to(game.pilot)<=69:
		life = 0
		found = true
		game.gear.vaults[game.sector] = true
		game.field.radio("Vault unlocked    /    "+NAMES[game.sector])
		game.sfx("secret")
		game.burst(gate,game.Field.AMBER,44)
		game.persist()
	elif life<=0:
		game.field.radio("Signal lost    /    Destroy all six next flight")

func portal(c):
	var tint = c.Field.AMBER
	var t = c.elapsed if not c.options.values.reduced_motion else 0.0
	c.halo(gate,144,tint)
	c.draw_circle(gate,60,Color("111523be"))
	c.ring(gate.x,gate.y,61,tint,3)
	c.ring(gate.x,gate.y,69,Color(tint,.68),1.6)
	for i in 6:
		var angle = TAU*i/6+t*.95
		c.draw_arc(gate,53,angle,angle+.65,22,c.ICE,4,true)
		c.draw_circle(gate+Vector2.from_angle(angle)*69,5,tint)
	c.middle(gate.x,gate.y-2,"VAULT",15,tint,true)
	c.middle(gate.x,gate.y+22,"%.1fs"%life,17,c.ICE,true)

func setup(game):
	game.wave = 1
	game.leg_time = 0
	game.field.planes.clear()
	game.field.targets.clear()
	Textures.request([ART,DEPTHS])
	core = spawn(game,CORE,[8450,9500,10800][active],93)
	summon(game)
	game.field.radio("Break the two seals    /    "+HINTS[active])
	game.sfx("alarm")

func spawn(game,index,hp,radius):
	var part = game.spawn_enemy("heavy")
	part.vault = index
	part.kind = "warden" if index==CORE else "seal"
	part.hp = roundi(hp*game.Challenge.HULL[game.difficulty]*[1.4,2.25,2.9,3.15][game.difficulty])
	part.max = part.hp
	part.radius = radius
	part.pos = Vector2(720,-166)
	part.cd = 2.15+.5*index
	return part

func summon(game):
	for i in 2:
		seals.append(spawn(game,i,1080+active*165,42))

func adjust(part,amount):
	if part.vault!=CORE:
		return amount
	# Gate the second phase even on a high damage critical or a charged shot.
	if seals:
		return 0
	if phase==0:
		return minf(amount,core.hp-core.max*.5)
	return amount

func defeated(game,part):
	var final = part.vault==CORE
	game.explode(part.pos,260 if final else 119,null,true)
	game.sfx("rupture" if final else "detonate")
	game.score += 9000 if final else 1800
	game.gear.scrap += 150 if final else 25
	game.base_xp += 125 if final else 35
	var xp = roundi(game.base_xp*game.Challenge.XP[game.difficulty])-game.earned_xp
	game.earned_xp += xp
	var levels = game.gear.reward(xp)
	game.levels_gained += levels
	if levels:
		game.refresh()
	game.pulse_charge = mini(game.pulse_cost,game.pulse_charge+3)
	if final:
		ending = 1.25
		vents.clear()
		game.shots.clear()
		game.beams.clear()
		game.immune = 2.0
	else:
		seals.erase(part)
		broken += 1
		if seals.is_empty():
			game.field.radio("Both seals broken    /    Fire on the guardian")
			game.drops.append({"power":"boost","pos":part.pos})
	game.queue_rewards()

func tick(game,dt):
	if ending>0:
		ending -= dt
		if game.sparks.size()<75:
			game.explode(core.pos+Vector2.from_angle(randf()*TAU)*80,92)
		return
	var t = game.elapsed
	var rate = game.Challenge.RATE[game.difficulty]
	if phase==0 and core.hp<=core.max*.5:
		phase = 1
		summon(game)
		game.field.radio("Seals restored    /    "+HINTS[active])
		game.sfx("alarm")
		hazard = 1.65
		volley = 1.0
	# Each seal moves on its own side of the guardian so it stays targetable.
	var speed = [.65,.8,.94][active]+phase*.18
	var sway = sin(t*speed)*297+sin(t*.35)*86
	var rise = sin(t*1.4)*33
	core.pos = Vector2(720+sway*minf(1,t*.55),minf(273+rise,-166+t*254))
	for seal in seals:
		var side = -1 if seal.vault==0 else 1
		var a = t*(1.3+.5*phase)+seal.vault*PI
		seal.pos = core.pos+Vector2(side*(198+57*cos(a)),62+81*sin(a))
		seal.cd -= dt*rate
		if seal.cd<=0 and core.pos.y>120:
			seal.cd = 2.7-.4*phase
			var aim = seal.pos.direction_to(game.pilot)
			for n in range(-1,2):
				game.shoot(seal.pos,aim.rotated(.23*n)*285,13,true,false,["shard","flak","tracer"][active])
	for part in game.enemies:
		part.flash -= dt
		if part.pos.distance_to(game.pilot)<part.radius+10:
			game.damage(27,part.pos-game.pilot)
	volley -= dt*rate
	if volley<=0 and core.pos.y>150:
		barrage(game)
		volley = 1.72-.33*phase
	hazard -= dt*rate
	if hazard<=0:
		pattern(game)
		hazard = [4.4,3.6,4.1][active]-.65*phase
	for marker in vents.duplicate():
		marker.time -= dt
		if marker.time<=0:
			vents.erase(marker)
			game.explode(marker.pos,marker.radius*1.75)
			game.sfx("detonate")
			if game.pilot.distance_to(marker.pos)<marker.radius+10:
				game.damage(35,marker.pos-game.pilot)

func barrage(game):
	cycle += 1
	var aim = core.pos.direction_to(game.pilot)
	var count = [3,3,4][active]+phase
	for i in range(-count,count+1):
		var ray = aim.rotated(i*[.215,.29,.16][active])
		var fx = ["shard","flak","tracer"][active]
		if i==0 and cycle%2==0:
			fx = "seeker" if active==2 else "torpedo"
		game.shoot(core.pos+ray*61,ray*(253+active*29-abs(i)*12),15,true,false,fx)
	if phase and active==1:
		game.shoot(core.pos,aim*225,21,true,false,"seeker")
	game.sfx("turret")

func pattern(game):
	match active:
		0:
			# A regular break in each group is wide enough for any airframe.
			for i in 21:
				if (i+cycle)%5 in [1,2]:
					continue
				game.shoot(Vector2(43+i*68,85),Vector2(45*sin(cycle),211+phase*39),18,true,false,"shard")
			game.sfx("fork")
		1:
			var p = game.pilot
			for n in range(-1-phase,2+phase):
				vents.append({"pos":p+Vector2(n*247,72*sin(n*1.83)),"radius":92,"time":1.24+.19*abs(n)})
			game.sfx("lock")
		2:
			for n in range(-1-phase,2+phase):
				var x = game.pilot.x+n*192
				if x>15 and x<1425:
					game.warning_beam(core,x)

func end_step(game):
	if core.hp<=0:
		if ending<=0:
			game.finish(true)
	elif game.elapsed>=LIMIT:
		game.finish(false)

func summary(game,success):
	if success:
		return game.Gear.Bio.NAMES[game.prize.slot]+"    +    "+game.Gear.Affix.NAMES[game.prize.affix]+"    /    +250 scrap"
	return "%d seals broken    /    %d%% guardian health left"%[broken,ceili(100.0*core.hp/core.max)]

static func sprite(c,n,p,width,seal=false,tint=Color.WHITE):
	var size = Vector2(width,width*(1 if seal else 1.18))
	var source = Rect2(n*512+83,643,346,344) if seal else Rect2(n*512,0,512,604)
	c.draw_texture_rect_region(Textures.fetch(ART),Rect2(p-size*.5,size),source,tint)

static func backdrop(c,n,r,y,height,tint=Color.WHITE):
	c.draw_texture_rect_region(Textures.fetch(DEPTHS),r,Rect2(n*512+2,y,508,height),tint)

func surface(game):
	var t = 0 if game.options.values.reduced_motion else game.elapsed
	backdrop(game,active,Rect2(0,0,1440,900),340-270*sin(t*.095),318,Color(.64,.67,.73))
	var tint = TINT[active]
	for i in 50:
		var pos = Vector2(fposmod(i*361.34+sin(i+t)*25,1440),fposmod(i*223.81+t*29,900))
		game.draw_circle(pos,1+i%3,Color(tint,.33))
	var p = core.pos
	for seal in seals:
		game.draw_line(p,seal.pos,Color(tint,.26),12,true)
		game.draw_line(p,seal.pos,tint,2,true)
		game.draw_circle(p.lerp(seal.pos,fposmod(t,1)),5,game.ICE)
	var scale = 272+sin(t*3)*4
	if core.hp<=0:
		scale *= maxf(.1,ending/1.25)
	sprite(game,active,p+Vector2(12,14),scale,false,Color("000714a1"))
	sprite(game,active,p,scale)
	if core.flash>0:
		game.halo(p,160,tint)
	if seals:
		game.ring(p.x,p.y,128,Color(tint,.63),2)
		for i in 6:
			var a = t+i*PI/3
			game.draw_arc(p,133,a,a+.48,15,tint,3,true)
	for part in seals:
		var loc = part.pos
		var shade = Color(1.5,1.5,1.5) if part.flash>0 else Color.WHITE
		game.halo(loc,106,tint)
		sprite(game,active,loc,99,true,shade)
		game.meter(loc.x-44,loc.y+57,88,float(part.hp)/part.max,tint,6)
	for marker in vents:
		var q = marker.pos
		game.draw_circle(q,marker.radius,Color("f53a1559"))
		game.ring(q.x,q.y,marker.radius,tint,2)
		game.ring(q.x,q.y,marker.radius*clampf(marker.time/1.24,.01,1),game.ICE,3)
		game.draw_circle(q,6,game.ICE)

func hud(c):
	var label = "%s    /    %s    •    %ds"%[WARDENS[active].to_upper(),"PHASE I" if phase==0 else "PHASE II",maxi(0,ceili(LIMIT-c.elapsed))]
	c.middle(684,30,label,18,TINT[active],true)
	c.meter(460,40,448,maxf(0,float(core.hp)/core.max),TINT[active],8)
	c.middle(684,69,"BREAK THE SEALS     %d / 2"%(2-seals.size()) if seals else "EXPOSED",15,c.ICE if seals else c.GREEN,true)
