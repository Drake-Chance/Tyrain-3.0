extends RefCounted

const Textures = preload("res://world/textures.gd")
const ART = "res://assets/specialists.png"
const NAMES = ["Kite","Siphon","Prism","Razorbill","Locust","Pulsar"]
const COLOR = [Color("ffd769"),Color("52ffd8"),Color("ee8dff"),Color("ff7760"),Color("affa62"),Color("9edbff")]
const THREAT = ["Seeker volley","Shield drain","Split beam","Dive strike","Spine burst","Spiral barrage"]
const WEAK = [0,1,2,1,0,2]
const COUNTER = ["GUNS","MISSILES","WINGS OR AFT"]
const TRAIT = [4,6,7,0,3,2]
const REWARD = [1,4,8,0,3,9]
const CHIPS = [0,1,2,0,3,2]
const WAVES = [[],[1,5],[1,2,4,5],[1,2,3,4,5,6]]
const CAST = 1.45
const DIVE = .84
var wins = 0
var breaks = 0
var routed = 0
var sent = 0

func reset():
	wins = 0
	breaks = 0
	routed = 0
	sent = 0

func dispatch(game):
	# Enter after the normal formation so the warning is not buried under
	# the commander or rival arrival. No extra director in bonus missions.
	var level = 3 if game.command.rank else game.difficulty
	if game.wave not in WAVES[level]:
		return
	if game.beat!=(3 if game.wave==3 else 5):
		return
	var id = (game.sector*2+sent)%6
	spawn(game,id)
	sent += 1

func spawn(game,id):
	var side = 1 if (game.wave+id+game.sector)%2==0 else -1
	var e = game.spawn_enemy("heavy",720+side*382,0,side)
	e.kind = "specialist"
	e.spec = id
	e.max = roundi([640,990,1350,1740][game.difficulty]*(1.0+.12*game.sector+.32*game.command.rank))
	e.hp = e.max
	e.radius = 47
	e.phase = "approach"
	e.timer = 1.24
	e.disrupted = false
	e.stagger = 0.0
	e.limit = roundi(e.max*.27)
	e.hit = false
	e.shots_left = 0
	e.recoil = 0.0
	e.origin = e.pos
	e.focus = game.pilot
	e.ray = Vector2.DOWN
	e.cycle = 0
	e.cd = 1.25
	Textures.request([ART])
	return e

func prepare(game,e):
	e.phase = "lock"
	e.timer = CAST
	e.stagger = 0.0
	e.hit = false
	e.origin = e.pos
	e.focus = (game.pilot+(game.velocity*.2).limit_length(90)).clamp(Vector2(72,130),Vector2(1368,800))
	e.ray = e.pos.direction_to(e.focus)
	if e.ray.length_squared()<.1:
		e.ray = Vector2.DOWN
	if e.spec==3:
		e.focus = (e.focus+e.ray*134).clamp(Vector2(83,124),Vector2(1357,781))
	game.sfx("lock",e.pos.x)
	if e.cycle==0 and game.field.alert<=0:
		game.field.radio("%s    /    %s    •    Interrupt with %s"%[NAMES[e.spec],THREAT[e.spec],COUNTER[WEAK[e.spec]].to_lower()])

func disrupt(game,e,amount,channel):
	if e.phase!="lock" or amount<=0:
		return
	var counter = WEAK[e.spec]
	var matching = (counter==0 and channel==game.Logbook.GUN) or (counter==1 and channel==game.Logbook.MISSILES) or (counter==2 and channel in [game.Logbook.LEFT,game.Logbook.RIGHT,game.Logbook.AFT])
	# Every weapon can interrupt. Matching the specialist's weak point lets
	# a carefully timed burst interrupt even without a high level loadout.
	e.stagger += amount*(3.0 if matching else 1.0)
	if e.stagger>=e.limit:
		e.phase = "stunned"
		e.timer = 1.65
		e.disrupted = true
		e.cycle += 1
		breaks += 1
		game.score += 650
		game.burst(e.pos,COLOR[e.spec],19)
		game.popup(e.pos+Vector2(0,-56),"INTERRUPTED",game.GREEN)
		game.sfx("fracture",e.pos.x)

func release(game,e):
	e.phase = "recover"
	e.timer = 2.45
	e.cycle += 1
	e.cd = 1.3
	match e.spec:
		0:
			e.shots_left = 4
			e.recoil = 0
			game.sfx("rocket",e.pos.x)
		1:
			e.phase = "drain"
			e.timer = .52
			if game.pilot.distance_to(e.focus)<=142 and game.immune<=0:
				var lost = minf(game.shield,34)
				game.damage(34,e.focus-game.pilot)
				e.hp = minf(e.max,e.hp+lost*4)
			game.sfx("nova",e.pos.x)
		2:
			e.phase = "laser"
			e.timer = .46
			game.sfx("laser",e.pos.x)
		3:
			e.phase = "dive"
			e.timer = DIVE
			game.sfx("rocket",e.pos.x)
		4:
			for ring in 2:
				for j in 14:
					var ray = Vector2.from_angle(e.ray.angle()+TAU*(j+.5*ring)/14)
					game.shoot(e.pos+ray*39,ray*(218+97*ring),14,true,false,"shard")
			game.sfx("fork",e.pos.x)
		5:
			e.shots_left = 9
			e.recoil = 0
			game.sfx("turret",e.pos.x)

