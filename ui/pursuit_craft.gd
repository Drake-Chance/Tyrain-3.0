extends RefCounted

const Art = preload("res://ui/pursuit_art.gd")
const GOLD = Art.GOLD
const PLAYFIELD = Rect2(0,80,1440,726)
const COUNTER = {
	"Rush":["DASH THROUGH CHARGE","SIDESTEP THE CHARGE"],
	"Mines":["PULSE THE MINES","ESCAPE THE BLASTS"],
	"Wave":["DASH THROUGH WAVE","MOVE TO THE GAP"],
	"Crosshairs":["DASH THROUGH BEAM","LEAVE THE CROSSHAIRS"]
}
const HAZARD = {"mine":"Mines","cross":"Crosshairs","ring":"Wave"}

static func cue(e,run):
	if not e.engaged:
		return "OPTIONAL    /    ACE"
	if e.stun>0:
		return "EXPOSED    /    %.1fs"%(ceilf(e.stun*10)*.1)
	if e.ward:
		return "DASH ACROSS LINKS" if run.dash<=0 else "DESTROY LINK SHIPS"
	var action = e.hint if e.windup>0 else ""
	if e.rush>0:
		action = "Rush"
	else:
		for h in run.pursuit.hazards:
			if not h.hit:
				action = HAZARD[h.kind]
				break
	if COUNTER.has(action):
		var ready = run.charge<=0 if action=="Mines" else run.dash<=0
		if action=="Mines" and ready:
			ready = run.pursuit.hazards.any(func(h): return not h.live)
		return COUNTER[action][0 if ready else 1]
	if action:
		return action.to_upper()
	return "OVERDRIVE" if e.enraged else "ACE    /    "+e.style.to_upper()

static func title_rect(p,hero,radio=false):
	# Keep the captain, the pilot and the inbound lane visible. If the
	# HUD leaves no room above or below, move beside the captain instead.
	var half = Vector2(108,26.5)
	var x = clampf(p.x,122,1318)
	var y = clampf(p.y,115,777)
	var dy = 111 if p.y>=hero.y else -111
	var dx = 181 if p.x<hero.x else -181
	var radar = Rect2(1158,108,254,124)
	var comms = Rect2(22,578,469,104)
	var pilot = Rect2(hero-Vector2(53,54),Vector2(106,108))
	for center in [Vector2(x,p.y+dy),Vector2(x,p.y-dy),Vector2(p.x+dx,y),Vector2(p.x-dx,y)]:
		var plate = Rect2(center-half,half*2)
		if not PLAYFIELD.encloses(plate.grow(3)) or pilot.intersects(plate):
			continue
		if radar.intersects(plate) or (radio and comms.intersects(plate)):
			continue
		return plate
	return Rect2(Vector2(x,clampf(p.y+dy,115,777))-half,half*2)

static func title(c,e,p):
	if not PLAYFIELD.has_point(p):
		return
	var plate = title_rect(p,c.run.pos+c.offset(),c.radio.left>0)
	var border = c.GREEN if e.stun>0 else c.RED if e.enraged else GOLD
	var ink = c.AQUA if e.ward else border
	c.cut_panel(plate.grow(2),Color("030712dc"),6)
	c.cut_panel(plate,border,6)
	c.cut_panel(plate.grow(-1.4),Color("090f1aef"),6)
	var center = plate.get_center()
	var x = plate.position.x
	var y = center.y
	c.box(x+2,y-24,37,42,Color(border,.09))
	Art.badge(c,Vector2(x+20,y-4),13,border)
	c.label(x+47,y-6,e.title,17,c.ICE,true)
	c.caption(x+47,y+12,cue(e,c.run),15,ink)
	c.meter(x+5,y+20,206,e.hp/float(e.max),border,5)
	for i in 3:
		c.box(x+5+51.5*(i+1),y+19,2,6,c.INK)

static func jet(c,p,direction,width,tint,glint):
	var side = Vector2(width,0)
	var end = p+direction
	c.draw_polygon(PackedVector2Array([p-side,p+side,end]),
		PackedColorArray([Color(tint,.9),Color(tint,.9),Color(tint,.09)]))
	c.draw_colored_polygon(PackedVector2Array([p-side*.43,p+side*.43,p.lerp(end,.75)]),Color(glint,.91))
	c.halo(p,width*4.1,Color(tint,.77))

static func exhaust(c,e,basis,k):
	var ink = Art.COLORS[e.ace]
	var color = ink.lerp(c.ORANGE,.69) if e.enraged else ink
	var still = c.options.values.reduced_motion
	var length = 19.0 if still else 43.0+3.2*sin(e.age*25)+k*16
	if e.rush>0:
		length = 49.0 if still else 141.0
	if e.stun>0:
		length = 7.0
	var drag = Vector2.ZERO if still else -e.motion.rotated(-basis.get_rotation())*.24
	var trail = Vector2.UP*length+drag.limit_length(length*.6)
	c.draw_set_transform_matrix(basis)
	for nozzle in Art.NOZZLES[e.ace]:
		jet(c,nozzle,trail,10,color,c.ICE)
		if nozzle.x!=0:
			jet(c,Vector2(-nozzle.x,nozzle.y),trail,10,color,c.ICE)

