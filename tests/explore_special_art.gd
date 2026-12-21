extends "res://tests/explore_special.gd"

# Exercise the real power simulation through a recording flight canvas.
const Art = preload("res://ui/explore_fx_special.gd")
const Hud = preload("res://ui/special_hud.gd")
const Combat = preload("res://ui/explore_fx_combat.gd")
const Canvas = preload("res://ui/canvas.gd")
const ICE = Canvas.ICE
const GREEN = Canvas.GREEN
const STEEL = Canvas.STEEL
const SILVER = Canvas.SILVER
const DIM = Canvas.DIM
const GOLD = Color("ffcb69")
const PANEL = Rect2(1165,811,263,86)
const CENTER = Vector2(720,450)

var a:
	get: return self
var controller = false
var mouse = Vector2.ZERO
var bold
var font
var commands = []
var words = []
var boxes = []
var paths = []
var glows = []
var jets = 0
var light = 0.
var valid = true

func clear_frame():
	commands.clear()
	words.clear()
	boxes.clear()
	paths.clear()
	glows.clear()
	light = 0.
	valid = true

func draw_line(p,q,color,width,_aa=false):
	valid = valid and p.is_finite() and q.is_finite() and width>0
	commands.append([p,q,color,width])

func draw_arc(p,r,start,end,n,color,width,_aa=false):
	valid = valid and p.is_finite() and r>0 and end>start and n>=2 and width>0
	commands.append([p,r,start,end,n,color,width])

func draw_polyline(points,color,width,_aa=false):
	valid = valid and points.size()>=2 and width>0
	paths.append(points)
	commands.append([points,color,width])

func draw_polyline_colors(points,colors,width,_aa=false):
	valid = valid and points.size()==colors.size()
	draw_polyline(points,colors,width)

func draw_circle(p,r,color):
	valid = valid and p.is_finite() and r>0
	commands.append([p,r,color])

func round_art(b,_still,_quiet):
	if b.fx=="rocket" and b.guided:
		jets += 1

func halo(p,r,color):
	light += color.a*r
	glows.append(p)
	commands.append([p,r,color])

func cut_panel(rect,color,_bevel):
	valid = valid and PANEL.encloses(rect)
	commands.append([rect,color])

func ring(x,y,r,color,w):
	draw_arc(Vector2(x,y),r,0,TAU,80,color,w)

func draw_texture_rect_region(texture,rect,src):
	valid = valid and Hud.ACTION.encloses(rect) and Rect2(Vector2.ZERO,texture.get_size()).encloses(src)
	commands.append([rect,src])

func text(x,y,value,size,face,align):
	var width = face.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	var box = Rect2(round(x-width*align),y-size,width,size+3)
	valid = valid and PANEL.encloses(box)
	if value in ["R","LT"]:
		valid = valid and Hud.KEY.encloses(box)
	elif box.intersects(Hud.ACTION):
		valid = valid and not box.intersects(Hud.KEY) and box.position.x>Hud.ICON.x+24
	for other in boxes:
		valid = valid and not box.intersects(other)
	boxes.append(box)
	words.append(value)

func label(x,y,value,size,_color,strong):
	text(x,y,value,size,bold if strong else font,0.)

func middle(x,y,value,size,_color,strong):
	text(x,y,value,size,bold if strong else font,.5)

func right(x,y,value,size,_color):
	text(x,y,value,size,font,1.)

func caption(x,y,value,size,_color):
	text(x,y,value,size,Canvas.SECTION_FONT,0.)

func hud_state(expected):
	for pad in [false,true]:
		controller = pad
		clear_frame()
		Hud.controls(self)
		check(valid,"Status, key and recall fit the HUD together  "+str(words))
		check(words.has(Special.Fits.SPECIALS[run.special.kind]) and words.has(expected),"HUD identifies the set and state  "+expected)
		check(words.has("LT" if pad else "R") and words.has("RECALL    [LB]" if pad else "RECALL    [T]"),"Prompt follows input device, including recall")

func controls():
	setup_power(-1)
	Hud.controls(self)
	check(commands.is_empty() and words.is_empty(),"No phantom sixth chip action")
	for id in 4:
		setup_power(id)
		var h = run.special
		run.safe_entry = true
		hud_state("Stand by")
		run.safe_entry = false
		hud_state("Ready")
		check(Hud.fraction(h)==1.,"Ready meter is full")
		run.hull -= 39.9
		h.activate(run,self)
		h.tick(run,self,.16)
		hud_state("+39.9 hull   7.9 s" if id==3 else "Active    "+["2.9 s","4.9 s","1.9 s"][id])
		check(is_equal_approx(Hud.fraction(h),h.left/Special.LENGTH[id]),"Timer measures active duration")
		h.tick(run,self,8.)
		hud_state("Charging    19.9 s")
		check(is_equal_approx(Hud.fraction(h),8.16/Special.COOLDOWN),"Recharge includes duration of active effect")
		h.tick(run,self,h.cooldown-.012)
		hud_state("Charging    0.1 s")
		h.tick(run,self,.02)
		hud_state("Ready")

