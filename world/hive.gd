extends RefCounted

const Textures = preload("res://world/textures.gd")
const Terrain = "res://assets/hive.png"
const Swarm = "res://assets/swarm.png"
const Crown = "res://assets/empress.png"
const Challenge = preload("res://world/difficulty.gd")
const Bio = preload("res://world/biology.gd")
const Log = preload("res://world/recorder.gd")
const NAMES = ["Nursery","Spine forest","The hatchery","Royal guard","The Empress"]
const ORDERS = ["Break gold cocoons for spores","Pink thorns burst into a ring of spines",
	"Destroy green eggs before they hatch","Acid blocks passive repairs for 5 seconds","Break both green eyes to expose the heart"]
const LENGTH = [44,49,54,59,120]
const CHOICES = [
	["Bite","Main gun +50% damage","Missiles −25% damage"],
	["Fission","Missiles +80% damage","Main gun −15% damage"],
	["Symbiosis","Wing and rear damage ×2","Main gun −10% damage"],
	["Regrowth","Restore 35% hull now","Repair 12 hull on pulse"],
	["Shell","Take 24% less damage","All weapon damage −10%"],
	["Quickening","Dash recovers twice as fast","Dash restores 10 shield"],
	["Frenzy","Deal 40% more damage","Take 25% more damage"],
	["Feast","Kill to gain 3 extra hull","Living attacks hit twice as hard"]
]
const ICONS = [4,1,0,3,2,0,1,3]
const COLORS = [Color("66f9bd"),Color("ff8f58"),Color("d097ff"),Color("a6ff49"),Color("ff5199"),Color("ffcf62")]
const RADIUS = [27,46,34,39,32,34]
const HEALTH = [118,710,430,550,100,365]
const WIDTH = [83,128,106,99,113,87]
enum { MOTH, BOMBER, WISP, EGG, THORN, GOLD, EYE, HEART, CLAW }
var active = false
var pending = false
var sample = 0
var chamber = 0
var pot = 0
var cocoons = 0
var cleared = 0
var mutations = []
var deck = []
var choice = false
var selected = 0
var confirm = false
var beat = 0
var next = 0.0
var toxic = 0.0
var corrosion = 0.0
var pools = []
var heart = null
var eyes = []
var pincers = preload("res://world/pincers.gd").new()
var timed_out = false
var extracted = false

func begin(game):
	active = pending and not game.drill.active and not game.school.active
	if not game.drill.active:
		pending = false
	choice = false
	corrosion = 0.0
	heart = null
	eyes.clear()
	pincers.reset()
	pools.clear()
	mutations.clear()
	if not active:
		return
	game.siege.pending = -1
	game.frontier.pending = -1
	game.pending_secret = false
	game.pending_story = false
	game.sector = 2
	pot = 0
	cocoons = 0
	cleared = 0
	timed_out = false
	extracted = false
	deck = range(CHOICES.size())
	deck.shuffle()
	Textures.request([Terrain,Swarm,Crown])

func enter(game,index):
	game.field.planes.clear()
	game.field.targets.clear()
	game.wave = index+1
	game.leg_time = 0.0
	chamber = index
	choice = false
	game.toast_time = 0
	game.immune = 1.5
	game.restore_shield("Hive checkpoint",game.stats[4])
	game.pulse_charge = game.pulse_cost
	game.field.radio(ORDERS[index])
	next = 0
	beat = 0
	corrosion = 0
	toxic = 4.5
	if chamber==4:
		royal(game)
	game.release_controls()
	game.set_music()

func checkpoint(game):
	for drop in game.drops:
		if drop.has("item"):
			game.take_drop(drop)
	for group in [game.drops,game.enemies,game.shots,game.beams,pools,game.banners]:
		group.clear()
	game.field.alert = 0
	game.toast_time = 0
	cleared = chamber+1
	pot += 1
	game.score += 3500*cleared
	game.persist()
	game.release_controls()
	selected = 0
	confirm = false
	choice = true
	game.set_music()
	game.sfx("secret")