func fire(game,e,dt):
	e.recoil -= dt
	if e.shots_left<=0 or e.recoil>0:
		return
	e.shots_left -= 1
	if e.shots_left==0:
		e.cd = .76
	e.recoil = .16
	if e.spec==0:
		var sign_x = 1 if e.shots_left%2 else -1
		var dir = e.ray.rotated(sign_x*(.54-.1*e.shots_left))
		game.shoot(e.origin+Vector2(sign_x*28,22),dir*329,17,true,false,"seeker")
	else:
		for i in 4:
			var ray = Vector2.from_angle(e.ray.angle()+TAU*i/4+e.shots_left*.225)
			game.shoot(e.origin+ray*41,ray*274,13,true,false,"tracer")

func move(game,e,dt):
	e.age += dt
	e.timer -= dt
	e.flash -= dt
	e.cd -= dt*game.Challenge.RATE[game.difficulty]
	var old = e.pos
	fire(game,e,dt)
	match e.phase:
		"approach":
			e.pos.y += dt*223
			if e.timer<=0:
				prepare(game,e)
		"lock":
			if e.timer<=0:
				release(game,e)
		"laser":
			if not e.hit and game.immune<=0:
				for ray in rays(e):
					var nearest = Geometry2D.get_closest_point_to_segment(game.pilot,e.origin,e.origin+ray*1800)
					if nearest.distance_to(game.pilot)<24:
						game.damage(32,-ray)
						e.hit = true
						break
			if e.timer<=0:
				recover(e)
		"dive":
			e.pos = e.origin.lerp(e.focus,smoothstep(0,DIVE,DIVE-e.timer))
			if not e.hit and game.immune<=0 and e.pos.distance_to(game.pilot)<58:
				game.damage(33,e.pos-game.pilot)
				e.hit = true
			if e.timer<=0:
				recover(e)
		"stunned","drain":
			if e.timer<=0:
				recover(e)
		"recover":
			if e.shots_left<=0:
				var destination = Vector2(720+sin(e.age*1.23)*425*e.side,218+sin(e.age*2.1)*49)
				e.pos = e.pos.move_toward(destination,dt*407)
				if e.cd<=0:
					var aim = Vector2.DOWN.angle_to(e.pos.direction_to(game.pilot))
					game.fan(e,3,aim,269,.38,11)
					e.cd = 1.8
			if e.timer<=0:
				if e.cycle>=2:
					e.phase = "exit"
				else:
					prepare(game,e)
		"exit":
			e.pos.y -= dt*439
			if e.pos.y< -86:
				game.enemies.erase(e)
				routed += 1
				return
	e.tilt = lerpf(e.tilt,clampf((old.x-e.pos.x)*.03,-.21,.21),1-exp(-dt*9))
	if e.phase!="dive" and e.pos.distance_to(game.pilot)<53:
		game.damage(21,e.pos-game.pilot)

func rays(e):
	return [e.ray.rotated(-.31),e.ray,e.ray.rotated(.31)]

func recover(e):
	e.phase = "recover"
	e.timer = 1.88
	e.cd = 1.2

func down(game,e):
	wins += 1
	game.score += 950*game.multiplier()
	if not e.disrupted:
		return
	var n = e.spec
	var item = game.gear.roll(REWARD[n],2)
	item.affix = TRAIT[n]
	item.chip = CHIPS[n]
	item.level = mini(10,4+game.command.rank)
	game.drops.append({"pos":e.pos,"item":item})
	game.popup(e.pos,"SOCKETED  •  "+game.gear.Affix.NAMES[item.affix].to_upper(),COLOR[n])

static func sprite(c,n,center,span,tint=Color.WHITE):
	var size = Vector2.ONE*span
	var cell = Vector2(n%3,n/3)*512
	c.draw_texture_rect_region(Textures.fetch(ART),Rect2(center-size*.5,size),Rect2(cell+Vector2(3,3),Vector2(506,506)),tint)

