extends RefCounted

const Rigs = preload("res://ui/tide_rigs.gd")
const Craft = preload("res://ui/pursuit_craft.gd")
const Debris = preload("res://ui/tide_debris.gd")
const Fight = preload("res://world/tide_fight.gd")
const Tide = Fight.Tide
const ART = Rigs.ART
const COLORS = Rigs.COLORS
const MINT = Color("6effcf")
const BRASS = Color("ffc36a")
const SHADOW = Color("03071dd9")
const SIGHT = Rect2(-180,-180,1800,1260)

static func model(h,p,r,index):
	var scale = r/(122.0 if index==3 else 86.0)
	var basis = Transform2D(0,p).scaled_local(Vector2.ONE*scale)
	if index==3:
		Rigs.dredge(h,basis,0,0,0,Color.WHITE)
	else:
		Rigs.pump(h,basis,index,0,0,Color.WHITE)
	h.draw_set_transform(Vector2.ZERO)

static func glow(c,p,r,color,k):
	c.halo(p,r,Color(color,.52+.26*k))
	c.halo(p,r*.38,Color(color.lightened(.46),.59+.19*k))
	c.draw_circle(p,r*(.05+.08*k),color.lightened(.8),true,-1,true)

static func wake(c,basis,t,drive):
	c.draw_set_transform_matrix(basis)
	for side in [-1,1]:
		for i in 3:
			var f = fposmod(t*.65+i/3.,1.)
			var r = 100+22*f
			var start = PI*.5-side*1.36
			c.draw_arc(Vector2(0,-f*35),r,start-.53,start+.52,32,Color("78f6df",.47*(1-f)),2.5,true)
		var base = Vector2(56*side,-65)
		for i in 14:
			var f = fposmod(t*(.81+drive*.47)+i/14.,1.)
			var lane = Vector2(side*(18+34*sin(i*2.35)),-99-drive*103)
			var pos = base+lane*f
			var spray = (1-f)*(.63+.35*drive)
			c.halo(pos,15+19*f,Color("8affed",spray))
			c.draw_line(pos,pos+lane*.09,Color("d2fffe",spray),2.5,true)
	c.draw_set_transform(Vector2.ZERO)

static func sleeping_guard(c,e,p):
	# No exhaust, charging lights or lock-on reticle until the seal drops.
	var frame = c.FIGHTERS[e.kind]
	var src = frame[0]
	var k = frame[2]/src.size.x
	var rect = Rect2(p+(src.position-frame[1])*k,src.size*k)
	c.draw_texture_rect_region(c.Textures.fetch(c.FLEET),rect,src,Color("8b9dc9"))
	c.draw_circle(p,32,Color(c.AQUA,.13))
	c.draw_arc(p,32,0,TAU,34,Color(c.AQUA,.56),1.7,true)

static func seal(c,p,t):
	# The field has no live fire. Its dormant blue grille is distinct from
	# the mint breach and the amber charge timer of an active Dredge.
	c.draw_circle(p,115,Color(c.AQUA,.12))
	for j in 12:
		var a = PI*j/6
		c.draw_arc(p,115,a+.03,a+.49,14,c.INK,7,true)
		c.draw_arc(p,115,a+.03,a+.49,14,Color(c.AQUA,.73+.16*sin(t*1.8-a)),3,true)
	c.draw_circle(p,28,c.INK,true,-1,true)
	c.draw_arc(p,27,0,TAU,50,c.AQUA,2,true)
	c.draw_arc(p-Vector2(0,6),8,PI,TAU,19,c.ICE,3,true)
	c.cut_panel(Rect2(p-Vector2(13,5),Vector2(26,19)),c.AQUA,3)
	c.draw_line(p,p+Vector2.DOWN*8,c.INK,4,true)

