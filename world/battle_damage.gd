extends RefCounted

const Hardware = preload("res://world/hardware.gd")
const Hull = preload("res://world/airframes.gd")
const THRESHOLDS = [.85,.63,.43,.24]
const HEAT = Color("ff742e")
const SOOT = Color("191623")
const LIFE = .53
const MAX_SMOKE = 36
var scars = []
var welding = []
var smoke = []
var clock = .0
var rest = .0
var alert = .0
var repairs = .0
var warning = false
var courier = preload("res://world/repair_drone.gd").new()

func reset():
	courier.reset()
	scars.clear()
	smoke.clear()
	welding.clear()
	alert = .0
	clock = .0
	rest = .0
	repairs = .0
	warning = false

func anchor(g,scar,origin,scale_factor,frame):
	var id = g.gear.airframe
	var socket = Hardware.port(id,scar.mount,scar.side,frame)
	return origin+socket*scale_factor*Hull.SPAN[id]

func port(g,scar):
	return anchor(g,scar,g.pilot,g.flight_fx.SCALE,g.flight_fx.pose(g))

func add_hit(g,normal):
	var ratio = g.hull/maxf(1,g.stats[5])
	var sign_x = -1 if normal.x<0 else 1
	# Fill the side that was struck first. A heavy blow can leave more than
	# one mark. Mounts are cosmetic anchors, never broken inventory items.
	var occupied = []
	for scar in scars:
		occupied.append(scar.side*scar.mount)
	for ref in [5*sign_x,sign_x,-5*sign_x,-sign_x]:
		if scars.size()>=4 or ratio>THRESHOLDS[scars.size()]:
			break
		if ref in occupied:
			continue
		var mark = {"side":signi(ref),"mount":absi(ref),"age":.0}
		scars.append(mark)
		occupied.append(ref)
	if ratio<=THRESHOLDS.back() and g.hull>0 and not warning:
		warning = true
		alert = 1.9
		g.sfx("critical")

func mend(g):
	var ratio = g.hull/maxf(1,g.stats[5])
	if ratio>.32:
		warning = false
	while scars and ratio>THRESHOLDS[scars.size()-1]:
		var mark = scars.pop_back()
		mark.age = .0
		if welding.size()>=4:
			welding.pop_front()
		welding.append(mark)
		if repairs<=0:
			g.sfx("weld",port(g,mark).x)
			repairs = 1.2
	if ratio>THRESHOLDS.back():
		alert = 0

func tick(g,dt):
	courier.tick(g,dt)
	clock += dt
	rest -= dt
	repairs -= dt
	alert = maxf(.0,alert-dt)
	for scar in scars:
		scar.age += dt
	for i in range(welding.size()-1,-1,-1):
		welding[i].age += dt
		if welding[i].age>.57:
			welding.remove_at(i)
	if g.options.values.reduced_motion:
		smoke.clear()
		return
	for i in range(smoke.size()-1,-1,-1):
		var s = smoke[i]
		s.t += dt
		if s.t>=LIFE:
			smoke.remove_at(i)
			continue
		s.p += s.v*dt
		s.v.x *= exp(-3.0*dt)
		s.v.y += 140*dt
	if rest>0 or not scars:
		return
	rest = .058
	for scar in scars:
		if scars.size()<2 and scar.age>1.2:
			continue
		var phase = clock*15.7+scar.side*2.6+scar.mount
		var gust = Vector2(sin(phase)*36,131+25*cos(phase))+.22*g.velocity.limit_length(321)
		if smoke.size()>=MAX_SMOKE:
			smoke.pop_front()
		smoke.append({"p":port(g,scar),"v":gust,"t":.0,"k":phase})

func trails(g):
	if g.options.values.reduced_motion:
		return
	var living = g.Gear.Bio.alien(g.gear.equipped[5])
	var glow = g.Gear.Bio.BIO if living else HEAT
	for s in smoke:
		var life = s.t/LIFE
		var alpha = 1.0-life
		var radius = 7+17*life
		g.halo(s.p,radius*1.54,Color(SOOT,.83*alpha))
		g.halo(s.p,radius,Color(Color("a29bab"),.41*alpha))
		if not g.options.values.low_flash and s.t<.22:
			var p = s.p+Vector2.from_angle(s.k)*life*11
			g.draw_line(p,p+s.v*.031,Color(glow,alpha),1.5,true)

