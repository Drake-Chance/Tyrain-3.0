extends RefCounted

const Textures = preload("res://world/textures.gd")
# Moving weapon stations, reinforcements and a short destruction sequence
# use the same target list, damage and shot rules as other formations.
const SHIPS = "res://assets/strike.png"
const TINT = [Color("ff4634"),Color("ff9f3c"),Color("ff34b0"),Color("ff3621"),Color("42e2eb"),Color("ff8d2c")]
const PODS = [["Guns","Missiles"],["Missiles","Prism"],["Prism","Guns"]]
const TYPES = ["pod","lancer","guard","bomber"]
const SIZE = [96,98,103,77,87,115]
const ENCOUNTERS = [
	["", "lancer","guard","bomber","guard","lancer"],
	["lancer","bomber","guard","lancer","bomber","guard"],
	["guard","lancer","bomber","guard","lancer","bomber"]
]
var arrival = preload("res://world/flagship_art.gd").new()
var counter = preload("res://world/flagships.gd").new()
var ending = false
var wreck
var time = 0.0
var explosions = 0
var stations = []
var approach = 0.0
var lane = 0.0

func reset():
	arrival.reset()
	counter.reset()
	ending = false
	wreck = null
	stations.clear()
	approach = 0

func flagship(game,boss):
	counter.watch(game,boss)
	boss.stations = 2
	for i in 2:
		var pod = game.spawn_enemy("pod",boss.pos.x,0,2*i-1)
		pod.host = boss
		pod.design = (game.sector+i)%3
		pod.pos = boss.pos+Vector2(pod.side*132,22)
		pod.cd = 3.0+i*1.25
		stations.append(pod)
	game.message("Each side weapon blocks 18% of damage to the core")

func encounter(game):
	var wave = game.wave-1
	var type = ENCOUNTERS[game.sector][wave]
	if not type:
		return
	var x = [510,923,707,384,1050,682][wave]
	if type=="lancer":
		# The spear enters from the bottom. Give the pilot an escape lane.
		lane = clampf(game.pilot.x,182,1258)
		approach = 1.75
		game.field.radio("Fighters astern    /    %s switches rear fire"%("RS" if game.controls.pad else game.keys.name(9)))
		game.sfx("alarm")
	elif type=="guard":
		game.spawn_enemy("guard",x,-23)
		for direction in [-1,1]:
			game.spawn_enemy("dart",x+direction*125,-50,direction)
		game.field.radio("Take out the cyan drone to break its shield")
	else:
		game.spawn_enemy("bomber",x)

func tick(game,dt):
	counter.tick(game,dt)
	if approach>0:
		approach -= dt
		if approach<=0:
			for side in [-1,1]:
				var strike = game.spawn_enemy("lancer",lane+side*113,0,side)
				strike.pos = Vector2(strike.x,931)
				strike.tilt = PI
				strike.cd = 1.6

func protected_by(game,target):
	if target.elite or target.kind not in ["heavy","dart","dive","rail","weaver","bomber","lancer"]:
		return null
	for ship in game.enemies:
		if ship.kind=="guard" and ship.hp>0 and ship.pos.y>=86 and ship.pos.distance_squared_to(target.pos)<209*209:
			return ship
	return null

func move(game,e,dt):
	var p = e.pos
	var aim = Vector2.DOWN.angle_to(p.direction_to(game.pilot))
	match e.kind:
		"lancer":
			e.pos.y -= dt*218
			e.pos.x = e.x+e.side*96*sin(e.age*1.25)
			e.tilt = PI+.27*e.side*cos(e.age*1.25)
			if e.pos.y< -75:
				game.enemies.erase(e)
				return
			if e.cd<=0 and e.pos.y>140 and e.pos.y<630:
				game.fan(e,2,aim,272,.14,9)
				e.cd = 1.35
		"guard":
			e.pos.y += dt*121
			e.pos.x = e.x+sin(e.age*1.9)*100
			e.tilt = -.25*cos(e.age*1.9)
			if e.cd<=0 and e.pos.y>160 and e.pos.y<498:
				game.fan(e,3,aim,177,.34,8)
				e.cd = 2.75
		"bomber":
			e.pos.y += dt*(131 if p.y<200 or e.age>7 else 38)
			e.pos.x = e.x+sin(e.age*1.35)*117
			e.tilt = -.17*cos(e.age*1.35)
			if e.cd<=0 and p.y>128 and p.y<540:
				for i in [-1,0,1]:
					game.shoot(p+Vector2(28*i,24),Vector2.DOWN.rotated(aim+i*.29)*274,15,true,false,"torpedo")
				e.cd = 2.22
				game.sfx("rocket",e.pos.x)
		"pod":
			var boss = e.host
			if boss.hp<=0:
				return
			var offset = 32 if boss.hp<boss.max*.5 else 0
			var open = arrival.arm(boss.age)
			var gap = lerpf(92,140+offset+12*sin(e.age*2),open)
			e.pos = boss.pos+Vector2(e.side*gap,22+16*sin(e.age*1.6+e.side)-46*(1-open))
			e.tilt = clampf(aim,-.46,.46)
			if e.cd<=0 and p.y>122 and counter.kind<0:
				match e.design:
					0:
						game.fan(e,5,aim,297,.135,11)
					1:
						for side in [-1,1]:
							game.shoot(p+Vector2(side*21,20),Vector2.DOWN.rotated(aim+side*.32)*274,13,true,false,"seeker")
						game.sfx("rocket",e.pos.x)
					2:
						game.warning_beam(e,clampf(game.pilot.x,46,1394))
				e.cd = [2.2,3.3,3.85][e.design]-.51*int(offset!=0)

