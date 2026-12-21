extends RefCounted

const Rules = preload("res://world/explore_special.gd")
const Mirror = preload("res://ui/special_mirror.gd")
const Storm = preload("res://ui/special_storm.gd")
const COLORS = Rules.Fits.COLOR
const ICE = Color("e3f9ff")
const INK = Color("030d1a")
const EMBER = Color("ff8035")
const CORE = Color("ffe9a3")
const MINT = Color("61f5b8")
const VIEW = Rect2(-80,-80,1600,1060)

# Six separate contacts drain as one clock, clear of the invulnerability
# indicator. Cooldown only appears on the HUD, so an idle pilot stays clean.
static func contacts(c,p,id,ratio,fade):
	for i in 6:
		var n = clampf(ratio*6-i,0.,1.)
		var angle = i*TAU/6.-PI*.5+.09
		var span = TAU/6.-.18
		c.draw_arc(p,56,angle,angle+span,12,Color(INK,.72*fade),5,true)
		if n>.005:
			c.draw_arc(p,56,angle,angle+span*n,12,Color(COLORS[id],fade),2.4,true)

static func exhaust(c,d,b,power):
	var axis = b.v.normalized()
	var end = b.pos+d-axis*16
	var back = end-axis*26
	var side = axis.orthogonal()
	c.halo(end,31,Color(EMBER,.73*power))
	for sign_x in [-1,1]:
		var vane = side*sign_x
		c.draw_line(end+vane*5,back+vane*8,Color(EMBER,.79*power),2.6,true)
		c.draw_line(end+vane*5,end+vane*6-axis*10,Color(CORE,power),1.6,true)

static func firestorm(c,d,h,t,fade,still,quiet):
	var map = c.run.map
	var axis = h.last_axis
	var power = fade*(.64 if quiet else 1.)
	var kick = 0. if still else 1.-smoothstep(0.,.37,maxf(0,t-maxi(0,h.volley-1)*Rules.INTERVAL))
	# Keep the last launch bearing when a pilot changes targets between salvos.
	for i in range(-2,3):
		var dir = axis.rotated(Rules.SPREAD*i)
		var side = dir.orthogonal()
		var muzzle = Rules.muzzle(c.run,axis,i)
		var point = muzzle+dir*(46+5*kick)
		if not map.passable(point,7) or not map.clear_ray(muzzle,point,7):
			continue
		var nozzle = point+d
		var vane = PackedVector2Array([nozzle+side*6-dir*3,nozzle+dir*6,nozzle-side*6-dir*3])
		c.draw_polyline(vane,Color(INK,fade),6.,true)
		c.draw_polyline(vane,Color(CORE if kick>.52 else EMBER,power),2.8,true)
		if kick>0:
			var end = point+dir*(12+26*kick)
			if map.passable(end,2) and map.clear_ray(point,end,2):
				var tip = nozzle+dir*12
				c.halo(tip,34,Color(EMBER,kick*power))
				c.draw_line(tip,end+d,Color(CORE,kick*power),2.4,true)
	if not still:
		for shot in c.run.rounds:
			if shot.get("special",-1)==0 and VIEW.has_point(shot.pos+d):
				exhaust(c,d,shot,power)

static func cross(c,p,size,power):
	for dir in [Vector2.UP,Vector2.RIGHT]:
		c.draw_line(p-dir*size,p+dir*size,Color(INK,power*.83),size*.92,true)
	for dir in [Vector2.UP,Vector2.RIGHT]:
		c.draw_line(p-dir*size,p+dir*size,Color(MINT,power),size*.56,true)

static func mend(c,p,t,fade,still,quiet,wing):
	var scale = .66 if wing else 1.
	var charge = .62 if still else fposmod(t,1.)
	var radius = (62+27*(1.-charge))*scale
	var light = fade*(.77 if quiet else 1.)
	for i in 2 if wing else 3:
		var angle = (PI*i if wing else TAU*i/3.)+(.0 if still else t*.55)-PI*.5
		var center = p+Vector2.from_angle(angle)*radius
		var span = .24*charge+.11
		if not still:
			c.draw_arc(p,radius,angle-span,angle+span,12,Color(MINT,sin(PI*charge)*light*.69),2.4,true)
		c.halo(center,28*scale,Color(MINT,.57*light))
		cross(c,center,7.5*scale,light)
		c.draw_circle(center,1.7*scale,Color(ICE,light))

static func recovery(c,d,t,fade,still,quiet):
	var run = c.run
	mend(c,run.pos+d,t,fade,still,quiet,false)
	if run.record.enlisted() and run.wing_hp>0 and VIEW.has_point(run.wing+d):
		mend(c,run.wing+d,t,fade,still,quiet,true)

static func paint(c,d):
	var h = c.run.get("special")
	if not h or h.active<0:
		return
	var still = c.options.values.reduced_motion
	var quiet = c.options.values.low_flash
	var duration = Rules.LENGTH[h.active]
	var t = clampf(duration-h.left,0.,duration)
	var fade = smoothstep(0.,.15,h.left)
	contacts(c,c.run.pos+d,h.active,h.left/duration,fade)
	match h.active:
		0: firestorm(c,d,h,t,fade,still,quiet)
		1: Mirror.paint(c,d,h,t,fade,still,quiet)
		2: Storm.paint(c,d,h,t,fade,still,quiet)
		3: recovery(c,d,t,fade,still,quiet)
