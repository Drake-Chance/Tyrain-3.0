extends RefCounted

const Textures = preload("res://world/textures.gd")
const Challenge = preload("res://world/difficulty.gd")
const ART = "res://assets/rivals.png"
const PILOTS = ["Locke","Cinder","Flint","Finch","Morrow","Vesper"]
const COLORS = [Color("73cbff"),Color("ff7251"),Color("ffc254"),Color("69fdf3"),Color("ff85ec"),Color("b7f562")]
const ORDERS = [
	"Flank the blue shield or hit the exposed port.",
	"Cover your tail. Dodge when the line turns red.",
	"Target the ammo rack between missile salvos.",
	"Strafe the turbines between spinning volleys.",
	"Keep moving until the three beams lock.",
	"Strike the green glands before the next hatch."
]
const WEAK_X = [38,26,44,38,33,36]
const SIZE = [158,128,164,142,158,163]
const TIME = 23.0
var active = null
var trophies = []
var weak_hits = 0

static func sprite(canvas,id,center,span,tint=Color.WHITE):
	var origin = Vector2(id%3,id/3)*512
	var extent = Vector2.ONE*span
	canvas.draw_texture_rect_region(Textures.fetch(ART),Rect2(center-extent*.5,extent),Rect2(origin+Vector2.ONE*4,Vector2.ONE*504),tint)

func reset():
	active = null
	weak_hits = 0
	trophies.clear()

func encounter(game):
	if game.wave not in [2,5] or game.beat!=1 or active:
		return
	var id = game.sector*2+int(game.wave==5)
	spawn(game,id)

func spawn(game,id):
	var side = -1 if id%2 else 1
	var unit = game.spawn_enemy("heavy",720+325*side,0,side)
	unit.kind = "rival"
	unit.id = id
	unit.max = roundi((1275+id*172)*Challenge.HULL[game.difficulty]*(1.0+.13*game.difficulty))
	unit.hp = unit.max
	unit.radius = SIZE[id]*.37
	unit.weak = side
	unit.pierce = 0.0
	unit.cd = 2.25
	unit.lock = 0.0
	unit.mark = 0.0
	if id==1:
		unit.pos = Vector2(460,945)
		unit.tilt = PI
		unit.mark = clampf(game.pilot.x,210,1230)
	active = unit
	game.field.radio("Rival    /    "+PILOTS[id]+"    •    "+ORDERS[id])
	game.sfx("alarm")

func depart(game,e):
	game.enemies.erase(e)
	game.beams = game.beams.filter(func(b): return not is_same(b.owner,e))
	active = null
	game.field.radio(PILOTS[e.id]+" escaped    /    Try again next flight")

func claimed(game,e):
	active = null
	game.beams = game.beams.filter(func(b): return not is_same(b.owner,e))
	trophies.append(e.id)
	game.score += 1600*game.multiplier()+ceili(maxf(0,TIME-e.age))*60
	var fresh = not game.gear.cores[e.id]
	game.gear.cores[e.id] = true
	var payout = 70 if fresh else 120
	game.gear.scrap += payout
	var reward = game.gear.Core.NAMES[e.id]+" core    /    Builds" if fresh else "Bounty    +120 scrap"
	game.field.radio(PILOTS[e.id]+" down    •    "+reward)
	game.sfx("secret" if fresh else "rupture")
	game.persist()

func can_collide(e):
	# The ambusher tracks the player from below until the warning expires.
	return e.age<TIME and (e.id!=1 or not e.locked)

func move(game,e,dt):
	var t = e.age
	if t>=TIME:
		e.pos.y -= dt*477
		e.tilt = PI
		if e.pos.y< -65:
			depart(game,e)
		return
	e.pierce = maxf(0,e.pierce-dt)
	var d = game.difficulty
	var side = e.side
	var x = 720+side*(329*cos(t*(.57+e.id*.017))+84*sin(t*1.53))
	var y = 253+65*sin(t*1.53)
	if e.id==1:
		ambush(game,e,dt)
		return
	if e.id==0:
		# The bow shield only faces down. Rear and side fire get around it.
		y = 381+105*sin(t*.99)
	elif e.id==3:
		y = 318+141*sin(t*1.73)
	elif e.id==4 and e.lock>0:
		x = e.pos.x
		y = e.pos.y
		e.lock -= dt
	elif e.id==5:
		x += 118*sin(t*2.1)
	e.pos = e.pos.move_toward(Vector2(x,y),dt*(419 if e.id in [3,5] else 301))
	if e.cd>0 or e.pos.y<154:
		return
	e.weak *= -1
	var aim = Vector2.DOWN.angle_to(e.pos.direction_to(game.pilot))
	match e.id:
		0:
			game.fan(e,5+2*int(d>=2),aim,272,.24,13)
			if d>0:
				game.shoot(e.pos,Vector2.DOWN.rotated(aim)*321,15,true,false,"torpedo")
			e.cd = 2.28
		2:
			for sign_x in [-1,1]:
				var barrel = e.pos+Vector2(49*sign_x,30)
				for n in (2 if d>=2 else 1):
					var v = Vector2.DOWN.rotated(aim+sign_x*(.24+n*.24))
					game.shoot(barrel,v*257,15,true,false,"seeker" if n==0 else "torpedo")
			game.sfx("rocket")
			if d>0:
				game.fan(e,3,aim,313,.16,11)
			e.cd = 2.58
		3:
			for sign_x in [-1,1]:
				for i in 4:
					var angle = PI*.5*i+sign_x*(t*.74)
					game.shoot(e.pos+Vector2(33*sign_x,0),Vector2.DOWN.rotated(angle)*233,12,true,false,"shard")
			if d>0 and e.cycle%2==0:
				game.fan(e,3,aim,259,.17,12)
			e.cd = 1.43
		4:
			var mark = clampf(game.pilot.x,207,1233)
			for i in [-1,0,1]:
				game.warning_beam(e,mark+165*i)
			if d>0:
				game.fan(e,6,aim,253,.28,13)
			e.lock = 1.49
			e.cd = 3.54
		5:
			if e.cycle%2==0:
				for sign_x in [-1,1]:
					var hatch = game.spawn_enemy("dive",e.pos.x+76*sign_x,0,sign_x)
					hatch.pos.y = e.pos.y
					hatch.cd = .69
					hatch.hp = roundi(hatch.hp*.62)
			else:
				game.fan(e,10,aim,229,TAU/10,14)
				if d>0:
					for s in [-1,1]:
						game.shoot(e.pos,Vector2.DOWN.rotated(aim+s*.54)*285,13,true,false,"seeker")
				game.fan(e,3,aim+.2,292,.2,13)
			e.cd = 2.08
	e.cycle += 1
	if e.id in [0,3,5]:
		game.sfx("turret")