func defeated(game,e):
	if e.kind=="pod":
		e.host.stations -= 1
		var chip = game.sector+int(e.side>0)
		game.bank_chip(chip)
		game.popup(e.pos,"+ "+game.gear.builds.NAMES[chip]+" chip",game.gear.builds.COLOR[chip])
		game.beams = game.beams.filter(func(b): return not is_same(b.owner,e))
		var status = "Core exposed" if e.host.stations==0 else "Core defenses weakened"
		game.field.radio(PODS[game.sector][int(e.side>0)]+" offline    /    "+status)
		game.sfx("rupture")
	elif e.boss:
		game.field.battery.shells.clear()
		ending = true
		time = 0
		explosions = 0
		wreck = e
		game.immune = 3.0
		game.hull = maxf(1.0,game.hull)
		for other in game.enemies.duplicate():
			game.explode(other.pos,119)
			other.hp = 0
		game.enemies.clear()
		game.beams.clear()
		game.shots.clear()
		game.toast_time = 0
		game.field.alert = 0
		game.release_controls()

func finale(game,dt):
	time += dt
	wreck.pos.y += dt*48
	wreck.flash -= dt
	if not game.options.values.reduced_motion:
		wreck.tilt += dt*.64
	if time>explosions*.14 and explosions<11:
		var p = wreck.pos+Vector2.from_angle(explosions*2.41)*(50+sin(explosions)*48)
		game.explode(p,66+(explosions%3)*21)
		if explosions%3==0:
			game.sfx("blast",wreck.pos.x)
		explosions += 1
	if time>=arrival.BREAK and wreck.hp<=0 and not wreck.get("split",false):
		game.explode(wreck.pos,265)
		game.sfx("sunder",wreck.pos.x)
		wreck.split = true
		arrival.split(game,wreck)
	game.update_effects(dt)
	if time>arrival.END:
		ending = false
		if game.gauntlet.active:
			game.gauntlet.down(game)
		else:
			game.finish(true)

func links(game):
	for pod in stations:
		if pod.hp>0 and pod.host.hp>0:
			arrival.cable(game,pod)

func paint(game,e):
	var design = e.design if e.kind in ["pod","deck"] else TYPES.find(e.kind)+2
	var color = TINT[design]
	var width = SIZE[design]
	var source = Rect2((design%3)*512+2,(design/3)*512+2,508,508)
	var dest = Rect2(-width*.5,-width*.5,width,width)
	if e.kind=="guard":
		game.ring(e.pos.x,e.pos.y,209,Color(color,.46),2)
		for other in game.enemies:
			if is_same(protected_by(game,other),e):
				game.ring(other.pos.x,other.pos.y,other.radius+13,Color(color,.66),2)
				game.draw_line(e.pos,other.pos,Color(color,.26),2,true)
	game.draw_set_transform(e.pos+Vector2(10,13),e.tilt)
	game.draw_texture_rect_region(Textures.fetch(SHIPS),dest,source,Color("00081b8e"))
	game.draw_set_transform(e.pos,e.tilt)
	game.draw_texture_rect_region(Textures.fetch(SHIPS),dest,source,Color(2,2,2) if e.flash>0 and not game.options.values.low_flash else Color.WHITE)
	var light = clampf(1-e.cd/.5,0,1)
	game.halo(Vector2.DOWN*width*.23,16+light*23,Color(color,.42+light*.45))
	game.draw_set_transform(Vector2.ZERO)
	if e.hp<e.max or e.kind=="pod":
		game.meter(e.pos.x-38,e.pos.y-width*.55,76,float(e.hp)/e.max,color,5)

func alerts(game):
	if approach>0:
		for sign_x in [-1,1]:
			var x = lane+sign_x*113
			var amount = clampf(1.75-approach,0,1)
			game.box(x-28,697,56,157,Color(game.ORANGE,.14*amount))
			for j in 3:
				var y = 823-j*31
				game.line(x-15,y,x,y-15,game.ORANGE,4)
				game.line(x+15,y,x,y-15,game.ORANGE,4)
	arrival.telemetry(game)

func wreckage(game):
	if not ending or not wreck:
		return
	if time<arrival.BREAK:
		game.enemy_art(wreck,game.sector)
	else:
		arrival.debris(game,time-arrival.BREAK)
