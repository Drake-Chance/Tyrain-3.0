extends RefCounted

const Textures = preload("res://world/textures.gd")
const Challenge = preload("res://world/difficulty.gd")
const ART = "res://assets/officers.png"
const NAMES = ["Bastion","Howitzer","Lattice"]
const COLORS = [Color("62daff"),Color("ff7958"),Color("eb89ff")]
const ADVICE = ["Destroy the shield drones first.","Shoot the mines before the rings close.","Break the link or cross while it’s blue."]
const LEVELS = ["Standard","Overrun I","Overrun II","Overrun III","Overrun IV","Overrun V"]
const TIME = 21.0

var pending = 0
var rank = 0
var leader = null
var satellites = []
var defeated = 0
var escaped = 0
var pattern = -1
var lane = 0
var approach = 0.0
var linked = false
var link_time = 0.0
var link_clock = 0.0
var squad = -1
var enabled = false
var kills = []
var next_salvo = 0.0
var barrage = 0.0
var flanks = []
var side_index = 0

static func record(sector,level):
	return "overrun-%d-%d"%[sector,level]

static func payout(level):
	return level*150

func enabled_for(game):
	return game.difficulty>0 and not game.gauntlet.active and not game.school.active and not game.drill.active and not game.hive.active and not game.secret and game.vault.active<0 and game.siege.active<0 and game.frontier.active<0

func begin(game):
	if game.drill.active:
		rank = 0
	else:
		rank = pending if not game.school.active and not game.secret and not game.hive.active and not game.story.active and game.vault.active<0 and game.siege.active<0 and game.frontier.active<0 else 0
		pending = 0
	enabled = enabled_for(game) or rank>0
	defeated = 0
	escaped = 0
	pattern = -1
	squad = -1
	leader = null
	satellites.clear()
	kills.clear()
	linked = false
	link_clock = 0
	link_time = 0
	approach = 0
	flanks.clear()
	next_salvo = 10.0
	barrage = 0
	side_index = 0
	if enabled:
		Textures.request([ART])

func intercept(game):
	if not enabled or game.beat!=1 or leader or approach>0:
		return
	var waves = [4]
	if game.difficulty==2:
		waves = [4,6]
	if game.difficulty==3 or rank>0:
		waves = [1,4,6]
	if game.wave not in waves:
		return
	squad += 1
	pattern = (game.sector+squad)%3
	lane = 338 if (game.wave+pattern)%2==0 else 1102
	approach = 1.65
	game.field.radio("%s inbound    /    "%NAMES[pattern]+ADVICE[pattern])
	game.sfx("lock")

func hp(game,base):
	return roundi(base*(1+.09*game.sector)*Challenge.HULL[game.difficulty]*(1+.28*rank))

func spawn(game):
	leader = game.spawn_enemy("heavy",lane)
	leader.kind = "officer"
	leader.radius = 61
	leader.max = hp(game,[1270,1820,2310][game.difficulty-1] if game.difficulty>0 else 1100)
	leader.hp = leader.max
	leader.cd = 2.6
	satellites.clear()
	linked = false
	link_time = 0
	link_clock = 0
	if pattern!=1:
		for side in [-1,1]:
			escort(game,side)

func escort(game,side):
	var pod = game.spawn_enemy("heavy",leader.pos.x,0,side)
	pod.kind = "auxiliary"
	pod.pos = leader.pos
	pod.radius = 33
	pod.max = hp(game,[319,180,360][pattern])
	pod.hp = pod.max
	pod.cd = 2.55 if pattern==1 else 3.45
	pod.home = leader.pos
	if pattern==1:
		var goal = game.pilot+(game.velocity*.25).limit_length(120)
		pod.target = (goal+Vector2(112*side,0)).clamp(Vector2(94,201),Vector2(1346,762))
		pod.cd = 2.6
	satellites.append(pod)
	return pod

func aim(game):
	return Vector2.DOWN.angle_to(leader.pos.direction_to(game.pilot))

func shoot(game):
	var angle = aim(game)
	match pattern:
		0:
			for i in range(-2,3):
				game.shoot(leader.pos,Vector2.DOWN.rotated(angle+i*.215)*286,17,true,false,"flak")
			for pod in satellites:
				var tilt = Vector2.DOWN.angle_to(pod.pos.direction_to(game.pilot))
				game.fan(pod,4,tilt,259,.18,13)
			leader.cd = 2.55
		1:
			if leader.cycle%2==0:
				for side in [-1,1]:
					escort(game,side)
				game.sfx("lock")
			else:
				for side in [-1,1]:
					var p = leader.pos+Vector2(38*side,30)
					game.shoot(p,Vector2.DOWN.rotated(angle+side*.24)*283,24,true,false,"seeker")
				game.sfx("rocket")
			leader.cd = 2.5
		2:
			for side in [-1,1]:
				game.fan(leader,5,angle+.51*side,304,.157,14)
			if not satellites:
				game.warning_beam(leader,game.pilot.x)
			leader.cd = 2.44
	game.sfx("turret")
	leader.cycle += 1