func ambush(game,e,dt):
	var stage = fposmod(e.age,5.8)
	if stage<1.85:
		# Arrive behind the player, then commit to a lane before charging.
		e.tilt = PI
		if stage<1.13:
			e.mark = clampf(game.pilot.x,152,1288)
		e.pos.x = move_toward(e.pos.x,e.mark,dt*895)
		e.pos.y = move_toward(e.pos.y,788,dt*490)
		e.locked = true
	elif stage<2.8:
		if e.locked:
			game.sfx("dash")
			game.fan(e,3,PI,308,.22,13)
			e.locked = false
			e.weak *= -1
		e.pos.y = move_toward(e.pos.y,191,dt*881)
	else:
		e.tilt = 0
		var t = (stage-2.8)/3
		var x = lerpf(e.mark,1440-e.mark,smoothstep(0,1,t))
		e.pos = Vector2(x,191+t*t*597)
		if e.cd<=0 and t<.62:
			game.fan(e,5,Vector2.DOWN.angle_to(e.pos.direction_to(game.pilot)),271,.17,12)
			e.cd = 1.91

static func point(e):
	return e.pos+Vector2(WEAK_X[e.id]*e.weak,[3,-4,7,-6,9,-6][e.id])

# The rail and ordinary projectiles share the same horizontal hit corridor.
# Guided shots can still break armor from outside the marked corridor.
func adjust(game,e,damage,x,direction,guided):
	if absf(x-point(e).x)<=16:
		if e.pierce<=0:
			game.burst(point(e),game.GREEN,7)
			game.sfx("ping")
		e.pierce = .14
		weak_hits += 1
		return damage*2.25
	if e.id==0 and direction.y<-.65 and not guided:
		return damage*.27
	if e.id==2 and guided:
		return damage*1.45
	if e.id==1 and direction.y>.35:
		return damage*1.6
	return damage*.77

func hud(game):
	var e = active
	var tint = COLORS[e.id]
	game.middle(684,29,"RIVAL    /    %s     •     %ds"%[PILOTS[e.id].to_upper(),ceili(maxf(0,TIME-e.age))],18,game.ICE,true)
	game.meter(460,40,447,maxf(0,e.hp/e.max),tint,7)
	game.middle(684,68,"Hit the gold port for 2.25× damage",15,game.Field.AMBER,true)

func draw(game,e):
	var p = e.pos
	var id = e.id
	var tint = COLORS[id]
	if id==1 and e.locked and e.age<TIME:
		var shade = game.RED if fposmod(e.age,5.8)>1.13 else game.ORANGE
		game.box(e.mark-42,92,84,761,Color(shade,.11))
		for i in 11:
			var y = 128+65*i
			for s in [-1,1]:
				game.line(e.mark+s*14,y+11,e.mark,y,shade,2)
	if p.y< -90:
		return
	game.draw_set_transform(p,e.tilt)
	var size = SIZE[id]
	sprite(game,id,Vector2(12,19),size,Color("02132386"))
	sprite(game,id,Vector2.ZERO,size,Color(1.8,1.8,1.8) if e.flash>0 and not game.options.values.low_flash else Color.WHITE)
	game.draw_set_transform(Vector2.ZERO)
	if id==0 and e.age<TIME:
		for n in 8:
			var angle = .51+n*.27
			game.draw_arc(p,77,angle,angle+.24,9,Color("093e7d"),8,true)
			game.draw_arc(p,77,angle,angle+.24,9,tint,3.2,true)
	if e.age<TIME:
		var port = point(e)
		var c = game.GREEN if e.pierce>0 else game.Field.AMBER
		game.halo(port,30,Color(c,.57))
		for n in 4:
			var theta = n*PI*.5+.24
			game.draw_arc(port,18,theta,theta+1.09,12,game.INK,6,true)
			game.draw_arc(port,18,theta,theta+1.09,12,c,3,true)
		game.draw_circle(port,5,game.INK)
		game.draw_circle(port,3,c)