func choose(game):
	if not choice:
		return
	if not confirm:
		confirm = true
		game.sfx("tick")
	elif selected==2:
		choice = false
		extracted = true
		game.finish(false)
	else:
		var mutation = deck[chamber*2+selected]
		mutations.append(mutation)
		if mutation==3:
			game.restore_hull("Hive mutation",minf(game.stats[5],game.hull+.35*game.stats[5]))
		enter(game,chamber+1)
		game.sfx("dash")

func prize(game):
	cleared = 5
	pot += 2+game.difficulty
	var part = game.gear.graft(sample)
	part.level = 7+game.difficulty
	if pincers.severed==2:
		part.razor = true
	return part

func settle(game):
	if extracted or game.victory:
		game.recover_spores(pot)
		game.debrief = "%s secured    /    %d %s opened"%[quantity(pot),cocoons,"cocoon" if cocoons==1 else "cocoons"]
	else:
		game.debrief = "%d %s cleared    /    %s lost"%[cleared,"chamber" if cleared==1 else "chambers",quantity(pot)]
	if game.victory:
		game.outcome = "Empress defeated"
	elif extracted:
		game.outcome = "Extracted"
	elif timed_out:
		game.outcome = "Nest sealed"

func outgoing(amount,channel,target):
	if target==HEART and eyes:
		return 0
	if channel==Log.GUN:
		amount *= (1.5 if 0 in mutations else 1.0)*(.85 if 1 in mutations else 1.0)*(.90 if 2 in mutations else 1.0)
	if channel==Log.MISSILES:
		amount *= (.75 if 0 in mutations else 1.0)*(1.8 if 1 in mutations else 1.0)
	if channel in [Log.LEFT,Log.RIGHT,Log.AFT] and 2 in mutations:
		amount *= 2
	if channel==Log.LIVING and 7 in mutations:
		amount *= 2
	return amount*(.90 if 4 in mutations else 1.0)*(1.40 if 6 in mutations else 1.0)

func incoming(amount):
	return amount*(.76 if 4 in mutations else 1.0)*(1.25 if 6 in mutations else 1.0)

func spawn(game,type,x,y=-55,side=1):
	var unit = game.spawn_enemy("heavy",x,0,side)
	unit.kind = "hive"
	unit.species = type
	unit.pos.y = y
	unit.radius = RADIUS[type] if type<EYE else 42 if type==EYE else 62
	var base = HEALTH[type] if type<EYE else 9200 if type==EYE else 7900 if type==CLAW else 38000
	unit.hp = roundi(base*(1+.15*chamber if type<EYE else 1.0)*Challenge.HULL[game.difficulty])
	unit.max = unit.hp
	unit.cd = [1.9,1.82,2.3,3.9,4.6,9,2.8,3.4,9][type]
	return unit

func royal(game):
	heart = spawn(game,HEART,720,-180)
	heart.elite = true
	heart.boss = true
	for sign in [-1,1]:
		eyes.append(spawn(game,EYE,720+sign*156,-180,sign))
	pincers.birth(game)
	game.sfx("alarm")

# The first pass teaches each silhouette. Later chambers mix new formations
# with the previous threats and let turn speed and rear coverage matter.
func wave(game):
	var sign = 1 if beat%2==0 else -1
	var shift = posmod(beat*211+193*chamber,730)
	var x = 345+shift
	var edge = 720+sign*(408+shift%158)
	if chamber==4:
		if beat%2==0:
			for side in [-1,1]:
				spawn(game,MOTH if eyes else WISP,720+side*530,-54,side)
		else:
			spawn(game,BOMBER if eyes else EGG,edge)
		next = game.leg_time+maxf(3.2,5.4-.54*game.difficulty)
	elif beat%5==0:
		for j in range(-2,3):
			spawn(game,MOTH,x+j*106,-58-abs(j)*41,sign)
		if chamber>=2:
			spawn(game,WISP,1440-edge)
	elif beat%5==1:
		spawn(game,BOMBER,x)
		spawn(game,GOLD if beat%10==1 else EGG,edge)
		if chamber:
			spawn(game,THORN,1440-edge)
	elif beat%5==2:
		for side in [-1,1]:
			spawn(game,WISP,720+side*(200+shift%253),-55,side)
		if chamber>1:
			spawn(game,EGG,x)
	elif beat%5==3:
		for side in [-1,1]:
			for j in 3:
				spawn(game,MOTH,720+side*(225+j*133),-56-j*64,-side)
		if chamber:
			spawn(game,THORN,clampf(game.pilot.x,200,1240))
	else:
		spawn(game,EGG,edge)
		spawn(game,BOMBER,1440-edge)
		if chamber>=2:
			spawn(game,THORN,x)
	if chamber<4:
		if chamber==3 and beat%3==1:
			spawn(game,WISP,x+122,-133,sign)
		next = game.leg_time+3.2-.22*chamber-.20*game.difficulty
	beat += 1

