extends RefCounted

const BOLT = Color("b383ff")
const RAIL = Color("ff7947")
const DRONE = Color("97ff89")
const RATE = [.155,.18,.265,.295,.48,.235]
var traces = []
var volley = 0
var salvos = 0

func shoot(game,mode):
	var origin = game.pilot
	var damage = game.stats[0]
	var stage = game.gear.rank(game.gear.equipped[0])
	game.flight_fx.fire(mode)
	volley += 1
	var extra = stage>0 and volley%(4-stage)==0
	match mode:
		0,1,2:
			var count = [1,2,5+stage*2][mode]
			for i in count:
				var x = i-(count-1)*.5
				var velocity = Vector2.UP.rotated(x*(.125-.014*stage if mode==2 else 0.0))*890
				var barrel = game.flight_fx.mount(game,0,signf(x)) if mode==1 else game.muzzle(0,-34)
				if mode==2:
					barrel.x += x*5
				game.shoot(barrel,velocity,damage*[1.0,.64,.45/(1+.20*stage)][mode],false,false,"pellet" if mode==2 else "bolt")
			if extra and mode!=2:
				for side in [-1,1]:
					var angle = .124 if mode==0 else .048
					game.shoot(game.flight_fx.mount(game,0,side),Vector2.UP.rotated(side*angle)*904,damage*.22,false,false,"bolt")
		3:
			game.shoot(origin+Vector2(0,-34),Vector2.UP*1030,damage*1.6,false,false,"arc")
			game.shots.back().jumps = 2+stage
		4:
			rail(game,origin,damage)
			if stage>0:
				for side in [-1,1]:
					rail(game,origin+Vector2(side*(32+28*stage),0),damage*(.18+stage*.04))
		5:
			game.shoot(origin+Vector2(0,-34),Vector2.UP*910,damage*.56,false,false,"drone")
			for d in [-1,1]:
				var drone = drone_pos(game,d)
				var enemy = game.nearest(drone)
				var angle = 0
				if enemy and enemy.pos.y<drone.y:
					angle = clampf(Vector2.UP.angle_to(drone.direction_to(enemy.pos)),-.44,.44)
				game.shoot(drone,Vector2.UP.rotated(angle)*965,damage*.56,false,false,"drone")
				if extra:
					game.shoot(drone,Vector2.UP.rotated(angle+.15*d)*840,damage*.32,false,false,"needle")
	if game.gear.legendary(0):
		for d in [-1,1]:
			game.shoot(game.flight_fx.mount(game,0,d),Vector2.UP.rotated(.26*d)*890,damage*.55)
	game.reload = RATE[mode]/(1.0+game.stats[3]*.01)
	if game.mastery.branch[0]==0:
		game.reload *= .8
	if game.overdrive>0:
		game.reload *= .58
	game.gear.Signature.split(game)
	game.relics.volley(game)
	game.biology.volley(game)
	game.gear.Core.volley(game)
	# A tiny deterministic drift breaks up a long automatic burst. Sound
	# variation must never consume the combat or loot random sequence.
	var living = game.Gear.Bio.alien(game.gear.equipped[0])
	var pitch = (.82 if living else 1.0+.035*stage)*[1.0,1.017,.99,1.008,.974][volley%5]
	if living:
		game.sfx("symbiote",game.pilot.x,.91+.045*stage)
	game.sfx(["fire","twin","scatter","arc","rail","drone"][mode],game.pilot.x,pitch)

func missiles(game,model):
	game.sfx("rocket",game.pilot.x,.86 if model==2 else 1.0)
	var stage = game.gear.rank(game.gear.equipped[1])
	var base = 2 if model==1 else 1
	var salvo = base+stage if model!=2 else 1
	var count = salvo*(2 if game.gear.legendary(1) else 1)
	var power = game.stats[1]*[1.0,.68,1.5][model]
	if model!=2:
		power *= (base+stage*.24)/salvo
	for i in count:
		var side = i-(count-1)*.5
		var port = signf(side) if side!=0 else (1 if salvos%2 else -1)
		var p = game.flight_fx.tube(game,port)
		var ray = Vector2.UP.rotated(side*minf(.27,1.48/count)) if stage>0 else Vector2.UP
		game.shoot(p,ray*620,power,false,true,"bomb" if model==2 else "rocket",game.Logbook.MISSILES)
		if game.gear.Signature.fitted(game.gear.equipped[1],1) and salvos%2==1:
			game.shots.back().fx = "bomb"
			game.shots.back().radius = 126+stage*24
		if model==2:
			game.shots.back().radius = 155+stage*40
			game.shots.back().brood = game.Gear.Bio.alien(game.gear.equipped[1])
			game.shots.back().fragments = game.relics.power(game,1)
	game.mastery.salvo(game)
	salvos += 1
	if game.gear.airframe==2 and salvos%3==0:
		for side in [-1,1]:
			game.shoot(game.flight_fx.tube(game,side),Vector2.UP.rotated(side*.35)*728,game.stats[1]*.7,false,true,"rocket",game.Logbook.MISSILES)
	game.missile_timer = [.86,1.05,1.42][model]/(1.6 if game.gear.core==2 else 1.0)

func apply_hit(game,target,damage,channel,socket=-2):
	if target.hp<=0:
		return
	if target.has("local"):
		game.field.strike(game,target,damage,channel)
	else:
		game.strike(target,damage,channel,socket)

func rail(game,origin,damage,channel=0):
	var end = Vector2(origin.x,79)
	trace(origin,end,true)
	if game.meteor.live:
		game.meteor.pierce(game,origin,damage*3.25)
	for target in game.enemies+game.field.targets:
		if target.hp<=0 or target.pos.y<76 or target.pos.y>origin.y:
			continue
		if absf(origin.x-target.pos.x)>target.radius+11 or (game.vault.seals and is_same(target,game.vault.core)):
			continue
		var power = damage*3.25
		if target.kind=="rival":
			power = game.rivals.adjust(game,target,power,origin.x,Vector2.UP,false)
		if randf()*100<game.stats[2]:
			game.relics.critical(game)
			game.biology.critical(game)
			power *= 3 if game.gear.legendary(2) else 2
			if game.options.values.damage_numbers:
				game.popup(target.pos,"%d!"%roundi(power),game.GREEN)
		apply_hit(game,target,power,channel)
		game.burst(target.pos,RAIL,7)

func impact(game,shot,first):
	var position = first.pos
	if shot.fx=="arc":
		var struck = [first]
		for n in shot.get("jumps",2):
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
			apply_hit(game,next,shot.damage*maxf(.3,.75-.22*n),shot.get("channel",game.Logbook.GUN),shot.get("socket",-2))
			game.burst(position,BOLT,5)
	elif shot.fx=="repair" and game.siege.sweep.jam<=0:
		game.restore_shield("Mender hits",minf(game.stats[4],game.shield+(2 if game.difficulty==0 else 1)))
	elif shot.fx in ["bomb","spore"]:
		var radius = shot.get("radius",155)
		game.explode(position,radius*.95)
		game.relics.detonate(game,shot,position)
		game.biology.scatter(game,shot,position)
		for target in game.enemies.duplicate():
			if target.hp>0 and not is_same(target,first) and position.distance_to(target.pos)<radius:
				game.strike(target,shot.damage*.65,shot.get("channel",game.Logbook.MISSILES),shot.get("socket",-2))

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
			game.draw_texture_rect_region(game.Textures.fetch(game.SUPPORT_ART),Rect2(-15,-15,30,30),Rect2(0,0,512,512),Color(.61,1.5,.76))
			game.draw_set_transform(Vector2.ZERO)
