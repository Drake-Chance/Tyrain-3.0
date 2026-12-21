extends "res://tests/explore_forge.gd"

# Run the real foundry simulation. A recording canvas keeps the projected
# shapes, including camera transforms, for comparison with contact tests.
const Hud = preload("res://ui/foundry_hud.gd")
const Combat = preload("res://ui/explore_fx_combat.gd")
const Hits = preload("res://ui/explore_fx_hits.gd")
const Art = Hud.Art
const Signals = Art.Signals
const Heat = Art.Heat
const Reel = Art.Reel
const Textures = Art.Rigs.Textures
const Canvas = preload("res://ui/canvas.gd")
const AQUA = Canvas.AQUA
const ICE = Canvas.ICE
const INK = Canvas.INK
const STEEL = Canvas.STEEL
const MID = Vector2(720,450)
var clock = .83
var a:
	get: return self
var controller = false
var bold
var basis = Transform2D.IDENTITY
var commands = []
var bands = []
var text_boxes = []
var sprites = 0
var meshes = 0
var valid = true
var samples = 0

func offset():
	return MID-run.pos

func draw_set_transform(p,angle=0,scale=Vector2.ONE):
	basis = Transform2D(angle,p).scaled_local(scale)

func draw_set_transform_matrix(t):
	basis = t

func draw_mesh(mesh,_texture,t=Transform2D.IDENTITY,tint=Color.WHITE):
	meshes += 1
	valid = valid and mesh.get_surface_count()==1
	commands.append([basis,t,mesh.get_instance_id(),tint])

func draw_texture_rect_region(sheet,rect,src,tint):
	sprites += 1
	valid = valid and rect.has_area() and src.has_area() and Rect2(Vector2.ZERO,sheet.get_size()).encloses(src)
	commands.append([basis,rect,src,tint])

func draw_rect(rect,color):
	if color.r==Heat.FIRE.r and color.g==Heat.FIRE.g:
		bands.append(basis*PackedVector2Array([rect.position,Vector2(rect.end.x,rect.position.y),
			rect.end,Vector2(rect.position.x,rect.end.y)]))
	commands.append([basis,rect,color])

func draw_colored_polygon(points,color):
	valid = valid and not Geometry2D.triangulate_polygon(points).is_empty()
	if color.r==Signals.LIVE.r and color.g==Signals.LIVE.g:
		bands.append(basis*points)
	commands.append([basis,points,color])

func draw_polygon(points,colors):
	commands.append([basis,points,colors])

func draw_line(p,q,color,width,_aa=false):
	commands.append([basis,p,q,color,width])

func draw_arc(p,r,start,end,_steps,color,width,_aa=false):
	commands.append([basis,p,r,start,end,color,width])

func draw_dashed_line(p,q,color,width,dash,_align=true,_aa=false):
	commands.append([basis,p,q,color,width,dash])

func draw_polyline(points,color,width,_aa=false):
	commands.append([basis,points,color,width])

func draw_circle(p,r,color,_fill=true,_width=-1,_aa=false):
	commands.append([basis,p,r,color])

func halo(p,r,color):
	commands.append([basis,p,r,color])

func cut_panel(rect,color,_bevel):
	commands.append([rect,color])

func meter(x,y,w,value,tint,height):
	commands.append([x,y,w,value,tint,height])

func ring(x,y,r,tint,w):
	commands.append([x,y,r,tint,w])

func box(x,y,w,h,tint):
	commands.append([x,y,w,h,tint])

func line(x,y,u,v,tint,w=1):
	commands.append([x,y,u,v,tint,w])

func middle(x,y,text,size,_color,_emphasis):
	var w = bold.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	check(Hud.EDGE.grow(-4).has_point(Vector2(x-w*.5,y)),"Attack cue fits: "+text)

func text_box(x,y,w,size):
	var rect = Rect2(x,y-size,w,size+2)
	check(Rect2(26,806,709,93).encloses(rect),"Combat label outside objectives")
	check(not text_boxes.any(func(other):return rect.intersects(other)),"Two overlapping combat labels")
	text_boxes.append(rect)

func caption(x,y,text,size,_tint):
	text_box(x,y,Canvas.SECTION_FONT.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x,size)

func right(x,y,text,size,_tint,_strong):
	var w = bold.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	text_box(x-w,y,w,size)

func label(x,y,text,size,_tint,_strong):
	text_box(x,y,bold.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x,size)

func reset_canvas():
	check(basis==Transform2D.IDENTITY,"A transform leaked into the next layer")
	commands.clear()
	bands.clear()
	sprites = 0
	meshes = 0

func orders():
	for pad in [true,false]:
		controller = pad
		text_boxes.clear()
		Hud.orders(self)
		check(text_boxes.size()>=2,"Status and action always present")
		Hud.draw(self)