func warn(game):
	var point = game.pilot
	var count = 3 if chamber==4 and eyes.is_empty() else 2
	var side = 1 if point.x<720 else -1
	for i in count:
		var x = point.x+side*i*226
		pools.append({"p":Vector2(x,point.y),"time":1.55+i*.14,"radius":108+game.difficulty*6})
	game.sfx("lock")
	toxic = (5.5 if chamber<4 else 4.45 if eyes else 3.35)-game.difficulty*.25

func tick(game,dt):
	corrosion = maxf(0,corrosion-dt)
	if game.leg_time>=next and (chamber==4 or game.leg_time<LENGTH[chamber]-4):
		wave(game)
	if chamber>=3:
		toxic -= dt
		if toxic<=0 and not pincers.arms.any(func(e): return e.t>=-.8 and e.t<2.1):
			warn(game)
	for pool in pools.duplicate():
		pool.time -= dt
		if pool.time<=0:
			if pool.time+dt>0:
				game.sfx("blast")
				game.burst(pool.p,COLORS[4],12)
			if pool.p.distance_to(game.pilot)<pool.radius and game.immune<=0:
				corrosion = 5.0
				game.popup(game.pilot,"CORROSION",COLORS[3])
				game.damage(42 if chamber==4 else 29,game.pilot-pool.p)
			if pool.time<-.86:
				pools.erase(pool)

func end_step(game):
	if game.leg_time<LENGTH[chamber]:
		return
	if chamber<4:
		checkpoint(game)
	else:
		timed_out = true
		game.finish(false)

func barrage(game,e,angle):
	match e.species:
		MOTH:
			game.fan(e,1 if chamber<2 else 3,angle,301,.29,13)
			e.cd = 2.1
		BOMBER:
			for side in [-1,1]:
				var path = Vector2.DOWN.rotated(angle+side*.39)
				game.shoot(e.pos+Vector2(side*38,8),path*228,21,true,false,"seeker")
			game.sfx("rocket")
			e.cd = 3.3
		WISP:
			game.fan(e,7,angle,249,.214,16)
			e.cd = 2.65
		EGG:
			for side in [-1,1]:
				spawn(game,MOTH,e.pos.x+side*45,e.pos.y,side)
			e.cd = 2.95
			game.burst(e.pos,COLORS[3])
		THORN:
			thorns(game,e)
			e.cd = 3.1
		EYE:
			if e.cycle%2==1:
				game.warning_beam(e,e.pos.x)
				game.warning_beam(e,clampf(game.pilot.x,64,1376))
			else:
				game.fan(e,9,angle,280,.154,18)
			e.cd = 3.7
		HEART:
			match e.cycle%3:
				0:
					game.fan(e,29,angle,258,TAU/29,17)
					if not eyes:
						game.fan(e,26,angle+.13,201,TAU/26,18)
				1:
					for j in range(-2,3):
						game.shoot(e.pos,Vector2.DOWN.rotated(angle+j*.38)*236,21,true,false,"seeker")
					game.sfx("rocket")
				2:
					for side in [-1,1]:
						game.fan(e,8,angle+side*.48,324,.118,17)
			e.cd = 2.75 if eyes else 1.76 if e.hp<e.max*.45 else 2.15
	e.cycle += 1