func frame(still=false,quiet=false):
	clear_frame()
	options.values.reduced_motion = still
	options.values.low_flash = quiet
	Art.paint(self,CENTER-run.pos)
	return hash(commands)

func activation_art(id):
	setup_power(id,1)
	run.wing = Vector2(122,-64)
	run.wing_hp = 30
	dummy("near",Vector2(218,0))
	dummy("far",Vector2(440,35))
	var h = run.special
	frame()
	check(commands.is_empty(),"Idle ship is unobstructed")
	h.activate(run,self)
	if id==1:
		h.reflect(run,self,run.fire(Vector2(130,0),Vector2.LEFT,320,12,"tracer",true))
	h.tick(run,self,.123)
	var before = frame()
	check(valid and commands.size()>12,"Active power has well-formed visuals")
	var brightness = light
	var energy = h.left
	var bullets = run.rounds.size()
	match id:
		0: check(paths.size()==10 and glows.size()==10,"Five launch brackets follow five live missiles")
		1: check(glows.has(h.last_reflect+CENTER),"Mirror marks actual reflection")
		2: check(glows.has(CENTER+h.arcs[0].b) and glows.has(CENTER+h.arcs[1].b),"Both lightning strikes reach targets")
		3: check(glows.size()==5,"Recovery includes the living wingmate")
	check(frame()==before and h.left==energy and run.rounds.size()==bullets,"A paused frame replays without advancing simulation")
	frame(false,true)
	check(valid and light<brightness,"Low flash reduces light")
	check(frame(true)!=before and valid,"Reduced motion has its own presentation")
	if id==3:
		run.wing_hp = 0
		frame()
		check(glows.size()==3,"Recovery never advertises a revival")
	socket_set((id+1)%4)
	frame()
	check(commands.is_empty(),"Refitting dismisses old effects immediately")

func shield_geometry():
	for zone in [Sector.DRIFT,Sector.CINDER,Sector.MERCY]:
		setup_power(1,-1,zone)
		var map = run.map
		for p in [Vector2.ZERO,Vector2(-485,65),Vector2(-485,185),Vector2(-397,20),Vector2(-1920,910),Vector2(1080,85)]:
			if not map.passable(p,22):
				continue
			var rim = Art.Mirror.footprint(map,p).shape
			var misses = 0
			for radius in [30,54,88,133,135,151]:
				for i in 72:
					var v = Vector2.from_angle((i+.137)*TAU/72.)*radius
					var expected = radius<=Special.SHIELD and map.passable(p+v) and map.clear_ray(p,p+v)
					if expected!=Geometry2D.is_point_in_polygon(v,rim):
						misses += 1
			check(misses==0,"Mirror follows same line of sight and radius as combat  "+str(p))
		if map.seal:
			var pilot = Vector2(1100,0)
			var lock = Vector2(109,0)
			var before = Art.Mirror.footprint(map,pilot).shape
			map.walls.erase(Sector.DOOR)
			var after = Art.Mirror.footprint(map,pilot).shape
			check(not Geometry2D.is_point_in_polygon(lock,before) and Geometry2D.is_point_in_polygon(lock,after),"Stationary Mirror adapts as a bridge opens")

func bulkheads():
	setup_power(0,-1,Sector.CINDER)
	run.pos = Vector2(-461,60)
	run.special.activate(run,self)
	frame(true)
	check(paths.is_empty(),"No launch brackets on the far side of a closed hatch")
	Combat.rounds(self,CENTER-run.pos)
	check(jets==5 and not run.rounds.any(func(b): return b.guided),"Unguided rockets keep their hulls without changing real guidance")
	setup_power(2,-1,Sector.MERCY)
	var map = run.map
	for y in [136,130,100]:
		var origin = Vector2(-550,y)
		var end = Vector2(-250,y)
		var width = Art.Storm.clearance(map,origin,end)
		check(width=={136:0,130:5,100:13}[y],"Lightning narrows at the hatch lip")
		for i in 12:
			var strand = Art.Storm.strand(origin,end,width,i*2.67)
			var clear = strand[0]==origin and strand[-1]==end
			for j in range(1,strand.size()):
				clear = clear and map.clear_ray(strand[j-1],strand[j])
			check(clear,"Lightning stays inside the actual opening")

func _initialize():
	var canvas = Canvas.new()
	bold = canvas.bold
	font = canvas.font
	canvas.free()
	controls()
	for kind in 4:
		activation_art(kind)
	shield_geometry()
	bulkheads()
	print("%d of %d Explore special art checks passed"%[checks-failures,checks])
	quit(1 if failures else 0)
