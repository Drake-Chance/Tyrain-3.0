extends RefCounted

const Sweep = preload("res://world/sweep.gd")
var sweep = Sweep.new()
const Textures = preload("res://world/textures.gd")
const Routes = preload("res://routes.gd")
const Challenge = preload("res://world/difficulty.gd")
const ART = "res://assets/carriers.png"
const NAMES = ["Rook","Crucible","Silkworm"]
const Bio = preload("res://world/biology.gd")
const HINTS = ["Sweep the gaps between gun bursts.","Dodge the converging fire lanes.","Break the seeker lock with a reversal."]
const SIGNS = ["Crossfire","Thermal lances","Swarm missiles"]
const TINT = [Color("4fe8f8"),Color("ff912c"),Color("ed79ff")]
const ORDERS = ["Disable three engines","Silence the deck guns","Break the command tower"]
const TARGETS = ["ENGINES","TURRETS","BRIDGE"]
const OUTLETS = [[-96,0,96],[-110,0,110],[-91,0,91]]
const SUMMIT = [Vector2(0,-111),Vector2(0,-136),Vector2(0,-139)]
const CENTER_Y = [-166,327,419]
const PYLONS = [[0,1],[1,2],[2,0]]
const ESCORT = ["V","D","X","H","L","S","W","R"]
const LIMIT = 210
const SCALE = .90
var pending = -1
var active = -1
var phase = 0
var beat = 0
var center = Vector2.ZERO
var interval = 0.0
var salvo = 0
var next_wing = 0.0
var countdown = 0.0
var parts = []
var destroyed = []
var sinking = 0.0
var explosions = 0
var last_warning = false

static func sprite(c,id,p,s,tint=Color.WHITE):
	var extent = Vector2(512,1024)*s
	var source = Rect2(id*512+2,1,508,1022)
	c.draw_texture_rect_region(Textures.fetch(ART),Rect2(p-extent*.5,extent),source,tint)

func begin(game):
	active = pending if not game.drill.active and not game.school.active else -1
	if not game.drill.active:
		pending = -1
	parts.clear()
	destroyed.clear()
	sweep = Sweep.new()
	if active<0:
		return
	game.sector = active
	game.frontier.pending = -1
	game.pending_secret = false
	game.pending_story = false
	phase = 0
	interval = 2.7
	salvo = 0
	beat = 0
	countdown = 0
	next_wing = 0.0
	sinking = 0
	explosions = 0
	last_warning = false
	center = Vector2(720,-1430)
	Textures.request([ART,game.TERRAIN[active]])

func setup(game):
	# Surface positions remain attached to the same landscape even if the
	# pilot destroys the engines early and catches the carrier in a new place.
	var field = game.field
	field.planes.clear()
	field.targets.clear()
	for i in 11:
		field.add_plane(0,i)
		var plane = field.planes.back()
		plane.last = i==10
		plane.first = i==0
		plane.base += 854
		plane.sites = plane.sites.filter(func(s): return s.kind!="relay" and s.kind!="cache")
	field.position_planes(0)
	game.wave = 7
	game.field.radio("%s    /    Intercept before the jump"%NAMES[active])
	game.toast_time = 0
	create_targets(game)

func create_targets(game):
	parts.clear()
	salvo = 0
	interval = 1.4
	for i in 3-phase:
		var offset = SUMMIT[active]
		if phase==0:
			offset = Vector2(OUTLETS[active][i],444 if i==1 else 425)
		elif phase==1:
			offset = Vector2((2*i-1)*137,-47)
		var hp = roundi([5260,10300,31900][phase]*(1+.16*active)*Challenge.HULL[game.difficulty])
		var part = game.spawn_enemy("heavy")
		part.kind = "deck"
		part.deck = phase
		part.port = i
		part.offset = offset*SCALE
		part.pos = center+part.offset
		part.radius = [36,51,69][phase]
		part.hp = hp
		part.max = hp
		part.cd = 1.2+i*.8
		part.design = PYLONS[active][mini(i,1)]
		parts.append(part)

