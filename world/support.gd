extends RefCounted

# Charge belongs to the hardpoint. A mid-flight refit cannot refill either bank.
const INTERVAL = [.61,.88,1.05,.44,.65,1.12]
const COLOR = [Color("ffa653"),Color("5af7d7"),Color("d391ff")]
const COMMANDS = [Rect2(442,858,176,38),Rect2(624,858,176,38),Rect2(806,858,188,38)]
var cooldown = [0.0,0.0,0.0]
var charge = [1.0,1.0]
var position = [Vector2.ZERO,Vector2.ZERO]
var backward = false
var turret_angle = 0.0
var flare = [0.0,0.0,0.0]

func begin(game):
	backward = false
	turret_angle = 0
	cooldown.fill(0.0)
	charge.fill(1.0)
	flare.fill(0.0)
	for i in 2:
		position[i] = formation(game,i)

func formation(game,i):
	var sign_x = -1 if i==0 else 1
	var moving = not game.options.values.reduced_motion
	var escort = game.gear.equipped[0] and game.gear.equipped[0].model==5
	var thrust = 8*sin(game.elapsed*2.6+i*PI) if moving else 0
	var lateral = 128 if escort else 82
	var pos = game.pilot+Vector2(sign_x*lateral,26+thrust)
	if pos.x<25 or pos.x>1415:
		pos = game.pilot+Vector2(0,-87)
	return pos.clamp(Vector2(25,102),Vector2(1415,830))

func tick(game,dt,trigger):
	for i in 3:
		flare[i] -= dt
		cooldown[i] -= dt
		var gear = game.gear.supports[i]
		if not gear:
			continue
		if i<2:
			var goal = formation(game,i)
			position[i] = goal if game.options.values.reduced_motion else position[i].lerp(goal,1-exp(-dt*21))
			var seconds = (7.5 if gear.tier==3 else 12.0)-.22*(gear.level-1)
			charge[i] = minf(1,charge[i]+dt*(1.3 if game.gear.core==3 else 1.0)/seconds)
		if not trigger or cooldown[i]>0:
			continue
		var origin = position[i] if i<2 else game.flight_fx.mount(game,10,1)
		var target = game.nearest(origin)
		if not target and not (i==2 and backward):
			continue
		var ray = Vector2.DOWN if i==2 and backward else origin.direction_to(target.pos)
		if ray==Vector2.ZERO:
			ray = Vector2.UP
		var power = game.gear.power(gear)
		var interval = INTERVAL[gear.model+3*int(i==2)]
		if i<2:
			wing(game,origin,ray,power,gear.model,i)
		else:
			turret_angle = Vector2.UP.angle_to(ray)
			turret(game,origin,ray,power,gear.model)
			if game.mastery.branch[10]==0:
				turret(game,origin,-ray,power*.60,gear.model)
			if gear.tier==3:
				interval *= .71
		cooldown[i] = interval/(1.55 if game.gear.core==3 else 1.0)
		flare[i] = .084

func wing(game,origin,ray,power,model,i):
	match model:
		0:
			for s in [-1,1]:
				game.shoot(origin+ray.orthogonal()*s*6,ray*922,power*.65,false,false,"needle",game.Logbook.LEFT+i)
		1:
			game.shoot(origin,ray*786,power*.90,false,false,"repair",game.Logbook.LEFT+i)
		2:
			game.shoot(origin,ray*962,power*1.40,false,false,"arc",game.Logbook.LEFT+i)
	game.sfx("wing",origin.x,[1.0,1.16,.91][model])

func turret(game,origin,ray,power,model):
	match model:
		0:
			for s in [-1,1]:
				game.shoot(origin+ray.orthogonal()*s*5,ray*1002,power*.65,false,false,"slug",game.Logbook.AFT)
		1:
			for n in range(-1,2):
				game.shoot(origin,ray.rotated(n*(.48 if backward else .21))*805,power*.60,false,false,"buck",game.Logbook.AFT)
		2:
			game.shoot(origin,ray*(131 if backward else 736),power*2.4,false,false,"spore",game.Logbook.AFT)
			game.shots.back().drifting = backward
	game.sfx("aft",origin.x,[1.0,.92,.77][model])