static func captain(c,e,p):
	var direction = Vector2.DOWN.angle_to(e.aim)
	var basis = Transform2D(direction,p).scaled_local(Vector2.ONE*e.radius*.0115)
	var wind = clampf(e.windup/maxf(.001,e.duration),0,1)
	var k = 1.0-wind if e.windup>0 else 0.0
	var accent = Art.COLORS[e.ace]
	var bright = not c.options.values.low_flash
	c.halo(p,e.radius*1.91,Color(Art.INK,.92))
	c.halo(p,e.radius*1.74,Color(accent,.43))
	Art.frame(c,basis.translated(Vector2(7,10)),e.ace,Color("01020bd1"))
	exhaust(c,e,basis,k)
	var tint = Color(1.92,1.76,1.63) if e.flash>0 and bright else Color.WHITE
	Art.body(c,basis,e.ace,tint)
	c.halo(Vector2.ZERO,31+31*k,Color(accent,.55+.34*k))
	c.draw_set_transform(Vector2.ZERO)
	# The broken arc makes a ward or successful counter readable even
	# when the pilot is color-blind or has flashes disabled.
	if e.ward:
		c.draw_circle(p,63,Color(c.AQUA,.087))
		for n in 8:
			var a = n*PI*.25
			c.draw_arc(p,63,a+.05,a+.74,13,Color(c.AQUA,.87),2.8,true)
	elif e.stun>0:
		for n in 4:
			var a = n*PI*.5
			c.draw_arc(p,65,a-.19,a+.19,9,c.GREEN,3,true)
	elif e.windup>0:
		c.draw_arc(p,67,-.5*PI,k*TAU-.5*PI,58,Color(GOLD,.92),3,true)

static func wing(c,e,p):
	var ink = Art.COLORS[e.escort]
	var angle = Vector2.DOWN.angle_to(e.aim)
	var data = c.FIGHTERS[e.kind]
	var crop = data[0]
	var size = crop.size*(e.radius*2.42/maxf(crop.size.x,crop.size.y))
	var rect = Rect2(-size*.5,size)
	var art = c.Textures.fetch(c.FLEET)
	c.draw_set_transform(p+Vector2(5,8),angle)
	c.draw_texture_rect_region(art,rect,crop,Color("020818af"))
	c.draw_set_transform(p,angle)
	var wake = 26 if e.rush>0 else 13
	for side in [-1,1]:
		jet(c,Vector2(e.radius*.28*side,-size.y*.33),Vector2.UP*wake,3.4,ink,c.ICE)
	var tint = Color(1.95,1.95,1.95) if e.flash>0 and not c.options.values.low_flash else Color.WHITE
	c.draw_texture_rect_region(art,rect,crop,tint)
	# Split brass wing tips identify the three members of this squadron.
	for side in [-1,1]:
		var x = size.x*.36*side
		c.draw_line(Vector2(x,-10),Vector2(x*.7,2),GOLD,3,true)
	c.halo(Vector2.ZERO,16,ink)
	c.draw_circle(Vector2.ZERO,2.4,c.ICE,true,-1,true)
	c.draw_set_transform(Vector2.ZERO)
	if e.engaged or e.hp<e.max:
		c.box(p.x-23,p.y-41,46,6,c.INK)
		c.meter(p.x-22,p.y-40,44,e.hp/float(e.max),GOLD,4)

static func reveal(c,p,s,f,still):
	var r = 76 if still else 76+f*f*56
	var alpha = sin(f*PI)
	for i in 4:
		var angle = PI*.5*(i+.5)
		c.draw_arc(p,r,angle-.23,angle+.23,10,Color(c.INK,alpha),6,true)
		c.draw_arc(p,r,angle-.23,angle+.23,10,Color(GOLD,alpha),2.4,true)
		c.halo(p+Vector2.from_angle(angle)*r,23,Color(Art.COLORS[s.ace],alpha*.75))

static func separation(f):
	# Detached plates coast outward and lose speed in the blast plume.
	return 1.0-f*f

static func breakup(c,p,s,f,quiet):
	var index = s.ace
	var travel = separation(f)
	var angle = Vector2.DOWN.angle_to(s.axis)
	var pose = Transform2D(angle,p).scaled_local(Vector2.ONE*.6)
	var size = Art.SIZE[index]
	var base = Art.hull_source(index)
	var source = Rect2(base.position,Vector2(base.size.x*.5,base.size.y))
	var ink = Color("ffe0ba").lerp(Color("343341"),travel)
	ink.a = smoothstep(.04,.58,f)
	for side in [-1,1]:
		var shift = Vector2(side*117,63)*travel
		var basis = pose.translated_local(shift).rotated_local(-side*(.88+.12*index)*travel)
		c.draw_set_transform_matrix(basis)
		var rect = Rect2(-size.x*.5 if side<0 else 0.0,-size.y*.5,size.x*.5,size.y)
		c.draw_texture_rect_region(Art.Textures.fetch(Art.Rivals.ART),rect,source,ink)
		source.position.x += source.size.x
	# Mass from the first mirrored pair is thrown backward. Use the same
	# weapon sprites and attachment points the player just fought.
	var module = Art.MOUNTS[index][0]
	var dims = module[1]
	for side in [-1,1]:
		var shift = Vector2(side*dims.x,dims.y)+Vector2(side*94,-137)*travel
		var basis = pose.translated_local(shift)
		Art.mount(c,basis,module[0],Vector4(0,0,dims.z,dims.w),side*(module[2]+travel*2.4),ink)
		c.draw_set_transform(Vector2.ZERO)
		if f>.48 and not quiet:
			c.halo(basis.origin,27,Color(GOLD,(f-.48)*1.31))
