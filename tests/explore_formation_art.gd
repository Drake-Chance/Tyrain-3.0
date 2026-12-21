extends "res://tests/explore_formation.gd"

# Reuse the real formation and pilot ledger, substituting a headless canvas
# to check the projected field boundaries after clipping and camera motion.
const View = preload("res://ui/arcade_view.gd")
const Wing = preload("res://ui/wing_flight.gd")
const Actions = preload("res://ui/wing_actions.gd")
const Art = Wing.Art
const Textures = Art.Textures
const OFFSET = Vector2(248,321)
const AQUA = Color("65fbff")
const GREEN = Color("65ff80")
const ICE = Art.WHITE
var clock = .36
var layer = {"fixtures":View.Space.Effects.new()}
var basis = Transform2D.IDENTITY
var commands = []
var fills = []
var meshes = []
var sprites = 0
var valid_cells = true

func get_node_or_null(path):
	return layer if path==View.Space.NAME else null

func draw_set_transform(p):
	basis = Transform2D(0,p)

func draw_set_transform_matrix(matrix):
	basis = matrix

func draw_texture_rect_region(sheet,rect,source,tint):
	if not rect.has_area() or not source.has_area() or not Rect2(Vector2.ZERO,sheet.get_size()).encloses(source):
		valid_cells = false
	sprites += 1
	commands.append([basis,rect,source,tint])

func draw_mesh(mesh,_texture,matrix,color):
	meshes.append(mesh)
	commands.append([basis,matrix,mesh.get_instance_id(),color])

func draw_polygon(points,colors):
	commands.append([basis,points,colors])

func draw_colored_polygon(points,color):
	fills.append(basis*points)
	commands.append([basis,points,color])

func draw_line(p,q,color,width,_aa):
	commands.append([basis,p,q,color,width])

func draw_arc(p,r,start,end,_steps,color,width,_aa):
	commands.append([basis,p,r,start,end,color,width])

func draw_polyline(points,color,width,_aa):
	commands.append([basis,points,color,width])

func draw_polyline_colors(points,colors,width,_aa):
	commands.append([basis,points,colors,width])

func draw_circle(p,r,color,_fill=true,_width=-1,_aa=false):
	commands.append([basis,p,r,color])

func cut_panel(rect,tint,corner):
	commands.append([basis,rect,tint,corner])

func meter(x,y,width,k,tint,height):
	commands.append([basis,x,y,width,k,tint,height])

func halo(p,r,color):
	commands.append([basis,p,r,color])

func wake(b,color,jet):
	commands.append([basis,b.pos,b.tail,color,jet])

func reset_canvas():
	commands.clear()
	fills.clear()
	meshes.clear()
	sprites = 0

func record(painter):
	reset_canvas()
	painter.paint(self,OFFSET)
	check(basis==Transform2D.IDENTITY,"Unbalanced transform after cockpit, exhaust or ability")
	return hash(commands)

func settings(quiet):
	options.values.reduced_motion = quiet
	options.values.low_flash = quiet

func ships():
	setup(-1)
	record(Wing)
	check(commands.is_empty(),"No ship for solo pilots")
	for i in 3:
		for grade in 3:
			var model = Art.Panels.plate(i,grade)
			var size = model.get_aabb().size
			check(model.get_surface_count()==1 and size.x>=90 and size.y>52,"Armor silhouette %d"%i)
			reset_canvas()
			Art.model(self,Vector2(82,417),52,i,grade,-.47)
			check(meshes==[model,Art.Panels.bridge(i)] and sprites>=3,"Matching plate and canopy")
			check(basis==Transform2D.IDENTITY,"Roster model leaves a clean transform")
			setup(i,grade)
			run.wing = Vector2(-75,55)
			settings(true)
			var active = record(Wing)
			check(model in meshes,"Live craft matches the ranked roster hull")
			clock += .53
			check(active==record(Wing),"Reduced motion freezes engine detail")
			run.wing_hp *= .39
			var warning = record(Wing)
			check(warning!=active,"Critical wing retains damage feedback")
			clock += .43
			check(warning==record(Wing),"No pulsing or drifting in quiet mode")
			run.guard = true
			var link = record(Wing)
			check(warning!=link,"Cover has a distinct defensive outline")
			run.shield = 0
			check(link!=record(Wing),"No shield tether with empty reserves")
			run.wing = Vector2(-100,0)
			var separated = record(Wing)
			run.shield = 16
			check(separated==record(Wing),"No tether during regrouping")
			crew.hire(gear,i)
			record(Wing)
			check(commands.is_empty(),"Berthed pilots do not appear in flight")
	var pilot = Rect2(-56,-56,112,112)
	for a in 32:
		var p = Vector2.from_angle(a*PI/16.)*49
		check(not Wing.bar_at(p,Vector2.ZERO).grow(0.5).intersects(pilot),"No wing status over the pilot")