static func screen(c,p,t):
	# The active charge screen still admits damage. Leave gaps between
	# the vanes in contrast to the solid seal over a dormant ship.
	for i in 10:
		var a = PI*i*.2
		var b = a+.5
		var path = PackedVector2Array([p+Vector2.from_angle(a)*106,
			p+Vector2.from_angle(a+.07)*116,p+Vector2.from_angle(b-.07)*116,
			p+Vector2.from_angle(b)*106])
		c.draw_polyline(path,Color(c.INK,.84),7,true)
		c.draw_polyline(path,Color(c.AQUA,.84+.16*sin(t*4-i*.63)),3.1,true)
		c.draw_line(path[1],path[2],Color(c.AQUA,.31),9,true)

static func breach(c,p,r,t):
	var core = 43 if r>90 else 31
	c.halo(p,core,Color(MINT,.41))
	c.draw_arc(p,core,0,TAU,48,c.INK,6,true)
	c.draw_arc(p,core,0,TAU,48,MINT,3,true)
	for j in 4:
		var a = j*PI*.5
		var axis = Vector2.from_angle(a+.5*t)
		var side = axis.orthogonal()*7
		var q = p+axis*(core+14+2*sin(t*4))
		var mark = PackedVector2Array([q+side,q-axis*8,q-side])
		c.draw_polyline(mark,c.INK,5,true)
		c.draw_polyline(mark,c.ICE,2.3,true)
		c.draw_arc(p,r+8,a+.18,a+1.39,22,c.INK,6,true)
		c.draw_arc(p,r+8,a+.18,a+1.39,22,MINT,2.7,true)

static func pump(c,e,basis,k,t,tint,vent):
	var index = e.tide
	var shade = basis.translated(Vector2(9,14))
	Rigs.piece(c,shade,Rigs.FOOT,Vector2.ONE*127,SHADOW)
	c.draw_set_transform(Vector2.ZERO)
	var accent = COLORS[index]
	c.halo(basis.origin,111,Color(accent,.25))
	Rigs.pump(c,basis,index,k,t,tint,vent)
	c.draw_set_transform(Vector2.ZERO)
	if e.stun>0:
		return
	for frame in Rigs.sockets(index,k,t):
		var lamp = frame.origin+Vector2.UP.rotated(frame.get_rotation())*[19,22,11][index]
		glow(c,basis*lamp,16+k*12,accent,k)
	glow(c,basis.origin,32+k*20,accent,k)

static func dredge(c,e,basis,k,t,tint,vent,still):
	var drive = 0 if still else 1 if e.rush>0 else minf(.44,e.motion.length()/300)
	var open = int(e.enraged)
	var shade = basis.translated(Vector2(9,16))
	Rigs.piece(c,shade,Rigs.KEEL,Vector2(161,211),SHADOW)
	for side in [-1,1]:
		Rigs.piece(c,shade.translated_local(Vector2(58*side,23)),Rigs.GRIP,Vector2(98,172),SHADOW)
	if not e.locked:
		wake(c,basis,t,drive)
	var color = COLORS[3]
	var source = c.run.tide.power
	if source>=0 and not e.locked:
		color = COLORS[source]
	Rigs.dredge(c,basis,k,t,open,tint,vent)
	c.draw_set_transform(Vector2.ZERO)
	if e.locked:
		seal(c,basis.origin,t)
		return
	if e.stun>0:
		return
	if c.run.tide.screen:
		screen(c,basis.origin,t)
	c.draw_set_transform_matrix(basis)
	for side in [-1,1]:
		var x = Rigs.rail(side,k,open)
		glow(c,Vector2(x,48+8*k),18+15*k,COLORS[3],k)
		for col in [-17,17]:
			var nozzle = Vector2(x+col,-77)
			if e.enraged or e.rush>0:
				var thrust = 42 if still else 33+drive*103+8*sin(t*13+col)
				Craft.jet(c,nozzle,Vector2.UP*thrust,9,COLORS[3],BRASS)
			glow(c,nozzle,20+8*drive,BRASS,drive)
	c.draw_set_transform(Vector2.ZERO)
	glow(c,basis.origin,28+k*36,color,k)

