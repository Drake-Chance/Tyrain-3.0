extends RefCounted

const Ash = preload("res://world/ash.gd")
const Rigs = preload("res://ui/foundry_rigs.gd")
const Heat = preload("res://ui/foundry_heat.gd")
const Signals = preload("res://ui/foundry_signals.gd")
const Reel = preload("res://ui/foundry_reel.gd")
const Debris = preload("res://ui/tide_debris.gd")
const Craft = preload("res://ui/pursuit_craft.gd")
const COLORS = Rigs.COLORS
const ART = Rigs.ART
const INK = Rigs.INK
const MINT = Signals.MINT
const FLAME = Color("ff6c43")
const RUST = Color("5d5155")

static func model(c,p,radius,i):
	var basis = Transform2D(0,p).scaled_local(Vector2.ONE*(radius/64.))
	Rigs.rig(c,basis,i,0,0,0,0,0,Color.WHITE)

static func wreck(c,p,i,t,quiet):
	var pose = Transform2D(-.52 if i else .37,p)
	c.halo(p,116,Color(INK,.93))
	for side in [-1,1]:
		var broken = pose.translated_local(Vector2(8*side,0)).rotated_local(-.22*side)
		Rigs.plate(c,broken,i,side,RUST)
		var mount = broken.translated_local(Vector2(side*28,10*side))
		Rigs.part(c,mount,Rigs.CANNON if i else Rigs.GRIP,Vector2(56,67),RUST)
	Rigs.part(c,pose,Rigs.WHEEL if i else Rigs.GLASS,Vector2.ONE*49,RUST)
	c.draw_set_transform(Vector2.ZERO)
	c.halo(p,68,Color(INK,.73))
	Debris.smoke(c,p,t,.78,quiet)

static func breakup(c,p,s,f):
	var i = s.press
	var basis = Transform2D(Vector2.DOWN.angle_to(s.axis),p)
	var shift = 1-f*f
	var tint = Color("ffdda3").lerp(RUST,shift)
	tint.a = smoothstep(.07,.73,f)
	# Hammer sheds both halves of the hot ram. Anvil throws its gun pods.
	for side in [-1,1]:
		var offset = Vector2(side*(19+74*shift),26+35*shift)
		if i==0:
			Rigs.plate(c,basis.translated_local(offset).rotated_local(2.13*side*shift),2,side,tint)
		else:
			var bay = basis*Rigs.turret(side,0,0)
			var tumbling = bay.translated_local(shift*offset).rotated_local(PI+3.68*side*shift)
			Rigs.part(c,tumbling,Rigs.CANNON,Vector2(53,73),tint)
		var rear = Rigs.motor(side)+Vector2(side*67,-49)*shift
		Rigs.part(c,basis.translated_local(rear).rotated_local(3.1*side*shift),Rigs.ENGINE,Vector2(25,52),tint)
	c.draw_set_transform(Vector2.ZERO)

static func floor_pass(c,d):
	var t = 0.0 if c.options.values.reduced_motion else c.clock
	var quiet = c.options.values.low_flash
	var forge = c.run.forge
	Heat.paint(c,d,forge.plumes,t,quiet)
	for i in 2:
		var p = forge.wreck[i]
		if p!=null and Rect2(-160,-160,1760,1220).has_point(p+d):
			wreck(c,p+d,i,t,quiet)

static func jets(c,e,pose,t,still):
	# Oppose sideways drift when the wire sweeps. Both engines flare
	# straight back during a stamp, matching its locked aim.
	c.draw_set_transform_matrix(pose)
	var color = FLAME if e.enraged else COLORS[e.press]
	var local = e.motion.rotated(-pose.get_rotation())
	var drift = Vector2.ZERO if still else Vector2(clampf(local.x*-.089,-17,17),0)
	var strength = 22 if still else 72 if e.rush>0 else 19+minf(16,e.motion.length()*.06)
	for side in [-1,1]:
		var thrust = Vector2.UP*(strength+3.4*sin(t*11+side))
		Craft.jet(c,Rigs.motor(side),thrust+drift,6.3,color,Rigs.PALE)
	c.draw_set_transform(Vector2.ZERO)

static func status(c,e,p,t,linked):
	var tint = MINT if e.stun>0 else FLAME if e.enraged else COLORS[e.press]
	var radius = e.radius+8
	if e.stun>0:
		# The housing splits on a short. Four teeth point in at the core.
		for i in 4:
			var a = t*.71+i*PI*.5
			var dir = Vector2.from_angle(a)
			c.draw_arc(p,radius,a+.26,a+1.31,15,INK,5,true)
			c.draw_arc(p,radius,a+.26,a+1.31,15,MINT,2.7,true)
			Signals.chevron(c,p+dir*(radius-.5),-dir,8,MINT)
		return
	if linked or (e.enraged and c.run.forge.coil<=0):
		# Armored hulls have paired rims. A lone press burns orange instead.
		var angle = Vector2.DOWN.angle_to(e.get("facing",e.aim))
		for side in [-1,1]:
			var a = angle+side*PI*.5
			if linked:
				a += PI*.5
			c.draw_arc(p,radius,a-.58,a+.58,19,INK,6,true)
			c.draw_arc(p,radius,a-.58,a+.58,19,tint,3,true)
			if linked:
				c.draw_arc(p,radius+5,a-.4,a+.4,13,Color(tint,.85),1.6,true)
	if is_same(e,c.run.target):
		for i in 4:
			var a = (i+.5)*PI*.5
			c.draw_arc(p,radius+10,a-.18,a+.18,9,INK,4.7,true)
			c.draw_arc(p,radius+10,a-.18,a+.18,9,c.AQUA,2.3,true)

static func actor(c,e,p):
	var still = c.options.values.reduced_motion
	var quiet = c.options.values.low_flash
	var t = 0.0 if still else c.clock
	var i = e.press
	var pose = Transform2D(Vector2.DOWN.angle_to(e.get("facing",e.aim)),p)
	var charge = 1-e.windup/e.duration if e.windup>0 else 0.
	var k = float(charge>=.5) if still else charge
	var ink = Color("7692bc") if e.dormant else Color.WHITE
	if e.flash>0 and not quiet:
		ink *= Color(1.55,1.38,1.26)
	var vent = float(e.stun>0) if still else smoothstep(0,.23,e.stun)
	var red = float(e.enraged)
	var rush = float(e.rush>0)
	c.halo(p,106,Color(INK,.86))
	Rigs.shadow(c,pose.translated(Vector2(7,11)),i,k,Rigs.SHADOW)
	if not e.dormant and not e.stun:
		jets(c,e,pose,t,still)
	Rigs.rig(c,pose,i,k,t,vent,red,rush,ink)
	if e.dormant:
		return
	var tint = MINT if e.stun>0 else FLAME if e.enraged else COLORS[i]
	var power = .64 if quiet else .91
	c.halo(pose*Rigs.LIGHT[i],37+33*charge,Color(tint,power))
	if charge>0 or rush:
		for side in [-1,1]:
			var light = Vector2(side*37,Rigs.mallet(k,vent,rush))
			if i==1:
				light = Rigs.turret(side,k,vent)*Vector2(0,35)
			c.halo(pose*light,23+15*k,Color(FLAME,power*maxf(.35,maxf(k,rush))))
	if e.hp<e.max*.42:
		Debris.smoke(c,pose*Vector2(37,-26),t,.57,quiet)
	status(c,e,p,t,c.run.forge.link)
	if e.enraged:
		Reel.armor(c,p,c.run.forge,still,quiet)