func move(game,e,dt):
	if e.species==CLAW:
		pincers.move(game,e,dt)
		return
	match e.species:
		MOTH:
			e.pos.y += dt*(163+chamber*10)
			e.pos.x = e.x+sin(e.age*2.2)*117*e.side
		BOMBER:
			e.pos.y += dt*(85 if e.age<5.1 else 180)
			e.pos.x = move_toward(e.pos.x,game.pilot.x,dt*108)
		WISP:
			e.pos.y += dt*(144+77*sin(e.age*1.6))
			e.pos.x = e.x-e.side*204*(1-cos(e.age*1.13))
		EGG,THORN,GOLD:
			e.pos.y += dt*104
		HEART:
			e.pos.y = minf(255+32*sin(e.age*1.35),e.pos.y+dt*184)
			e.pos.x = 720+sin(e.age*(.54 if eyes else .83))*366
		EYE:
			e.pos = heart.pos+Vector2(156*e.side,-4)
	if e.cd<=0 and e.pos.y>133 and e.pos.y<620 and e.species!=GOLD:
		var lead = game.pilot
		if game.difficulty>=2 and e.cycle%2==0:
			lead += game.velocity.limit_length(600)*.21
		barrage(game,e,Vector2.DOWN.angle_to(e.pos.direction_to(lead)))

func thorns(game,e):
	game.fan(e,15,game.elapsed,264,TAU/15,15)
	game.sfx("turret")

func defeated(game,e):
	if 7 in mutations and corrosion<=0:
		game.restore_hull("Hive mutation",minf(game.stats[5],game.hull+3))
	match e.species:
		CLAW:
			pincers.sever(game,e)
		EYE:
			eyes.erase(e)
			game.beams = game.beams.filter(func(b): return not is_same(b.owner,e))
			if eyes.is_empty():
				game.field.radio("Heart exposed    /    Concentrate fire")
				game.pulse_charge = game.pulse_cost
			game.sfx("rupture")
		THORN:
			if game.pulse_time<.54:
				thorns(game,e)
		GOLD:
			cocoons += 1
			pot += 1
			game.popup(e.pos,"+1 SPORE",COLORS[GOLD])
			game.sfx("loot")
		HEART:
			pools.clear()

static func sprite(c,type,p,width,shade=Color.WHITE):
	var uv = Rect2(type%3*512+1,type/3*512+1,510,510)
	var size = Vector2.ONE*width*1.28
	c.draw_texture_rect_region(Textures.fetch(Swarm),Rect2(p-size*.5,size),uv,shade)

func surface(game):
	var scroll = game.elapsed*104.0+730
	var y = fposmod(scroll,2160.0)
	var shade = [Color("b9c2d1"),Color("dfa8c0"),Color("84d6d6"),Color("ffae85"),Color("b9c2d1")][chamber]
	for base in [y-2160,y]:
		if base>900 or base+2160<0:
			continue
		var rect = Rect2(0,base,1440,2161)
		game.draw_texture_rect(Textures.fetch(Terrain),rect,false,shade)
		# Both ends of the chasm meet in shadow.
		for i in 16:
			var color = Color("130521",1-i/16.0)
			game.box(0,base+i*8,1440,8.5,color)
			game.box(0,base+2153-i*8,1440,8.5,color)
	if not game.options.values.reduced_motion:
		for i in 82:
			var t = game.elapsed
			var point = Vector2(fposmod(i*372.3,1440)+sin(i*2+t*.7)*39,fposmod(i*163.7+t*(65+i%8*17),920))
			var r = 1.2+i%3*.29
			var color = Color(COLORS[3 if i%2 else 2],.29+.21*sin(t+i))
			game.halo(point,10,color)
			game.draw_circle(point,r,color)
	pincers.shadow(game)
	if heart and (heart.hp>0 or (game.fleet.ending and game.fleet.time<1.6)):
		var p = heart.pos+Vector2(0,25)
		var size = Vector2(654,436)
		if game.fleet.ending:
			size *= 1.0-.24*game.fleet.time
		game.draw_texture_rect(Textures.fetch(Crown),Rect2(p+Vector2(25,49)-size*.5,size),false,Color("030610aa"))
		game.draw_texture_rect(Textures.fetch(Crown),Rect2(p-size*.5,size),false)
		for side in [-1,1]:
			if not eyes.any(func(e): return e.side==side):
				var spot = heart.pos+Vector2(side*156,-4)
				game.draw_circle(spot,33,Color("170b21"))
				for i in 5:
					game.halo(spot+Vector2.from_angle(i*2.38)*22,16,Color("ff5f2299"))
	if not game.fleet.ending:
		for pool in pools:
			var color = COLORS[4] if pool.time>0 else COLORS[3]
			var p = pool.p
			var r = pool.radius
			game.draw_circle(p,r,Color(color,.13 if pool.time>0 else .32))
			game.ring(p.x,p.y,r,game.INK,7)
			game.ring(p.x,p.y,r,color,3)
			if pool.time>0:
				game.ring(p.x,p.y,r*clampf(pool.time/1.55,.02,1),color,2)
				for i in 8:
					var ray = Vector2.from_angle(i*PI/4)
					game.draw_line(p+ray*(r-23),p+ray*r,color,5)
			else:
				for i in 31:
					var bubble = p+Vector2.from_angle(i*2.4)*r*.026*i
					game.halo(bubble,25,color)