func crossings():
	setup(0,2)
	run.wing = Vector2(-67,-54)
	dummy("cross",Vector2(460,0))
	squad.begin(run)
	for i in 12:
		run.escort(self,DT)
	settings(false)
	record(Actions)
	check(not commands.is_empty(),"Rook leaves a trail on a pass")
	settings(true)
	record(Actions)
	check(commands.is_empty(),"No trailing wake with reduced motion")
	View.Combat.rounds(self,Vector2(720,450))
	check(not commands.is_empty(),"Crossfire rounds stay visible without the wake")
	settings(false)
	run.wing = Vector2(1240,0)
	squad.trace = [Vector2(1160,0)]
	run.map.build(Sector.CINDER,crew)
	record(Actions)
	check(commands.is_empty(),"A recovery across a sealed door cannot leave a trail")

func covered(p):
	return fills.any(func(shape): return Geometry2D.is_point_in_polygon(p+OFFSET,shape))

func projection():
	settings(false)
	record(Actions)
	var normal = fills.duplicate()
	check(not normal.is_empty(),"Dodge paints a support field")
	options.values.low_flash = true
	record(Actions)
	check(normal==fills,"Reduced flash preserves the clipped footprint")
	settings(true)
	var quiet = record(Actions)
	check(normal==fills,"Reduced motion preserves the clipped footprint")
	clock += .43
	check(quiet==record(Actions),"Quiet effect does not drift with the clock")

func stations():
	for grade in 3:
		setup(1,grade,Sector.CINDER)
		layer.fixtures.reset()
		run.pos = Vector2(1090,0)
		var inside = run.pos+Vector2(32,-74)
		var behind = run.pos+Vector2(153,0)
		for p in [inside,behind]:
			run.fire(p,Vector2.UP,0,12,"tracer",true)
		squad.begin(run)
		projection()
		check(covered(inside) and inside in squad.hits,"Kit clears visible rounds")
		check(not covered(behind) and behind not in squad.hits,"Kit stops at the sealed door")
		for i in 17:
			var axis = Vector2.from_angle(i*TAU/17)
			for r in [squad.radius-2,squad.radius+2]:
				var p = squad.goal+axis*r
				var hit = r<squad.radius and run.map.clear_ray(squad.goal,p)
				check(covered(p)==hit,"Kit grade %d at %s"%[grade,p])
		setup(2,grade,Sector.CINDER)
		layer.fixtures.reset()
		run.wing = Vector2(812,0)
		squad.begin(run)
		projection()
		check(covered(Vector2(1174,0)) and not covered(Vector2(1248,0)),"Nox reaches the sealed hatch and stops")
		for length in [10,120,230,360]:
			for side in [1,-1]:
				for width in [squad.radius-1,squad.radius+1]:
					var p = run.wing+Vector2(length,width*side)
					check(covered(p)==(width<squad.radius),"Nox grade %d at %s"%[grade,p])
		run.guard = true
		record(Actions)
		check(commands.is_empty(),"No special while covering")
		run.guard = false
		squad.stop()
		record(Actions)
		check(commands.is_empty(),"The beam clears at expiry")

func final_flight():
	for i in 3:
		setup(i,2)
		run.wing = Vector2(-61,83)
		var notice = {"wingmate":i,"grade":2}
		reset_canvas()
		Wing.promotion(self,notice,.66,false,false,OFFSET)
		check(not commands.is_empty() and basis==Transform2D.IDENTITY,"Promotion draws at the live wing")
		run.hurt_escort(self,500)
		reset_canvas()
		Wing.promotion(self,notice,.66,false,false,OFFSET)
		check(commands.is_empty(),"A loss cancels the promotion animation")
		settings(false)
		record(View.Hits)
		check(meshes==[Art.Panels.plate(i,2,-1),Art.Panels.plate(i,2,1)],"Loss breaks the actual Veteran armor")
		settings(true)
		record(View.Hits)
		check(meshes.is_empty() and sprites>0,"Loss remains visible without flying debris")

func _initialize():
	settings(false)
	ships()
	crossings()
	stations()
	final_flight()
	check(valid_cells,"Wing textures stay inside their atlas")
	Textures.finish()
	print("%d of %d wing art checks passed"%[checks-failures,checks])
	quit(1 if failures else 0)
