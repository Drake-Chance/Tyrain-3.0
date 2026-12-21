extends SceneTree

const Art = preload("res://ui/tide_art.gd")
const Signals = preload("res://ui/tide_signals.gd")
const Fields = preload("res://world/tide_fields.gd")
const Textures = preload("res://world/textures.gd")
const OFFSET = Vector2(218,-71)
const INK = Color("06101c")
const ICE = Color("e8f4ff")
const AQUA = Color("60e1ff")
var run = {"record":{"taken":{}},"enemies":[],"tide":Art.Fight.new()}
var checks = 0
var failures = 0
var samples = 0
var clock = .75
var options = {"values":{"low_flash":false,"reduced_motion":false}}
var basis = Transform2D.IDENTITY
var commands = []
var footprints = []
var sprites = 0
var valid_cells = true

func check(works,label):
	checks += 1
	if not works:
		failures += 1
		if failures<=5:
			push_error(label)

# Record the actual filled primitives, including the camera offset and local
# transforms. Thin borders, dashed guides and the warning trajectory are not
# damage. Sampling the fills catches a sign error even on a headless runner.
func draw_set_transform(p,angle=0,scale=Vector2.ONE):
	basis = Transform2D(angle,p).scaled_local(scale)

func draw_set_transform_matrix(frame):
	basis = frame

func draw_texture_rect_region(sheet,rect,src,tint):
	sprites += 1
	if not rect.has_area() or not src.has_area() or not Rect2(Vector2.ZERO,sheet.get_size()).encloses(src):
		valid_cells = false
	commands.append([basis,rect,src,tint])

func draw_line(p,q,color,w,_aa):
	commands.append([basis,p,q,color,w])
	if w>=40:
		var side = p.direction_to(q).orthogonal()*w*.5
		footprints.append(PackedVector2Array([p+side,q+side,q-side,p-side]))

func draw_circle(p,r,color,_fill=true,_width=-1,_aa=false):
	commands.append([basis,p,r,color])
	if r>=50:
		footprints.append({"pos":basis*p,"radius":r})

func draw_colored_polygon(points,color):
	commands.append([basis,points,color])
	if points.size()>4:
		footprints.append(basis*points)

func draw_polygon(points,colors):
	commands.append([basis,points,colors])

func cut_panel(rect,ink,size):
	commands.append([basis,rect,ink,size])

func draw_arc(p,r,a,b,_steps,color,w,_aa=false):
	commands.append([basis,p,r,a,b,color,w])

func draw_polyline(points,color,w,_aa):
	commands.append([basis,points,color,w])

func draw_dashed_line(p,q,color,w,dash,_aligned,_aa):
	commands.append([basis,p,q,color,w,dash])

func halo(p,r,color):
	commands.append([basis,p,r,color])

func record(h):
	commands.clear()
	footprints.clear()
	Signals.paint(self,OFFSET,[h])
	check(basis==Transform2D.IDENTITY,"Signals leave a clean transform for subsequent units")
	return hash(commands)

func test_point(h,local):
	var point = h.pos+local
	var lit = false
	for shape in footprints:
		if shape is Dictionary:
			lit = shape.pos.distance_to(point+OFFSET)<shape.radius
		else:
			lit = Geometry2D.is_point_in_polygon(point+OFFSET,shape)
		if lit:
			break
	samples += 1
	check(lit==Fields.touches(point,h),"%s at %s, render=%s"%[h.kind,point,lit])

func sample(h):
	for live in [false,true]:
		h.live = live
		if live and h.kind=="cut":
			h.pos = h.start.lerp(h.finish,.67)
			h.end = h.pos+h.axis*725
		if live and h.kind=="wave":
			h.pos = h.start.lerp(h.end,.48)
		options.values.reduced_motion = false
		options.values.low_flash = false
		record(h)
		var normal = footprints.duplicate()
		options.values.reduced_motion = true
		options.values.low_flash = true
		var manual = record(h)
		clock += .94
		check(record(h)==manual,"Reduced motion suppresses drifting "+h.kind+" details")
		check(footprints==normal,"Quiet settings change the "+h.kind+" hit region")
		var across = h.axis.orthogonal()
		match h.kind:
			"geyser":
				for i in 8:
					for r in [0,h.radius-1,h.radius+1]:
						test_point(h,across.rotated(i*PI*.25)*r)
			"fan":
				for f in [-1.01,-.99,-.4,0,.41,.99,1.01]:
					for r in [0,h.hole-1,h.hole+1,h.radius-1,h.radius+1]:
						test_point(h,h.axis.rotated(f*h.angle)*r)
			"cut":
				for length in [-1,1,68,530,724,726]:
					for side in [-h.radius-1,-h.radius+1,0,h.radius-1,h.radius+1]:
						test_point(h,h.axis*length+across*side)
			"wave":
				for depth in [-h.radius-1,-h.radius+1,0,h.radius-1,h.radius+1]:
					for edge in [-h.width,h.slot-h.gap,h.slot,h.slot+h.gap,h.width]:
						for side in [-1,1]:
							test_point(h,h.axis*depth+across*(edge+side))