func plate(g,origin,scale_factor,frame):
	if not scars and not welding:
		return
	var still = g.options.values.reduced_motion
	var living = g.Gear.Bio.alien(g.gear.equipped[5])
	var ember = g.Gear.Bio.BIO if living else HEAT
	for scar in scars:
		var p = anchor(g,scar,origin,scale_factor,frame)
		var pulse = 1 if still or g.options.values.low_flash else .9+.16*sin(clock*17+scar.side+scar.mount)
		var turn = .17*scar.side+.63*scar.mount
		var heat = pulse*(1.14 if scar.mount==5 else .88)
		g.draw_set_transform(p,turn,Vector2(scale_factor*scar.side,scale_factor)*heat)
		g.halo(Vector2.ZERO,39,Color(SOOT,.94))
		for k in 6:
			var q = Vector2.from_angle(k*2.35+scar.side)*(.8+1.88*k)
			g.draw_circle(q,9-.43*k,Color(SOOT,.88))
		for k in 4:
			var a = Vector2.from_angle(k*1.83+scar.mount)
			var b = a.rotated(.45*scar.side)
			var tip = a*25+b*3
			g.draw_polyline(PackedVector2Array([a*4,a*14,b*17,tip]),g.INK,3.1,true)
			g.draw_polyline(PackedVector2Array([a*4,a*14,b*17,tip]),Color(ember,.91),1.5,true)
		g.halo(Vector2.ZERO,27*pulse,Color(ember,.87))
		g.poly([-9,-3,-2,-4,3,-7,7,-2,6,6,1,8,-5,6,-4,2],ember)
		g.poly([-7,-1,2,-4,5,1,-1,5],ember.lightened(.65))
		if not still and not g.options.values.low_flash:
			for i in 4:
				var a = fposmod(scar.age*3.8+i*.25,1)
				var start = Vector2(sin(i*1.7+scar.age*5)*14,6+a*48)
				g.draw_line(start,start+Vector2(2,8),Color(ember.lightened(.68),1-a),3,true)
		g.draw_set_transform(Vector2.ZERO)
	for scar in welding:
		var p = anchor(g,scar,origin,scale_factor,frame)
		var t = scar.age/.57
		var w = (30 if still else 23+48*t)*scale_factor
		var tint = Color(g.GREEN,1-smoothstep(.36,1,t))
		if not g.options.values.low_flash:
			g.halo(p,w*1.6,Color(tint,.7*(1-t)))
		g.ring(p.x,p.y,w,tint,2)
		var bar = maxf(3,w*.54)
		g.draw_line(p-Vector2.RIGHT*bar,p+Vector2.RIGHT*bar,tint,2)
		g.draw_line(p-Vector2.UP*bar,p+Vector2.UP*bar,tint,2)

func hud(g):
	if alert<=0:
		return
	var p = g.pilot+Vector2(0,77 if g.pilot.y<209 else -72)
	p.x = clampf(p.x,78,1362)
	g.frame(Rect2(p.x-70,p.y-15,140,28),g.INK,g.RED)
	g.middle(p.x,p.y+5,"HULL  %d%%"%maxi(1,ceili(100*g.hull/maxf(1,g.stats[5]))),16,g.RED,true)

# A scorched cable socket is visible from the instant the corresponding pod
# goes dark. It travels with the carrier even during the final spin.
static func breaches(g,e):
	var sites = []
	if e.boss:
		for pod in g.fleet.stations:
			if is_same(pod.host,e) and pod.hp<=0:
				sites.append(Vector2(pod.side*77,1))
	if e.hp<=e.max*.48:
		sites.append(Vector2(-.31,-.38)*e.radius)
	if e.hp<=e.max*.21:
		sites.append(Vector2(.22,.45)*e.radius)
	return sites

func hostile(g,e,heading):
	var still = g.options.values.reduced_motion
	var calm = g.options.values.low_flash or still
	for spot in breaches(g,e):
		var center = e.pos+spot.rotated(heading)
		var size = .79 if e.boss else .52
		var t = 0.0 if still else clock
		g.draw_set_transform(center,heading,Vector2.ONE*size)
		g.halo(Vector2.ZERO,45,Color(SOOT,.98))
		for i in 8:
			var dir = Vector2.from_angle(i*2.38+spot.x*1.79)
			var edge = dir*(16+11*sin(i*5.3))
			g.draw_line(Vector2.ZERO,edge,SOOT,7,true)
			g.draw_line(Vector2.ZERO,edge,HEAT,1.5,true)
			g.draw_circle(dir*9,8,SOOT)
		var glow = 33 if calm else 34+9*sin(t*26+spot.x)
		g.halo(Vector2.ZERO,glow,Color(HEAT,.98))
		g.draw_circle(Vector2.ZERO,8,HEAT)
		g.draw_circle(Vector2.ZERO,4,Color("ffdda0"))
		g.draw_set_transform(Vector2.ZERO)
		if still:
			continue
		for i in 8:
			var f = fposmod(.125*i+t*1.7,1)
			var puff = center+Vector2(sin(t*5+spot.x-i*4.3)*12*f,-92*f)*size
			g.halo(puff,(15+28*f)*size,Color(SOOT,.88*(1-f)))
			if not calm and f<.45:
				g.draw_line(puff,puff+Vector2(sin(i)*3,-6),Color(HEAT,.93-2*f),2,true)