func paint(game,e):
	var type = e.species
	if type==CLAW:
		pincers.paint(game,e)
		return
	var p = e.pos
	var color = COLORS[type] if type<EYE else COLORS[3] if type==EYE else COLORS[5]
	if type>=EYE:
		if type==HEART and eyes:
			game.draw_circle(p,68,Color("170428b8"))
			game.ring(p.x,p.y,69,color,3)
			for eye in eyes:
				game.draw_line(eye.pos,p+p.direction_to(eye.pos)*71,Color("cbff7299"),5,true)
			game.middle(p.x,p.y+7,"SEALED",16,game.ICE,true)
			return
		game.halo(p,94,Color(color,.36))
		for i in 4:
			var angle = PI*.5*i+game.elapsed*.24
			game.draw_arc(p,e.radius+3,angle,angle+1.10,15,color,3,true)
	else:
		var width = WIDTH[type]
		var moving = not game.options.values.reduced_motion
		if moving and type==EGG:
			width *= 1+.05*cos(e.age*7)
		if type==GOLD or type==THORN or type==EGG:
			game.halo(p,88,Color(color,.6))
		game.draw_set_transform(p,e.tilt if moving and type<EGG else 0)
		sprite(game,type,Vector2(9,16),width,Color("050312c3"))
		sprite(game,type,Vector2.ZERO,width)
		game.draw_set_transform(Vector2.ZERO)
		if type==GOLD or (type in [EGG,THORN] and e.cd<1.5):
			game.ring(p.x,p.y,width*.57,color,2)
		if type in [EGG,THORN]:
			game.draw_arc(p,width*.57,-PI/2,-PI/2+TAU*clampf(1-e.cd/(3.9 if type==EGG else 4.6),.02,1),48,color,4,true)
	if e.flash>0 and not game.options.values.low_flash:
		game.halo(p,e.radius*1.5,Color(game.ICE,.93))
	if type==EYE or (e.hp<e.max and type<6):
		game.meter(p.x-34,p.y-e.radius-18,68,float(e.hp)/e.max,color,5)

func quantity(value):
	return "1 spore" if value==1 else "%d spores"%value

func hud(game):
	if corrosion>0:
		game.middle(186,74,"PASSIVE REPAIR OFF    %.1fs"%corrosion,14,game.ORANGE,true)
	if game.fleet.ending:
		game.middle(684,46,"THE HIVE IS FALLING",22,game.GREEN,true)
		return
	var seconds = maxi(0,ceili(LENGTH[chamber]-game.leg_time))
	var title = NAMES[chamber].to_upper()
	if chamber==4:
		title = "BREAK THE EYES" if eyes else "HEART EXPOSED"
	game.middle(684,31,"%d / 5    %s     •     %ds     •     %s"%[chamber+1,title,seconds,quantity(pot).to_upper()],17,game.ICE,true)
	if chamber==4:
		game.middle(684,74,"RAZOR READY" if pincers.severed==2 else "SEVER CLAWS    %d / 2    •    RAZOR GRAFT"%pincers.severed,14,game.GREEN if pincers.severed==2 else COLORS[4],true)
		if eyes:
			for side in [-1,1]:
				var port = eyes.filter(func(e): return e.side==side)
				var health = 0.0 if port.is_empty() else float(port[0].hp)/port[0].max
				game.meter(460+113*(side+1),46,222,health,COLORS[3],9)
		else:
			game.meter(460,46,448,heart.hp/float(heart.max),COLORS[5],9)
	else:
		game.meter(460,46,448,game.leg_time/LENGTH[chamber],COLORS[3],8)