func projectors():
	for v in [Vector2.DOWN,Vector2.UP,Vector2(1,.42).normalized(),Vector2(-.22,-1).normalized()]:
		var pilot = Vector2(720,450)
		var start = pilot-v*820
		var entry = Signals.approach(start,v*850)
		check(entry!=null and Signals.PLAY.has_point(entry),"Missing offscreen wave direction")
		check(entry!=null and absf(v.cross(entry-start))<.01,"Entry cue must stay on the marked lane")
		check(Signals.approach(start,-v*850)==null,"Do not indicate an outgoing wave")
	for i in 4:
		var p = Vector2(823,-101)
		var axis = Vector2.RIGHT.rotated(i*1.093)
		var e = {"pos":p,"aim":axis,"duration":1.0,"power":32}
		var pilot = {"pos":p+axis*(165+142*i),"record":{"cycle":i},"speed":axis.orthogonal()*(1 if i%2 else -1)}
		var fight = {"target":e,"fields":[],"order":"Breaker","crests":0}
		Fields.geyser(pilot,fight)
		Fields.shear(fight)
		Fields.bloom(pilot,fight)
		Fields.breaker(pilot,fight)
		fight.order = "Backwash"
		Fields.breaker(pilot,fight)
		for h in fight.fields:
			sample(h)

func models():
	for i in 5:
		var p = Vector2(320,400)
		if i<4:
			sprites = 0
			Art.model(self,p,45,i)
			check(sprites>3 and basis==Transform2D.IDENTITY,"Missing or offset map model")
		var s = {"kind":"battery" if i==4 else "tide","axis":Vector2.UP}
		if i!=4:
			s.ace = i
		sprites = 0
		Art.Debris.breakup(self,p,s,.74)
		check(sprites>0 and basis==Transform2D.IDENTITY,"Breakup for site %d, including batteries without a site index"%i)
		var e = {"tide":i,"radius":102 if i==3 else 29 if i==4 else 74}
		var pilot = Vector2(720,454)
		for loc in [Vector2(320,100),Vector2(1300,254),Vector2(709,769),pilot+Vector2(0,e.radius+22)]:
			var bar = Art.meter(e,loc,pilot)
			check(not bar.intersects(Rect2(pilot-Vector2(57,57),Vector2(114,114))),"Health over pilot")
			check(not bar.intersects(Rect2(1152,105,264,134)),"Health over radar")
		check(Art.meter(e,p,pilot).has_area(),"Missing health away from pilot and HUD")
		for panel in [Rect2(25,580,460,96),Rect2(25,108,235,99)]:
			var site = panel.get_center()+Vector2(0,e.radius+17)
			var bar = Art.meter(e,site,pilot,true,true)
			check(not bar.intersects(panel),"Health bar obscured by crew or radio")

func surface():
	commands.clear()
	Art.paint(self,OFFSET)
	check(not commands.is_empty() and basis==Transform2D.IDENTITY,"Live model must leave a clean transform")
	return hash(commands)

func accessibility():
	options.values.reduced_motion = true
	options.values.low_flash = true
	for i in 5:
		var e = {"pos":Vector2(480,520),"aim":Vector2.LEFT,"motion":Vector2.UP*250,
			"hp":46,"max":100,"radius":102 if i==3 else 29 if i==4 else 74,
			"tide":i,"dormant":false,"locked":false,"engaged":true,"enraged":i==3,
			"windup":.61,"duration":1.0,"stun":0.,"rush":0.,"flash":0.}
		run.enemies = [e]
		run.tide.screen = i==3
		var hot = surface()
		clock += .53
		e.flash = .07
		check(surface()==hot,"Quiet mode suppresses idle motion and the hit flash on %d"%i)
		run.tide.screen = false
		e.windup = 0
		e.stun = 1.25 if i!=4 else 0.
		e.dormant = i==4
		check(surface()!=hot,"Quiet mode retains a visible change on a breach or shutdown")
		if i==3:
			e.stun = 0
			e.locked = true
			e.dormant = true
			check(surface()!=hot,"Inactive seal differs from an active reinforcement screen")

func _initialize():
	models()
	accessibility()
	check(valid_cells,"Invalid Saltglass atlas cell")
	projectors()
	Textures.finish()
	print("Saltglass art: %d checks, %d sampled hits, %d failures"%[checks,samples,failures])
	quit(1 if failures else 0)