func tick(game,dt):
	if rank>=3:
		flank_attack(game,dt)
	if approach>0:
		approach -= dt
		if approach<=0:
			spawn(game)
	if not leader:
		return
	var t = leader.age+dt
	leader.age = t
	leader.flash -= dt
	var p = leader.pos
	if t>TIME:
		leader.pos.y -= dt*370
		if leader.pos.y< -100:
			escaped += 1
			game.field.radio(NAMES[pattern]+" escaped")
			game.enemies.erase(leader)
			leave(game)
			return
	else:
		leader.pos.y = minf(250+sin(t*1.3)*42,p.y+dt*178)
		leader.pos.x = lerpf(lane,720+sin(t*.8+pattern)*413,clampf((t-1.8)*.67,0,1))
		leader.cd -= dt*Challenge.RATE[game.difficulty]*(1+.06*rank)
		if leader.cd<=0 and leader.pos.y>145:
			shoot(game)
	support(game,dt)
	# Contact is tied to the gunship and pods, never to a distant warning.
	for unit in [leader]+satellites:
		if unit.pos.distance_to(game.pilot)<unit.radius+11 and unit.pos.y<860:
			game.damage(21,unit.pos-game.pilot)

func support(game,dt):
	var t = leader.age
	for pod in satellites.duplicate():
		pod.age += dt
		pod.flash -= dt
		if pattern==1:
			pod.cd -= dt
			pod.pos = pod.home.lerp(pod.target,1.0-pow(1.0-clampf(pod.age/1.4,0,1),2))
			if pod.cd<=0:
				game.explode(pod.pos,168)
				game.sfx("detonate")
				if pod.pos.distance_to(game.pilot)<154:
					game.damage(40,pod.pos-game.pilot)
				game.enemies.erase(pod)
				satellites.erase(pod)
		elif pattern==0:
			pod.pos = leader.pos+Vector2(161*pod.side,46+76*cos(t*2.1)*pod.side)
		else:
			var widen = clampf((t-1.9)/1.8,0,1)
			var y = 430+310*sin(t*1.35)+pod.side*62
			var x = 720+pod.side*(535+90*sin(t*2.1))
			pod.pos = (leader.pos+Vector2(145*pod.side,14)).lerp(Vector2(x,y),widen)
	if pattern==2 and satellites.size()==2 and t>3.8 and t<TIME:
		link_clock += dt
		link_time = fposmod(link_clock,3.4)
		if link_time>2.52:
			var a = satellites[0].pos
			var b = satellites[1].pos
			if not linked:
				game.sfx("laser")
			linked = true
			if Geometry2D.get_closest_point_to_segment(game.pilot,a,b).distance_to(game.pilot)<19:
				game.damage(31,Vector2.UP)
		else:
			linked = false
	else:
		linked = false

func leave(game):
	for pod in satellites:
		game.enemies.erase(pod)
		pod.hp = 0
	satellites.clear()
	game.beams = game.beams.filter(func(b): return not is_same(b.owner,leader))
	leader = null
	linked = false

func down(game,unit):
	if unit.kind=="auxiliary":
		satellites.erase(unit)
		linked = false
		if pattern==0 and satellites.is_empty():
			game.popup(unit.pos,"SHIELD DOWN",game.AQUA)
		return
	defeated += 1
	kills.append(pattern)
	game.score += (1900+450*rank)*game.multiplier()
	game.gear.scrap += 30+15*rank
	game.popup(unit.pos,"+"+str(30+15*rank)+" SCRAP",COLORS[pattern])
	game.sfx("rupture")
	leave(game)

func guard(damage):
	if pattern==0:
		return damage*[1.0,.46,.12][satellites.size()]
	return damage

func enhance(unit):
	if rank<=0:
		return
	var factor = 1+rank*(.46 if unit.elite or unit.kind=="pod" else .28)
	unit.hp = roundi(unit.hp*factor)
	unit.max = unit.hp

static func sprite(c,id,p,span,tint=Color.WHITE):
	var src = Rect2(id%3*512+2,id/3*512+2,508,508)
	var d = Vector2.ONE*span
	c.draw_texture_rect_region(Textures.fetch(ART),Rect2(p-d/2,d),src,tint)

