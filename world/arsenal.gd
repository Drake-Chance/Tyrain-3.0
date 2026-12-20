extends RefCounted

const BOLT = Color("b383ff")
const RAIL = Color("ff7947")
const DRONE = Color("97ff89")
const RATE = [.155,.18,.265,.295,.48,.235]
var traces = []

func shoot(game,mode):
	var origin = game.pilot
	var damage = game.stats[0]
	match mode:
		0,1,2:
			var count = [1,2,5][mode]
			for i in count:
				var x = i-(count-1)*.5
				var velocity = Vector2.UP.rotated(x*(.125 if mode==2 else 0.0))*890
				var barrel = game.muzzle(x*24,-14,3.6) if mode==1 else game.muzzle(0,-34)
				if mode==2:
					barrel.x += x*5
				game.shoot(barrel,velocity,damage*[1.0,.64,.45][mode],false,false,"pellet" if mode==2 else "bolt")
		3:
			game.shoot(origin+Vector2(0,-34),Vector2.UP*1030,damage*1.6,false,false,"arc")
		4:
			rail(game,origin,damage)
		5:
			game.shoot(origin+Vector2(0,-34),Vector2.UP*910,damage*.56,false,false,"drone")
			for d in [-1,1]:
				var drone = drone_pos(game,d)
				var enemy = game.nearest(drone)
				var angle = 0
				if enemy and enemy.pos.y<drone.y:
					angle = clampf(Vector2.UP.angle_to(drone.direction_to(enemy.pos)),-.44,.44)
				game.shoot(drone,Vector2.UP.rotated(angle)*965,damage*.56,false,false,"drone")
	if game.gear.legendary(0):
		for d in [-1,1]:
			game.shoot(game.muzzle(25*d,-10,2),Vector2.UP.rotated(.26*d)*890,damage*.55)
	game.reload = RATE[mode]/(1.0+game.stats[3]*.01)
	if game.overdrive>0:
		game.reload *= .58
	game.sfx(["fire","twin","scatter","arc","rail","drone"][mode])

func missiles(game,model):
	game.sfx("rocket")
	var count = (2 if model==1 else 1)*(2 if game.gear.legendary(1) else 1)
	for i in count:
		var p = game.muzzle(22*(i-(count-1)*.5),-15,-2)
		game.shoot(p,Vector2.UP*620,game.stats[1]*[1.0,.68,1.5][model],false,true,"bomb" if model==2 else "rocket")
	game.missile_timer = [.86,1.05,1.42][model]

func apply_hit(game,target,damage):
	if target.hp<=0:
		return
	if target.has("local"):
		game.field.strike(game,target,damage)
	else:
		game.strike(target,damage)

func rail(game,origin,damage):
	var end = Vector2(origin.x,79)
	trace(origin,end,true)
	for target in game.enemies+game.field.targets:
		if target.hp<=0 or target.pos.y<76 or target.pos.y>origin.y:
			continue
		if absf(origin.x-target.pos.x)>target.radius+11:
			continue
		var power = damage*3.25
		if randf()*100<game.stats[2]:
			power *= 3 if game.gear.legendary(2) else 2
			if game.options.values.damage_numbers:
				game.popup(target.pos,"%d!"%roundi(power),game.GREEN)
		apply_hit(game,target,power)
		game.burst(target.pos,RAIL,7)

func impact(game,shot,first):
	var position = first.pos
	if shot.fx=="arc":
		var struck = [first]
		for n in 2:
			var closest = 264*264
			var next = null
			for target in game.enemies+game.field.targets:
				if target.hp<=0 or target.pos.y<76 or target in struck:
					continue
				var distance = position.distance_squared_to(target.pos)
				if distance<closest:
					closest = distance
					next = target
			if not next:
				break
			struck.append(next)
			trace(position,next.pos,false)
			position = next.pos
			apply_hit(game,next,shot.damage*(.75 if n==0 else .5))
			game.burst(position,BOLT,5)
	elif shot.fx=="bomb":
		game.explode(position,146)
		for target in game.enemies.duplicate():
			if target.hp>0 and not is_same(target,first) and position.distance_to(target.pos)<155:
				game.strike(target,shot.damage*.65)

func trace(a,b,is_rail):
	var points = PackedVector2Array([a])
	if not is_rail:
		var v = (b-a).normalized().orthogonal()
		for i in range(1,10):
			points.append(a.lerp(b,.1*i)+v*randf_range(-11,11))
	points.append(b)
	traces.append({"path":points,"rail":is_rail,"life":.15})

func tick(dt):
	for t in traces.duplicate():
		t.life -= dt
		if t.life<=0:
			traces.erase(t)

func drone_pos(game,side):
	var cycle = 0 if game.options.values.reduced_motion else game.elapsed*3
	return (game.pilot+Vector2(side*(66+sin(cycle)*11),11+cos(cycle)*8)).clamp(Vector2(17,95),Vector2(1423,829))

func draw(game):
	for t in traces:
		var alpha = t.life/.15
		var color = RAIL if t.rail else BOLT
		game.draw_polyline(t.path,Color(color,alpha*.28),24*alpha,true)
		game.draw_polyline(t.path,Color(color,alpha),10*alpha,true)
		game.draw_polyline(t.path,Color(Color.WHITE,alpha),4*alpha,true)
		if t.rail:
			game.halo(t.path[0],73,Color(RAIL,alpha))
	if game.gear.equipped[0] and game.gear.equipped[0].model==5:
		for d in [-1,1]:
			var p = drone_pos(game,d)
			game.draw_set_transform(p)
			game.halo(Vector2.DOWN*10,20,Color(DRONE,.7))
			game.poly([-15,10,0,-17,15,10,0,6],game.INK)
			game.poly([-12,7,0,-14,12,7,0,2],game.ICE)
			game.poly([-6,10,0,-8,6,10,0,6],Color("136551"))
			game.line(0,-5,0,6,DRONE,3)
			game.draw_set_transform(Vector2.ZERO)