func options_for(quiet):
	options.values.reduced_motion = quiet
	options.values.low_flash = quiet

func lit(point):
	samples += 1
	return bands.any(func(b):return Geometry2D.is_point_in_polygon(point,b))

func machines():
	engage()
	options_for(true)
	for i in 2:
		reset_canvas()
		Art.model(self,MID,38,i)
		check(sprites>5 and meshes>=4,"Each chart silhouette uses the plates and engine atlases")
		var e = forge.twins[i]
		reset_canvas()
		Art.actor(self,e,MID)
		var frozen = hash(commands)
		clock += 1.45
		e.flash = .08
		reset_canvas()
		Art.actor(self,e,MID)
		check(frozen==hash(commands),"Reduced motion and flash freeze armor and exhaust")
		reset_canvas()
		e.stun = .4
		Art.actor(self,e,MID)
		check(frozen!=hash(commands),"Exposed panels are visible in quiet mode")
		reset_canvas()
		Art.breakup(self,MID,{"press":i,"axis":e.aim},.72)
		check(sprites>=2,"Unique fragments separate on defeat")
		reset_canvas()
		Art.wreck(self,MID,i,0,true)
		check(meshes>=2 and sprites>=2,"The wreck uses the correct shell")

func turbines():
	setup()
	run.invincible = 100
	for p in [Ash.START,Vector2(-1200,630),Vector2(-890,-630),Vector2(348,0)]:
		run.pos = p
		orders()
	for h in forge.plumes:
		run.pos = h.pos-Vector2(181,0)
		var d = offset()
		h.timer = h.delay*.5
		h.live = false
		reset_canvas()
		Art.floor_pass(self,d)
		check(Heat.warning(h) and bands.is_empty(),"Cool warning cannot paint a hot crossing")
		orders()
		h.live = true
		for quiet in [false,true]:
			options_for(quiet)
			reset_canvas()
			h.hit = false
			Art.floor_pass(self,d)
			check(bands.size()==1,"Exactly one active vent in this viewport")
			for x in [-49,-45,0,45,49]:
				for y in [-302,-295,0,295,302]:
					h.hit = false
					run.pos = h.pos+Vector2(x,y)
					forge.vent(run,self,h,0,false)
					check(h.hit==lit(run.pos+d),"Jet damage agrees with the drawn width")
			run.pos = h.pos-Vector2(40,0)
			orders()
			reset_canvas()
			h.hit = true
			Art.floor_pass(self,d)
			check(bands.is_empty(),"The current eruption is spent after a hit")
		h.live = false
	forge.won = true
	run.pos = forge.plumes[0].pos+Vector2(200,0)
	run.speed = Vector2.LEFT*128
	forge.plumes[0].timer = .4
	check("IGNITION" in Hud.course(run)[0],"Warn returning pilots at the westbound vent")
	orders()

func capsule_samples(start,end,r,d):
	var v = start.direction_to(end)
	var length = start.distance_to(end)
	for dist in [-r-2,-r+2,0,67,length*.5,length,length+r-2,length+r+2]:
		for side in [-r-2,-r+2,0,r-2,r+2]:
			var point = start+v*dist+v.orthogonal()*side
			var contact = Geometry2D.get_closest_point_to_segment(point,start,end).distance_to(point)<=r
			check(contact==lit(point+d),"Rounded end or width of marked contact")

func shared_wire():
	engage()
	var d = offset()
	forge.warm = .62
	reset_canvas()
	Signals.wire(self,d)
	check(not commands.is_empty() and bands.is_empty(),"No active strip during wire warning")
	orders()
	forge.link = true
	var start = forge.twins[0].pos
	var end = forge.twins[1].pos
	for quiet in [false,true]:
		options_for(quiet)
		reset_canvas()
		Signals.wire(self,d)
		capsule_samples(start,end,forge.band,d)
		orders()
	check(Hud.danger(run,d,Rect2(start.lerp(end,.5)+d-Vector2.ONE*16,Vector2.ONE*32)),"Do not cover live wire with a card")
	forge.interrupt(run,self,start.lerp(end,.5))
	reset_canvas()
	Signals.wire(self,d)
	check(not commands.is_empty() and bands.is_empty(),"Contact sparks after a short are safe")
	orders()
	engage()
	for move in ["Stamp","Shatter","Volley","Crosscut"]:
		forge.clear_order()
		forge.arm(run,move)
		var e = forge.twins[forge.source]
		reset_canvas()
		Combat.warning(self,e,offset())
		check(not commands.is_empty(),"Telegraph for "+move)
		orders()
		if move=="Stamp":
			capsule_samples(e.pos,e.tip,e.radius+14,offset())
			check(Hud.danger(run,offset(),Rect2(e.pos.lerp(e.tip,.5)+offset(),Vector2.ONE*3)),"Leave the charge lane clear")
			e.rush = .2
			e.touch = 1
			reset_canvas()
			Combat.warning(self,e,offset())
			check(bands.is_empty(),"Stamp clears after contact")

