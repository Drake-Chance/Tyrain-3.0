extends RefCounted

# A single formation forms, commits to a firing line and then peels away.
# Members keep their usual collision, loot and XP rules in the main enemy list.
const NAMES = ["Scissors","Spearhead","Bulwark"]
const TINT = Color("ffd064")
const HINT = "Destroy the marked leader before the ring closes"
const AIM = 1.65
const FIRE = 2.72
const EXIT = 3.53
const END = 5.7
const KINDS = ["weaver","dart","rail"]
var members = []
var leader = null
var t = 0.0
var fired = 0
var pattern = 0
var target = Vector2.ZERO
var mirrored = 1
var origin = Vector2.ZERO
var sent = 0
var stopped = 0
var escaped = 0
var released = 0

func reset():
	members.clear()
	leader = null
	t = 0
	sent = 0
	stopped = 0
	escaped = 0
	released = 0

func scheduled(game):
	if (game.difficulty==0 and game.command.rank==0) or game.field.convoy.groups.is_empty():
		return false
	if game.wave==3 or game.beat!=1:
		return false
	return game.wave in [1,2,4,5,6]

func deploy(game):
	pattern = (sent+game.sector)%3
	mirrored = 1 if (sent+game.sector)%2==0 else -1
	t = 0
	fired = 0
	sent += 1
	members.clear()
	origin = Vector2(clampf(game.pilot.x+(245 if game.pilot.x<720 else -245),425,1015),240)
	var scale_factor = game.Challenge.HULL[game.difficulty]*(1.0+.12*game.sector+.09*game.wave)*(1+.18*game.command.rank)
	for i in 5:
		var lead = i==2
		var e = game.spawn_enemy("heavy" if lead else KINDS[pattern],720,0,mirrored)
		e.squad = i
		e.marked = lead
		e.hp = roundi((197 if lead else 48 if pattern!=2 else 68)*scale_factor)
		e.max = e.hp
		e.pos = position(i,0)
		e.dir = Vector2.DOWN
		e.cd = FIRE
		members.append(e)
		if lead:
			leader = e
	if sent==1 and game.field.alert<=0:
		game.field.radio(HINT)
		game.field.alert = FIRE

func station(i):
	var column = mirrored*(i-2)
	var n = absf(column)
	match pattern:
		0: return origin+Vector2(column*176,34*n*n-42)
		1: return origin+Vector2(column*103,95-n*86)
	return Vector2(720+column*265,190+38*n)

func position(i,age):
	var p = station(i)
	var column = mirrored*(i-2)
	var side = signf(column) if i!=2 else mirrored
	var n = absf(column)
	if age<AIM:
		var f = clampf(age/AIM,0,1)
		var start = Vector2(p.x-column*85,-90-n*70)
		var curve = Vector2(0,0)
		match pattern:
			0:
				start.x = 720+mirrored*(590-n*105)
				curve = Vector2(-mirrored*350,113)
			1:
				start.x = 720-column*284
				curve = Vector2(side*260,-50*n)
			2:
				start.x = 720+column*95
				curve = Vector2(41*column,96)
		return start.lerp(p,smoothstep(0,1,f))+curve*4*f*pow(1-f,2)
	if age<=EXIT:
		return p
	var f = clampf((age-EXIT)/(END-EXIT),0,1)
	var end = Vector2(720+side*(810+n*44),643+120*n)
	var control = Vector2(p.x+side*252,510+63*n)
	if pattern==1:
		end = Vector2(p.x+side*50,1075)
		control = Vector2(p.x+side*212,675)
	if pattern==2:
		end = Vector2(p.x-column*122,-192)
		control = Vector2(p.x-side*285,505)
	return p.bezier_interpolate(p,control,end,f)

func lock(game):
	var lead = (game.velocity*.19).limit_length(100.0) if game.difficulty>=2 else Vector2.ZERO
	target = (game.pilot+lead).clamp(Vector2(60,120),Vector2(1380,826))
	for e in members:
		var column = mirrored*(e.squad-2)
		var p = target
		if pattern==0:
			p.x -= column*67
		elif pattern==1:
			p.x += column*89
		else:
			p.x = e.pos.x+(target.x-e.pos.x)*.35
		e.dir = e.pos.direction_to(p)
		if e.dir.length_squared()<.1:
			e.dir = Vector2.DOWN
	game.sfx("lock",leader.pos.x,.9)

