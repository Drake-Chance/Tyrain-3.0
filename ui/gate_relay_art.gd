extends RefCounted

const Wing = preload("res://ui/wing_art.gd")
const Crew = preload("res://ui/crew_link.gd")
const LIFE = [.59,.71,.48]
const BADGE = 1.8

static func mark(g,r):
	var b = r.incoming(g)
	if b:
		Crew.brackets(g,b.pos,g.pilot.direction_to(b.pos),g.arcade.hud.GOLD)

# The gates fold flat across the firing axis, leaving the actual incoming
# rounds, their warnings and the cockpit reticle above every relay effect.
static func aperture(g,p,ray,r,ink,alpha):
	g.draw_set_transform(p,Vector2.UP.angle_to(ray),Vector2(1,.47))
	g.draw_circle(Vector2.ZERO,r,Color(g.INK,alpha*.86))
	g.draw_arc(Vector2.ZERO,r,0,TAU,48,Color(ink,alpha*.32),10,true)
	g.draw_arc(Vector2.ZERO,r*.78,0,TAU,48,Color(ink,alpha),2,true)
	for i in 4:
		var angle = i*PI*.5
		g.draw_arc(Vector2.ZERO,r,angle-.47,angle+.47,12,Color(g.ICE,alpha),3,true)
		var d = Vector2.from_angle(angle+PI*.25)
		g.draw_line(d*r,d*(r+7),Color(ink,alpha),4,true)
	g.draw_set_transform(Vector2.ZERO)
	g.halo(p,r*1.6,Color(ink,alpha*.55))

static func crossfire(g,r,ink,alpha,reduced):
	var heat = 1.0 if reduced else clampf(1-(r.age-(r.volleys-1)*r.VOLLEY_INTERVAL)*8,0,1)
	for p in r.flanks:
		var ray = p.direction_to(r.aim)
		aperture(g,p,ray,23,ink,alpha)
		for side in [-1,1]:
			var start = p+ray.orthogonal()*side*8
			g.draw_line(start,start+ray*(19+heat*18),Color(ink,alpha*.75),2,true)
		g.draw_line(p,p+ray*(23+heat*27),Color(g.ICE,alpha*heat),3,true)

static func patch(g,r,ink,alpha,reduced):
	var radius = r.radius if reduced else lerpf(52,r.radius,1-pow(1-r.age/LIFE[1],4))
	g.draw_arc(r.center,radius,0,TAU,90,Color(ink,alpha*.18),11,true)
	for i in 8:
		var a = i*PI*.25
		g.draw_arc(r.center,radius,a-.31,a+.31,12,Color(ink,alpha*.91),2.6,true)
		g.draw_arc(r.center,radius-6,a-.21,a+.21,10,Color(ink,alpha*.55),1.2,true)
	for i in 4:
		var p = r.center+Vector2.from_angle(i*PI*.5+PI*.25)*radius*.67
		g.halo(p,28,Color(ink,alpha*.57))
		for d in [Vector2.RIGHT,Vector2.UP]:
			g.draw_line(p-d*7,p+d*7,Color(g.INK,alpha),7,true)
		for d in [Vector2.RIGHT,Vector2.UP]:
			g.draw_line(p-d*6,p+d*6,Color(ink,alpha),3.5,true)
	for p in r.contacts:
		g.draw_arc(p,7,0,TAU,12,Color(ink,alpha),2,true)

static func rail(g,r,ink,alpha,reduced):
	var p = r.center
	var tip = Vector2(p.x,80)
	var k = .65 if reduced else pow(1-r.age/LIFE[2],2)
	aperture(g,p,Vector2.UP,r.radius+7,ink,alpha)
	g.draw_line(p,tip,Color(ink,.14*alpha),r.radius*2,true)
	g.draw_line(p,tip,Color(ink,.35*alpha),10+16*k,true)
	g.draw_line(p,tip,Color(ink,alpha),4+6*k,true)
	g.draw_line(p,tip,Color(g.ICE,alpha),2+2*k,true)
	for side in [-1,1]:
		var offset = Vector2(side*r.radius,0)
		g.draw_line(p+offset,tip+offset,Color(ink,.45*alpha),1.5,true)
		for i in 9:
			var a = p+Vector2(0,-35-82*i-(0 if reduced else r.age*98))+offset*.55
			g.draw_line(a,a+offset*.38+Vector2(0,16),Color(ink,alpha*.89),2,true)
	for hit in r.contacts:
		g.halo(hit,48,Color(ink,alpha*.75))
		for side in [-1,1]:
			var v = Vector2(side,-.13*side)
			g.draw_line(hit+v*8,hit+v*(34+k*12),Color(g.ICE,alpha),2,true)

static func draw(g,r):
	if r.calls==0 or r.age>=BADGE or not g.flying or g.fleet.ending or g.gauntlet.choice or g.hive.choice:
		return
	var ink = Wing.COLORS[r.pilot]
	var reduced = g.options.values.reduced_motion
	var alpha = clampf((BADGE-r.age)*3.8,0,1)
	var x = 1205 if r.center.x<720 else 20
	var card = Rect2(x,95,215,56)
	if not card.grow(86).has_point(g.pilot):
		var color = Color(ink,alpha)
		g.cut_panel(card,Color(ink,.55*alpha))
		g.cut_panel(card.grow(-1),Color(g.INK,.95*alpha))
		g.box(x+1,96,3,42,color)
		Wing.model(g,Vector2(x+32,123),39,r.pilot,r.rank,0,Color(Color.WHITE,alpha))
		g.label(x+62,119,r.record.ROSTER[r.pilot][0],18,Color(g.ICE,alpha),true)
		g.caption(x+62,140,"GATE   /   "+r.record.service.SKILLS[r.pilot].to_upper(),16,color)
		for i in 5:
			var h = [4,11,17,9,5][i]
			if not reduced:
				h *= .76+.33*sin(r.age*16+i*2)
			g.box(x+177+i*5,113-h*.5,2,h,color)
	if r.age>=LIFE[r.pilot]:
		return
	var opacity = clampf((1-r.age/LIFE[r.pilot])*1.75,0,1)
	if g.options.values.low_flash:
		opacity *= .49
	match r.pilot:
		0: crossfire(g,r,ink,opacity,reduced)
		1: patch(g,r,ink,opacity,reduced)
		2: rail(g,r,ink,opacity,reduced)