func placement(game,dt):
	var t = game.elapsed
	var throttle = clampf((t-4)/7,0,1)
	var x = 720+throttle*(306*sin(t*(.20+.027*active))+94*sin(t*.48))
	center.x = x
	center.y = move_toward(center.y,CENTER_Y[phase],dt*(107 if phase==0 else 154))
	for part in parts+destroyed:
		part.pos = center+part.offset
		if part.hp<=0:
			continue
		part.age += dt
		part.flash -= dt
		if part.pos.y<118 or countdown>0:
			continue
		part.cd -= dt*Challenge.RATE[game.difficulty]
		if phase==1 and part.cd>.55:
			part.tilt = Vector2.DOWN.angle_to(part.pos.direction_to(game.pilot))
		if part.cd<=0 and phase==1:
			deck_fire(game,part)

func covers(point):
	var relative = (point-center).abs()
	# Do not let a ground gun fire through the hull or intercept a shot
	# meant for a hardpoint. Narrow the shadow near the nose and tail.
	var span = clampf(231-.33*maxf(0,relative.y-210),120,231)
	return relative.y<448 and relative.x<span

func deck_fire(game,part):
	var aim = part.tilt
	match part.design:
		0:
			game.fan(part,7,aim,291,.154,12)
			game.sfx("turret")
		1:
			for side in [-1,1]:
				game.shoot(part.pos,Vector2.DOWN.rotated(aim+.31*side)*272,16,true,false,"seeker")
			game.sfx("rocket")
		2:
			game.warning_beam(part,clampf(game.pilot.x,72,1368))
	part.cd = [2.4,2.65,3.9][part.design]

func barrage(game):
	var intact = parts.filter(func(p): return p.hp>0)
	if intact.is_empty():
		return
	var part = intact[salvo%intact.size()]
	var aim = Vector2.DOWN.angle_to(part.pos.direction_to(game.pilot))
	if phase==0:
		for motor in intact:
			var angle = Vector2.DOWN.angle_to(motor.pos.direction_to(game.pilot))
			game.fan(motor,3,angle,238+active*22,.34,12)
	elif active==0:
		game.fan(part,11,aim,285,.185,12)
		if phase==2:
			game.fan(part,8,aim+.105,205,.26,14)
	elif active==1:
		var x = game.pilot.x
		if salvo%2==0:
			game.warning_beam(part,x)
			if phase==2:
				for side in [-1,1]:
					if x+side*176>36 and x+side*176<1404:
						game.warning_beam(part,x+side*176)
		else:
			for side in [-1,1]:
				game.fan(part,6,aim+.56*side,303,.154,14)
	else:
		for i in range(-2,3):
			game.shoot(part.pos,Vector2.DOWN.rotated(aim+i*.33)*235,13,true,false,"seeker")
		if phase==2:
			game.fan(part,19,salvo*.15,224,TAU/19,13)
	game.sfx("turret" if active==0 or phase==0 else "rocket")
	salvo += 1
	interval = [2.12,2.39,1.31][phase]
	if phase==2 and part.hp<part.max*.43:
		interval *= .78

func escort(game):
	var i = (beat+active*2)%ESCORT.size()
	var lane = [801,366,1024,608,931,745,423,790][i]
	var mirror = 1 if beat%2==0 else -1
	for unit in Routes.formation(ESCORT[i],lane,mirror):
		game.spawn_enemy(unit[0],unit[1],unit[2],unit[3])
	if beat%4==2:
		game.spawn_enemy(["bomber","guard","rail"][active],720+410*mirror)
	beat += 1
	next_wing = game.elapsed+maxf(3.35,5.4-.42*game.difficulty-.31*phase)

func tick(game,dt):
	if countdown>0:
		countdown -= dt
		if countdown<=0:
			phase += 1
			create_targets(game)
			game.field.radio(ORDERS[phase])
			game.sfx("alarm")
	placement(game,dt)
	sweep.tick(game,dt)
	if game.elapsed>=next_wing:
		escort(game)
	if not last_warning and game.elapsed>=LIMIT-30:
		last_warning = true
		game.field.radio("Jump in 30 seconds    /    Finish the hunt")
		game.sfx("alarm")
	if countdown>0 or absf(center.y-CENTER_Y[phase])>64:
		return
	interval -= dt*Challenge.RATE[game.difficulty]
	if interval<=0:
		barrage(game)