static func unit(c,e,p,t,still,quiet):
	var tint = Color("353f5c") if e.dormant else Color.WHITE
	if e.flash>0 and not quiet:
		tint *= Color(1.72,1.54,1.46)
	var angle = Vector2.DOWN.angle_to(e.aim) if e.tide>=3 else 0.0
	var basis = Transform2D(angle,p)
	var k = clampf(1-e.windup/e.duration,0,1) if e.windup>0 else 0.0
	if e.engaged and e.tide!=4 and c.run.tide.fields and c.run.tide.fields[0].live:
		k = 1
	var vent = int(e.stun>0) if still else smoothstep(0,.26,e.stun)
	c.halo(p,e.radius*1.6,Color(c.INK,.84))
	match e.tide:
		4:
			Rigs.battery(c,basis.translated(Vector2(4,7)),SHADOW)
			Rigs.battery(c,basis,tint)
			c.draw_set_transform(Vector2.ZERO)
			if not e.dormant:
				for side in [-1,1]:
					glow(c,basis*Vector2(side*6,39),8+13*k,COLORS[3],k)
		3:
			dredge(c,e,basis,k,t,tint,vent,still)
		_:
			pump(c,e,basis,k,t,tint,vent)
	if e.hp<e.max*.5:
		Debris.smoke(c,basis*(Vector2(.6,.32)*e.radius),t,e.radius/113.,quiet)
	if e.stun>0:
		breach(c,p,e.radius,t)

static func meter(e,p,pilot,radio=false,crew=false):
	var size = Vector2(52 if e.tide==4 else 114,10)
	var distance = e.radius+(24 if e.tide==3 else 17)
	var clear = Rect2(pilot-Vector2(61,61),Vector2(122,122))
	for side in [-1,1]:
		var q = (p+Vector2(0,distance*side)).round()
		var rect = Rect2(q-size*.5,size)
		if not Rect2(4,86,1432,711).encloses(rect):
			continue
		if radio and Rect2(20,575,474,110).intersects(rect):
			continue
		if crew and Rect2(22,104,242,108).intersects(rect):
			continue
		if not clear.intersects(rect) and not Rect2(1152,105,264,134).intersects(rect):
			return rect
	return Rect2()

static func status(c,e,p,d):
	if e.dormant or (not e.engaged and e.max==e.hp):
		return
	var target = is_same(e,c.run.target)
	if target and e.stun<=0 and not (e.tide==3 and c.run.tide.screen):
		for i in 4:
			var a = (i+.5)*PI*.5
			c.draw_arc(p,e.radius+13,a-.2,a+.2,10,Color(c.AQUA,.9),2.3,true)
	var bar = meter(e,p,c.run.pos+d,c.radio.left>0,c.run.record.enlisted())
	if not bar.has_area():
		return
	var ink = MINT if e.stun>0 else c.RED if e.tide==4 or e.enraged else BRASS
	c.cut_panel(bar,c.INK,4)
	c.meter(bar.position.x+3,bar.position.y+3,bar.size.x-6,e.hp/float(e.max),ink,4)

static func paint(c,d):
	var run = c.run
	var quiet = c.options.values.low_flash
	var still = c.options.values.reduced_motion
	var t = 0.0 if still else c.clock
	for i in 4:
		var p = (run.tide.wreck if i==3 else Tide.SITES[i])+d
		if SIGHT.has_point(p) and run.record.taken.has(Tide.id(i)):
			Debris.wreck(c,p,i,t,quiet)
		if i<3:
			for j in 2:
				var q = Fight.battery_pos(i,j)+d
				if SIGHT.has_point(q) and run.record.taken.has(Fight.battery_id(i,j)):
					Debris.wreck(c,q,4,t,quiet)
	# Surface installations sit beneath flying craft, bullet hits and locks.
	for e in run.enemies:
		if e.get("tide",-1)>=0 and SIGHT.has_point(e.pos+d):
			unit(c,e,e.pos+d,t,still,quiet)