func counterplay(i):
	engage()
	run.hit(forge.twins[1-i],50000)
	tick()
	orders()
	check(Ash.PAIR[1-i] in Hud.strategy(run,false)[0],"Name the source of the reclaimed coil")
	tick(40)
	var h = forge.reel
	check(not h.live and "REEL" in Hud.strategy(run,false)[1],"Recognizable warning before release")
	orders()
	tick(67)
	h.timer = h.duration*.48
	var e = forge.twins[i]
	var turn = signf(h.turn)
	forge.point_reel(e,Vector2.RIGHT)
	run.pos = h.pos+Vector2.RIGHT.rotated(turn*.45)*225
	run.dash = 0
	check("[RB]" in Hud.strategy(run,true)[0] and "[Shift]" in Hud.strategy(run,false)[0],"Ready input for a live counter")
	orders()
	run.dash = .28
	check(Hud.strategy(run,true)[2]==Hud.HOT and not "[RB]" in Hud.strategy(run,true)[0],"No impossible dash during cooldown")
	orders()
	run.dash = 0
	run.pos = h.pos+Vector2.RIGHT.rotated(-turn*.35)*225
	check(Hud.strategy(run,false)[2]==Hud.MINT,"Do not send a pilot after a sweep that has passed")
	orders()
	run.pos = h.pos+Vector2.RIGHT*100
	check("green ring" in Hud.strategy(run,true)[0],"Acknowledge a pilot in the hub")
	orders()
	var area = Rect2(h.a.lerp(h.b,.5)+offset(),Vector2.ONE*8)
	check(Hud.danger(run,offset(),area),"Do not cover a turning cable with a card")
	options_for(true)
	reset_canvas()
	Reel.paint(self,offset())
	var frozen = hash(commands)
	clock += 1.31
	reset_canvas()
	Reel.paint(self,offset())
	check(frozen==hash(commands),"Reduced motion stops decorative flicker without hiding the sweep")
	h.hit = true
	check(not Hud.danger(run,offset(),area),"A spent cable no longer hides the instruments")
	forge.clear_order()
	forge.arm(run,"Volley" if i else "Stamp")
	check(Hud.AVOID[forge.order] in Hud.strategy(run,true)[0],"The shield keeps the next attack cue visible")
	orders()

func sweep_samples(i):
	var e = survivor(i)
	var h = forge.reel
	var d = Vector2(-330,174)
	run.invincible = 100
	for center in [Vector2(1323,226),Vector2(504,-876),Vector2(1912,876)]:
		h.pos = center
		e.pos = center
		for j in 20:
			h.timer = h.duration*.5
			h.start = Vector2.from_angle(TAU*j/20.-h.turn*.5)
			forge.point_reel(e,h.start.rotated(h.turn*.5))
			h.hit = false
			reset_canvas()
			options_for(j%2==0)
			Reel.paint(self,d)
			var reach = h.b.distance_to(h.pos)
			for length in [0,110,117,195,419,504,reach-2,reach+2]:
				for width in [-20,-16,0,16,20]:
					run.pos = h.pos+h.axis*length+h.axis.orthogonal()*width
					h.hit = false
					forge.sweep(run,self,e,0,run.pos,false)
					check(h.hit==lit(run.pos+d),"Reel disagrees with collision at a wall or hub")
	h.hit = true
	reset_canvas()
	Reel.paint(self,d)
	check(bands.is_empty(),"No damaging strip remains once the sweep connects")
	orders()
	forge.interrupt(run,self,h.a.lerp(h.b,.5))
	orders()
	run.hit(e,forge.coil+1)
	reset_canvas()
	Art.actor(self,e,MID)
	check(forge.coil<=0 and forge.crack>0,"Broken coil opens the housing")
	orders()
	run.hit(e,50000)
	tick()
	orders()
	check(forge.won and "RECORDER" in Hud.course(run)[0],"Both ships down and a clear route back")

func _initialize():
	var template = Canvas.new()
	bold = template.bold
	template.free()
	options_for(false)
	machines()
	turbines()
	shared_wire()
	for i in 2:
		counterplay(i)
		sweep_samples(i)
	reset_canvas()
	check(valid,"Atlas crops, clipped polygons and generated armor meshes are valid")
	Textures.finish()
	print("Foundry art: %d checks, %d contact samples, %d failures"%[checks,samples,failures])
	quit(1 if failures else 0)