func volley(game):
	var sound_pos = 720
	for e in members:
		if e.hp<=0:
			continue
		var offset = e.dir*e.radius
		var v = e.dir*(274+12*game.sector)
		match pattern:
			0:
				for side in [-1,1]:
					game.shoot(e.pos+offset,v.rotated(.085*side),11,true,false,"shard")
			1:
				var spread = [-.13,0,.13][fired]
				game.shoot(e.pos+offset,v.rotated(spread)*1.14,12,true,false,"tracer")
			2:
				for side in [-1,0,1]:
					var torpedo = side==0
					game.shoot(e.pos+offset,v.rotated(side*.23),16 if torpedo else 10,true,false,"torpedo" if torpedo else "flak")
		sound_pos = e.pos.x
	if leader:
		leader.marked = false
	fired += 1
	released += 1
	game.sfx("turret",sound_pos,.97)

func tick(game,dt):
	if members.is_empty():
		return
	var before = t
	t += dt
	for e in members:
		var p = position(e.squad,t)
		e.tilt = lerpf(e.tilt,clampf((e.pos.x-p.x)/dt*.00076,-.68,.68),1-exp(-dt*11))
		e.age += dt
		e.pos = p
		e.cd = FIRE-t if fired==0 else 1.0
		e.flash -= dt
	if before<AIM and t>=AIM and leader:
		lock(game)
	var count = [2,3,1][pattern]
	if (fired or leader) and fired<count and t>=FIRE+fired*.26:
		volley(game)
	if t>=END:
		for e in members:
			game.enemies.erase(e)
		escaped += members.size()
		members.clear()
		leader = null

func down(game,e):
	members.erase(e)
	if not is_same(leader,e):
		return
	leader = null
	if not fired:
		if game.field.notice==HINT:
			game.field.alert = 0
		stopped += 1
		game.score += 1500
		game.mastery.bank(game,1)
		game.popup(e.pos+Vector2(0,-65),"LINK BROKEN   +1500",game.GREEN)
		game.sfx("fracture",e.pos.x)
		for ship in members.duplicate():
			if ship.hp>0:
				game.strike(ship,ship.hp*5,game.Logbook.SURFACE)

func signals(game):
	if not leader or fired:
		return
	for e in members:
		if not is_same(e,leader):
			game.draw_line(leader.pos,e.pos,Color(game.INK,.5),5,true)
			game.draw_dashed_line(leader.pos,e.pos,Color(TINT,.75),2,12,true,true)
		if t>=AIM:
			var begin = e.pos+e.dir*e.radius
			var fraction = (t-AIM)/(FIRE-AIM)
			var far = begin+e.dir*lerpf(39,269,fraction)
			game.draw_line(begin,far,Color(game.INK,.7),6,true)
			game.draw_dashed_line(begin,far,game.RED,2,10,true,true)
			game.halo(begin,25,Color(game.ORANGE,.4+fraction*.42))

func marker(game):
	if not leader or fired:
		return
	var p = leader.pos
	var k = clampf((FIRE-t)/(FIRE-.62),0,1)
	game.ring(p.x,p.y,55,Color(game.INK,.85),7)
	game.draw_arc(p,55,-PI/2,TAU*k-PI/2,48,TINT if t<AIM else game.RED,4,true)
	for sign_x in [-1,1]:
		game.chevron(p+Vector2(69*sign_x,0),TINT,1.15,-sign_x)
	game.cut_panel(Rect2(p.x-82,p.y+58,164,39),Color(game.INK,.9),6)
	game.middle(p.x,p.y+76,NAMES[pattern].to_upper()+"   /   %.1fs"%(FIRE-t),15,TINT,true)
	game.meter(p.x-68,p.y+84,136,float(leader.hp)/leader.max,TINT,5)