func command(game,i):
	if not game.flying or game.dock:
		return
	var gear = game.gear.supports[i]
	if not gear:
		game.message("Empty mount    /    "+game.gear.SUPPORT_LABELS[i])
		return
	if i==2:
		backward = not backward
		game.relics.switch_mode(game)
		game.biology.command(game,2)
		game.sfx("tick")
		return
	if charge[i]<1:
		game.message("%s recharging    /    %d%%"%[game.gear.title(gear),floori(charge[i]*100)])
		return
	if gear.model==1 and game.shield>=game.stats[4] and game.siege.sweep.jam<=0 and not gear.has('signature'):
		game.message("Shields full")
		return
	charge[i] = 0.0
	flare[i] = .42
	var origin = position[i]
	var target = game.nearest(origin)
	var ray = origin.direction_to(target.pos) if target else Vector2.UP
	var power = game.gear.power(gear)
	match gear.model:
		0:
			for n in range(-3,4):
				game.shoot(origin,ray.rotated(n*.37)*630,power*1.25,false,true,"rocket",game.Logbook.LEFT+i)
		1:
			game.siege.sweep.jam = 0
			game.restore_shield("Wing transfer",minf(game.stats[4],game.shield+power*2.8*game.Challenge.REPAIR[game.difficulty]))
			if gear.has("signature"):
				game.signatures.screens[i] = 3.0
				game.popup(game.pilot,"SENTRY ACTIVE",game.AQUA)
			else:
				game.popup(game.pilot,"SHIELD TRANSFER",game.GREEN)
			game.arsenal.trace(origin,game.pilot,false)
		2:
			for n in range(-1,2):
				game.shoot(origin,ray.rotated(n*.38)*950,power*3.25,false,false,"arc",game.Logbook.LEFT+i)
	game.mastery.command(game,i)
	game.relics.command(game,i)
	game.biology.command(game,i)
	game.sfx("charge")
	game.burst(origin,COLOR[gear.model],16)

func click(game,p):
	for i in 3:
		if COMMANDS[i].has_point(p):
			command(game,i)
			return true
	return false

func draw(game):
	for i in 2:
		var part = game.gear.supports[i]
		if not part:
			continue
		var p = position[i]
		var c = game.Gear.Bio.Strain.color(part) if game.Gear.Bio.alien(part) else COLOR[part.model]
		var jet = p+Vector2.DOWN*16
		game.halo(jet,17,Color(c,.8))
		game.draw_line(jet,jet+Vector2.DOWN*10,c,2,true)
		game.icon(part,p,41)
		if flare[i]>0:
			game.halo(p+Vector2.UP*14,26,Color(c,minf(.85,flare[i]*10)))
		if charge[i]<1:
			game.draw_arc(p,24,PI*.5,PI*.5+TAU*charge[i],28,c,2,true)

func draw_turret(game):
	var gun = game.gear.supports[2]
	if not gun:
		return
	game.draw_set_transform(game.flight_fx.mount(game,10,1),turret_angle)
	game.icon(gun,Vector2.ZERO,19)
	if flare[2]>0:
		game.halo(Vector2.UP*10,16,Color(game.AQUA,flare[2]*9))
	game.draw_set_transform(Vector2.ZERO)

func hud(game):
	for i in 3:
		var c = game.gear.supports[i]
		var r = COMMANDS[i]
		var text = "Empty"
		var color = game.DIM
		if c and i<2:
			text = game.gear.title(c)+"   ["+(["LB","RB"][i] if game.controls.pad else game.keys.name(7+i))+"]"
			color = (game.Gear.Bio.Strain.color(c) if game.Gear.Bio.alien(c) else COLOR[c.model]) if charge[i]>=1 else game.DIM
		elif c:
			text = ("Rear fire" if backward else "Tracking")+("   [RS]" if game.controls.pad else "   ["+game.keys.name(9)+"]")
			color = game.ORANGE if backward else game.AQUA
		var over = r.has_point(game.get_local_mouse_position())
		game.frame(r,game.LINE if over else game.PANEL,color if over else game.STEEL)
		game.middle(r.get_center().x,882,text,13 if text.length()>17 else 15,color,true)
		if c and i<2:
			game.meter(r.position.x,893,r.size.x,charge[i],COLOR[c.model],3)