func sight(c,e):
	var live = e.phase=="laser" or e.phase=="drain"
	var tint = c.RED if live or e.timer<.42 else COLOR[e.spec]
	var p = e.focus
	var time = clampf(e.timer/CAST,0,1)
	var origin = e.origin
	match e.spec:
		1:
			c.draw_circle(p,142,Color(tint,.31 if live else .12))
			c.ring(p.x,p.y,142,tint,2.25)
			if not live:
				c.ring(p.x,p.y,142*time,tint,3)
			for i in 8:
				var ray = Vector2.from_angle(TAU*i/8)
				c.draw_line(p+ray*130,p+ray*151,tint,3,true)
		2:
			for ray in rays(e):
				c.draw_line(origin,origin+ray*1800,Color(tint,.24 if live else .13),35,true)
				c.draw_line(origin,origin+ray*1800,tint,13 if live else 1.65,true)
				if live:
					c.draw_line(origin,origin+ray*1800,c.ICE,4,true)
		3:
			c.draw_line(origin,p,Color(tint,.13),98,true)
			for side in [-1,1]:
				var edge = origin.direction_to(p).orthogonal()*47*side
				c.draw_line(origin+edge,p+edge,tint,1.8,true)
			c.ring(p.x,p.y,46,tint,2.4)
			c.draw_circle(origin.lerp(p,1-time),7,tint)
		0:
			c.draw_line(origin,p,Color(tint,.65),2,true)
			for i in 4:
				var a = i*PI*.5
				c.draw_arc(p,52+16*time,a,a+.94,18,tint,3,true)
				var ray = Vector2.from_angle(a)
				c.draw_line(p+ray*15,p+ray*31,tint,2,true)
		4,5:
			var count = 14 if e.spec==4 else 4
			for i in count:
				var ray = Vector2.from_angle(e.ray.angle()+TAU*i/count+(time*2.1 if e.spec==5 else 0))
				c.draw_line(origin+ray*67,origin+ray*(118 if e.spec==4 else 197),Color(tint,.74),3,true)

func paint(c,e):
	if e.phase in ["lock","laser","drain"]:
		sight(c,e)
	var n = e.spec
	var color = COLOR[n]
	var p = e.pos
	c.draw_set_transform(p,e.tilt)
	sprite(c,n,Vector2(6,9),126,Color("000719c4"))
	var light = Color(1.43,1.43,1.43) if e.flash>0 else Color.WHITE
	sprite(c,n,Vector2.ZERO,124,light)
	c.draw_set_transform(Vector2.ZERO)
	if e.phase=="stunned":
		for i in 3:
			var q = p+Vector2.from_angle(i*TAU/3+e.age*3)*61
			c.draw_circle(q,5,c.GREEN)
	if p.y<95 or e.phase=="exit":
		return
	var label = COUNTER[WEAK[n]] if e.phase=="lock" else "DISABLED" if e.phase=="stunned" else NAMES[n].to_upper()
	var caption = c.Field.AMBER if e.phase=="lock" else c.GREEN if e.phase=="stunned" else color
	var y = p.y-77 if p.y>202 else p.y+108
	c.cut_panel(Rect2(p.x-76,y-30,152,40),Color("041020da"),6)
	c.middle(p.x,y-10,label,14,caption,true)
	c.meter(p.x-62,y-4,124,float(e.hp)/e.max,color,5)
	if e.phase=="lock":
		c.meter(p.x-62,y+3,124,minf(e.stagger/e.limit,1),c.Field.AMBER,4)
		c.draw_arc(p,67,-PI*.5,-PI*.5+TAU*e.timer/CAST,56,c.Field.AMBER,3,true)

func manual(c):
	var gear = c.pilot.gear
	c.label(77,167,"Fire during the gold countdown to interrupt. The listed weapons fill the gold bar three times faster.",18,c.ICE)
	c.label(77,196,"Interrupt, then destroy the ship to earn a socketed epic. Overrun adds one item level per rank.",17,c.ORANGE)
	var tactic = [
		"Reverse direction to shake the seekers.",
		"Escape the field before it drains your shield.",
		"Slip between the three laser sights.",
		"Move across the red lane to evade the dive.",
		"Dodge two offset rings of spines.",
		"Follow the spaces in the spiral."
	]
	for n in 6:
		var x = 74+654*(n%2)
		var y = 220+180*(n/2)
		var tint = COLOR[n]
		c.frame(Rect2(x,y,635,163),c.PANEL.lerp(tint,.06),Color(tint,.47))
		sprite(c,n,Vector2(x+83,y+79),139)
		c.label(x+172,y+42,NAMES[n],24,tint,true)
		c.right(x+610,y+41,COUNTER[WEAK[n]],16,c.ICE,true)
		c.label(x+172,y+76,tactic[n],17,c.SILVER)
		c.line(x+172,y+96,x+609,y+96,c.LINE)
		c.label(x+172,y+133,gear.SLOTS[REWARD[n]]+"   /   "+gear.Affix.NAMES[TRAIT[n]],17,c.ICE,true)
		gear.builds.icon(c,CHIPS[n],Vector2(x+587,y+128),46)
