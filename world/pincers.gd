extends RefCounted

const Rig = preload("res://world/pincer_rig.gd")
const MARK = Color("ffbf5a")
const VULNERABLE = Color("92ffaf")
const MAGENTA = Color("ff84bf")
const WARN = 1.42
const STRIKE = .46
const HOLD = 1.18
const RETURN = .74
const LENGTH = WARN+STRIKE+HOLD+RETURN
var arms = []
var severed = 0
var rig
var interruptions = 0

func reset():
	arms.clear()
	severed = 0
	interruptions = 0
	if rig:
		rig.clear()

func birth(g):
	reset()
	if not rig and DisplayServer.get_name()!="headless":
		rig = Rig.new()
		g.add_child(rig)
	for side in [-1,1]:
		var claw = g.hive.spawn(g,g.hive.CLAW,720+side*289,-160,side)
		claw.radius = 41
		claw.t = -3.7 if side<0 else -7.3
		claw.target = Vector2.ZERO
		claw.from = Vector2.ZERO
		claw.stunned = false
		arms.append(claw)

func sever(g,e):
	if not e in arms:
		return
	severed += 1
	arms.erase(e)
	g.hive.pot += 1
	g.score += 3500
	if rig:
		rig.remove(e.side)
	g.sfx("rupture",e.pos.x,.79)
	g.field.radio("Razor unlocked    /    Finish the Empress" if severed==2 else "One claw down    /    Sever both to earn Razor")

func vulnerable(e):
	return e.t>=WARN+STRIKE and e.t<WARN+STRIKE+HOLD

func interrupt(g):
	for e in arms:
		if e.t<0 or e.t>=WARN+STRIKE:
			continue
		interruptions += 1
		e.target = e.pos
		e.t = WARN+STRIKE
		e.stunned = true
		g.popup(e.pos,"STUN",VULNERABLE)
		g.sfx("reform",e.pos.x,.81)

func move(g,e,dt):
	var anchor = g.hive.heart.pos+Vector2(206*e.side,41)
	var home = (anchor+Vector2(e.side*(87+sin(e.age*2)*52),191+cos(e.age*2.36+e.side)*46)).clamp(Vector2(70,65),Vector2(1370,673))
	var was = e.t
	e.t += dt
	if was<0 and e.t>=0:
		e.stunned = false
		e.target = g.pilot.clamp(Vector2(70,189),Vector2(1370,779))
		e.from = home
		g.sfx("lock",e.target.x,.82)
	if e.t<0:
		e.pos = home if anchor.y>0 else anchor+Vector2(e.side*87,41)
	elif e.t<WARN:
		e.pos = e.from+Vector2.UP*48*smoothstep(0,WARN,e.t)
	elif e.t<WARN+STRIKE:
		var fraction = smoothstep(WARN,WARN+STRIKE,e.t)
		e.pos = (e.from+Vector2.UP*48).lerp(e.target,fraction)
		if e.pos.distance_squared_to(g.pilot)<68*68:
			g.damage(36,e.pos-g.pilot)
	elif e.t<WARN+STRIKE+HOLD:
		e.pos = e.target
		if was<WARN+STRIKE and not e.stunned:
			g.sfx("detonate",e.pos.x,.74)
			g.burst(e.pos,MAGENTA,23)
			g.fan(e,7+2*g.difficulty,e.age,216,TAU/(7+2*g.difficulty),16)
	else:
		e.pos = e.target.lerp(home,smoothstep(LENGTH-RETURN,LENGTH,e.t))
		if e.t>=LENGTH:
			e.t = -(5.5-.65*g.difficulty)
	if rig:
		rig.place(e,anchor,vulnerable(e))

func shadow(g):
	if not rig or g.fleet.ending or not arms:
		return
	var texture = rig.get_texture()
	g.draw_texture_rect(texture,Rect2(19,31,1440,900),false,Color("04061595"))
	g.draw_texture_rect(texture,Rect2(0,0,1440,900),false)

func paint(g,e):
	if e.t>=0 and e.t<WARN:
		var f = e.t/WARN
		var p = e.target
		g.draw_dashed_line(e.pos,p,g.INK,6,16)
		g.draw_dashed_line(e.pos,p,MARK,2,16)
		g.draw_circle(p,65,Color(MARK,.12))
		g.ring(p.x,p.y,65,g.INK,6)
		g.ring(p.x,p.y,65,MARK,2)
		g.draw_arc(p,65,-PI/2,-PI/2+f*TAU,52,MARK,6,true)
		g.box(p.x-31,p.y-95,62,22,g.INK)
		g.middle(p.x,p.y-79,"CLAW",15,MARK,true)
	if e.pos.y>69:
		var hue = VULNERABLE if vulnerable(e) else MAGENTA
		g.meter(e.pos.x-35,e.pos.y-55,70,float(e.hp)/e.max,hue,6)
		if vulnerable(e):
			g.ring(e.pos.x,e.pos.y,45,hue,2)
			g.middle(e.pos.x,e.pos.y-65,"×2",17,hue,true)
		if e.flash>0 and not g.options.values.low_flash:
			g.halo(e.pos,76,Color(MARK,.85))