func draw(game):
	draw_salvo(game)
	if approach>0:
		var shade = COLORS[pattern]
		var a = Vector2(lane,80)
		var b = Vector2(lane,218-43*approach)
		game.draw_line(a,b,Color(shade,.22),70)
		game.draw_line(a,b,shade,2)
		for sign_x in [-1,1]:
			game.draw_line(b,b+Vector2(sign_x*16,-22),shade,5,true)
	if not leader:
		return
	var p = leader.pos
	var color = COLORS[pattern]
	if pattern==0 and satellites:
		game.draw_circle(p,84,Color(color,.16))
		game.ring(p.x,p.y,84,color,3)
		for pod in satellites:
			game.draw_line(p,pod.pos,Color(color,.5),5,true)
	if pattern==2 and satellites.size()==2 and leader.age>3.8 and leader.age<TIME:
		var a = satellites[0].pos
		var b = satellites[1].pos
		var warning = link_time>1.4
		var tint = game.ORANGE if warning else game.AQUA
		if linked:
			game.draw_line(a,b,Color(color,.28),42,true)
			game.draw_line(a,b,color,20,true)
			game.draw_line(a,b,game.ICE,6,true)
		else:
			game.draw_dashed_line(a,b,tint,3 if warning else 2,17,true,true)
			if warning:
				for i in 7:
					var mark = a.lerp(b,(i+1)/8.0)
					var offset = Vector2(0,29*(2.52-link_time))
					game.draw_line(mark-offset,mark+offset,tint,4,true)
	if pattern==1:
		for pod in satellites:
			var hit = pod.target
			var ring_tint = color if pod.cd>.8 else game.ORANGE
			game.draw_circle(hit,154,Color(color,.13))
			game.ring(hit.x,hit.y,154,game.INK,6)
			game.ring(hit.x,hit.y,154,ring_tint,2.5)
			game.ring(hit.x,hit.y,154*pod.cd/2.6,ring_tint,2)
			game.draw_line(pod.pos,hit,Color(color,.53),2,true)
	for unit in [leader]+satellites:
		var center = unit.pos
		var boss = unit.kind=="officer"
		var width = 171 if boss else 86
		var id = pattern if boss else pattern+3
		sprite(game,id,center+Vector2(14,23),width,Color("060312b9"))
		sprite(game,id,center,width)
		if unit.flash>0 and not game.options.values.low_flash:
			game.halo(center,unit.radius*1.32,Color(game.ICE,.83))
		var y = center.y-unit.radius-31
		var w = 130 if boss else 66
		game.meter(center.x-w*.5,y,w,unit.hp/float(unit.max),color,7)
		if boss and y>110:
			var text = "%s   %02d"%[NAMES[pattern].to_upper(),maxi(0,ceili(TIME-unit.age))]
			game.frame(Rect2(center.x-65,y-26,130,26),game.INK,game.STEEL)
			game.middle(center.x,y-8,text,14,color,true)

# A side battery paints its firing lanes once. It cannot track the ship
# after the warning, and its rounds can be pulsed or intercepted normally.
func flank_attack(game,dt):
	if game.elapsed>=next_salvo and flanks.is_empty():
		var edge = 0 if side_index%2==0 else 1440
		var y = clampf(game.pilot.y,146,807)
		var dir = 1 if y<445 else -1
		flanks.append(Vector2(edge,y))
		if rank>=4:
			flanks.append(Vector2(1440-edge,y+dir*109))
		if rank==5:
			flanks.append(Vector2(edge,y+dir*218))
		game.sfx("lock")
		barrage = 1.75
		side_index += 1
	if flanks.is_empty():
		return
	barrage -= dt
	if barrage<=0:
		game.sfx("turret")
		for muzzle in flanks:
			var dir = 1 if muzzle.x==0 else -1
			for i in 4:
				game.shoot(muzzle,Vector2(dir*(625-i*95),0),20,true,false,"flak")
		next_salvo = game.elapsed+13.0-rank*1.3
		flanks.clear()

func draw_salvo(game):
	if game.fleet.ending or not game.flying:
		return
	for muzzle in flanks:
		var dir = 1 if muzzle.x==0 else -1
		var tint = game.ORANGE if barrage>.58 else game.RED
		var fade = clampf(1-barrage/1.75,.08,1)
		game.draw_dashed_line(muzzle,Vector2(1440-muzzle.x,muzzle.y),Color(tint,.39+.4*fade),2,19,true,true)
		game.draw_line(muzzle,muzzle+Vector2(1440*dir,0),Color(tint,.11),27)
		for i in 3:
			var tip = muzzle+Vector2(dir*(30+15*i+32*fade),0)
			for side in [-1,1]:
				game.draw_line(tip,tip+Vector2(-10*dir,10*side),tint,4,true)