func defeated(game,e):
	parts.erase(e)
	destroyed.append(e)
	game.beams = game.beams.filter(func(b): return not is_same(b.owner,e))
	game.score += [2400,4200,12500][phase]*game.multiplier()
	game.gear.scrap += 35
	game.explode(e.pos,123+phase*26,e,true)
	game.sfx("rupture")
	if parts.is_empty():
		sweep.active = false
		game.shots = game.shots.filter(func(b): return not b.bad)
		game.beams.clear()
		if phase<2:
			game.bank_chip((active+phase)%4)
			game.pulse_charge = game.pulse_cost
			game.field.radio("Section down    /    Chip secured    /    Pulse ready")
			countdown = 1.3
		else:
			game.immune = 4
			game.hull = maxf(1,game.hull)
			game.enemies.clear()
			game.shots.clear()
			game.fleet.ending = true
			game.field.alert = 0
			game.toast_time = 0
			game.release_controls()
	game.persist()

func finale(game,dt):
	sinking += dt
	center.y += dt*(62+sinking*91)
	for part in destroyed:
		part.pos = center+part.offset
	if sinking>.098*explosions and explosions<24:
		var p = Vector2(cos(5.2*explosions)*159,180-explosions*26)
		game.explode(center+p,115+explosions%5*24)
		if explosions%4==0:
			game.sfx("rupture")
		explosions += 1
	game.update_effects(dt)
	if sinking>2.9:
		game.finish(true)

func hud(game):
	if game.fleet.ending:
		game.middle(684,46,"CARRIER DISABLED",22,game.GREEN,true)
		return
	if sweep.jam>0:
		game.middle(186,74,"SHIELD JAM    %.1fs"%sweep.jam,14,game.ORANGE,true)
	var clock = maxi(0,ceili(LIMIT-game.elapsed))
	var shade = TINT[active]
	game.middle(687,31,"%s   /   %s    •    %d:%02d"%[NAMES[active].to_upper(),TARGETS[phase],clock/60,clock%60],18,game.RED if clock<=30 else game.ICE,true)
	for i in 3-phase:
		var part = parts.filter(func(e): return e.port==i)
		var w = 458.0/(3-phase)
		var fraction = 0.0 if part.is_empty() else float(part[0].hp)/part[0].max
		game.meter(458+i*w,45,w-7,fraction,shade,9)

func draw(game):
	var dim = clampf(1-maxf(0,sinking-1.05)*.75,0,1)
	var shade = TINT[active]
	sprite(game,active,center+Vector2(35,56),SCALE,Color("02041299",dim*.58))
	sprite(game,active,center,SCALE,Color(.93,.94,1,dim))
	for part in destroyed:
		if part.pos.y> -80 and part.pos.y<970:
			draw_wreck(game,part,dim)
	for part in parts:
		var p = part.pos
		if p.y< -100:
			continue
		if part.deck==0:
			var length = 66 if game.options.values.reduced_motion else 62+13*sin(game.elapsed*31+part.port*2)
			game.halo(p,62,Color(shade,.91))
			game.draw_line(p,p+Vector2(0,length),Color(shade,.47),18)
			game.draw_line(p,p+Vector2(0,length*.71),Color(game.ICE,.78),6)
		if part.deck==1:
			game.fleet.paint(game,part)
		if part.deck==2:
			game.halo(p,146,Color(shade,.42))
			game.ring(p.x,p.y,48,shade,2)
		if part.flash>0 and not game.options.values.low_flash:
			game.halo(p,part.radius*1.5,Color(game.ICE,.87))
		for i in 4:
			var angle = PI*.5*i+.28
			game.draw_arc(p,part.radius+6,angle,angle+1.02,16,game.INK,6,true)
			game.draw_arc(p,part.radius+6,angle,angle+1.02,16,game.ORANGE,2.5,true)
		if part.deck!=1:
			game.meter(p.x-39,p.y-part.radius-16,78,float(part.hp)/part.max,shade,6)
	sweep.draw(game)

func draw_wreck(game,part,dim):
	var p = part.pos
	game.draw_circle(p,part.radius,Color("100e16",dim*.92))
	for j in 9:
		var r = Vector2.from_angle(j*2.4)*(.7+.21*sin(j*2.4))*part.radius
		game.draw_circle(p+r,part.radius*.25,Color("241b1d",dim))
		var glow = .55 if game.options.values.low_flash else .68+.25*sin(game.elapsed*4+j)
		game.halo(p+r*.65,23,Color("fc7735",dim*glow))
