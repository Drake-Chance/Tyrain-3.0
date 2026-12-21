extends RefCounted

const Tide = preload("res://world/tide.gd")
const Coast = preload("res://ui/salt_coast.gd")
const Art = preload("res://ui/tide_art.gd")
const Surface = preload("res://ui/surface_course.gd")
const NIGHT = Color("051421")
const SEA = Color("082337")
const SHELF = Color("0d394b")
const SURF = Color("175465")
const ROCK = Color("46392e")
const RIDGE = Color("594931")
const BEACH = Color("d4a568")
const LIME = Color("c1ff83")
const MINT = Coast.FOAM
const RED = Color("ff806e")
const OFF = Color("76cdbd")
var surveys = {}

# Trace the same islands and service roads as the flight renderer. Offset
# contours are clipped and projected once for each radar or chart size.
static func project(rect,p):
	return rect.get_center()+p*rect.size/Tide.BOUNDS.size

static func project_line(rect,path):
	var points = PackedVector2Array()
	for p in path:
		points.append(project(rect,p))
	return points

static func build(rect):
	var box = Tide.BOUNDS
	var clip = PackedVector2Array([box.position,Vector2(box.end.x,box.position.y),box.end,Vector2(box.position.x,box.end.y)])
	var data = {"fills":[],"rims":[],"roads":[]}
	for layer in [[170,SHELF],[73,SURF],[0,ROCK],[-77,RIDGE]]:
		for island in Coast.shores():
			var patches = [island] if not layer[0] else Geometry2D.offset_polygon(island,layer[0],Geometry2D.JOIN_SQUARE)
			for patch in patches:
				for land in Geometry2D.intersect_polygons(patch,clip):
					if land.size()<3 or Geometry2D.triangulate_polygon(land).is_empty():
						continue
					var points = project_line(rect,land)
					data.fills.append([points,layer[1]])
					if not layer[0]:
						var edge = points.duplicate()
						edge.append(points[0])
						data.rims.append(edge)
	for road in Coast.roads():
		data.roads.append(project_line(rect,road))
	return data

func coast(h,rect,full):
	if not surveys.has(rect):
		surveys[rect] = build(rect)
	var survey = surveys[rect]
	h.draw_rect(rect,SEA)
	for fill in survey.fills:
		h.draw_colored_polygon(fill[0],fill[1])
	for edge in survey.rims:
		h.draw_polyline(edge,Color(BEACH,.72),1.25 if full else .85,true)
	if full:
		for path in survey.roads:
			h.draw_polyline(path,Color(NIGHT,.78),4,true)
			h.draw_polyline(path,Color("ae9e82"),1.45,true)
		var grid = Color("afdfe921")
		for i in range(-3,4):
			var x = project(rect,Vector2(i*1000,0)).x
			h.line(x,rect.position.y,x,rect.end.y,grid)
			for j in range(-1,2):
				var y = project(rect,Vector2(0,j*1000)).y
				h.line(x-3,y,x+3,y,Color("aecbd263"))
				h.line(x,y-3,x,y+3,Color("aecbd263"))
		for i in range(-1,2):
			var y = project(rect,Vector2(0,i*1000)).y
			h.line(rect.position.x,y,rect.end.x,y,grid)
	h.draw_rect(rect,h.STEEL,false,1.5)

static func stamp(h,p,r,ink):
	h.draw_circle(p,r+2,NIGHT,true,-1,true)
	h.draw_arc(p,r,0,TAU,24,ink,1.6,true)

static func pump(h,p,r,ink):
	var hex = PackedVector2Array()
	for i in 7:
		hex.append(p+Vector2.UP.rotated(i*PI/3)*r)
	h.draw_circle(p,r+2,NIGHT,true,-1,true)
	h.draw_polyline(hex,ink,2,true)
	if r<7:
		h.draw_circle(p,1.6,ink)
	else:
		var bolt = PackedVector2Array()
		for v in [Vector2(.15,-.67),Vector2(-.41,.09),Vector2(-.05,.09),Vector2(-.2,.67),Vector2(.46,-.18),Vector2(.07,-.18)]:
			bolt.append(p+v*r)
		h.draw_colored_polygon(bolt,ink)

static func dredge(h,p,r,locked):
	var ink = RED if locked else Art.COLORS[3]
	stamp(h,p,r,ink)
	if locked:
		h.draw_arc(p-Vector2(0,.08*r),.28*r,PI,TAU,12,ink,1.9,true)
		h.draw_rect(Rect2(p-Vector2(.42,.07)*r,Vector2(.84,.56)*r),ink)
	else:
		h.draw_circle(p,r*.32,ink,true,-1,true)
		for d in [Vector2.UP,Vector2.LEFT,Vector2.DOWN,Vector2.RIGHT]:
			h.draw_line(p+d*r*.68,p+d*(r+2),ink,2,true)

static func offline(h,p,r):
	stamp(h,p,r,OFF)
	h.draw_polyline(PackedVector2Array([p+Vector2(-.51,0)*r,p+Vector2(-.16,.32)*r,p+Vector2(.51,-.38)*r]),OFF,1.9,true)

static func cache(h,p,r):
	h.draw_rect(Rect2(p-Vector2.ONE*(r+2),2*(r+2)*Vector2.ONE),NIGHT)
	h.draw_rect(Rect2(p-Vector2.ONE*r,2*r*Vector2.ONE),h.GOLD,false,1.6)
	h.draw_line(p-Vector2(r,.25*r),p+Vector2(r,-.25*r),h.GOLD,1.5)
	h.draw_circle(p,1.5,h.GOLD)

static func light(h,p,r):
	h.draw_circle(p,r+2,NIGHT,true,-1,true)
	for i in 4:
		var axis = Vector2.UP.rotated(PI*.5*i)
		h.draw_circle(p+axis*r*.68,.28*r,LIME,true,-1,true)
	h.draw_circle(p,.27*r,h.ICE,true,-1,true)

static func beacon(h,p,r):
	h.draw_circle(p,r+2,NIGHT,true,-1,true)
	for x in [-.55,.18]:
		var tip = p+Vector2.RIGHT*x*r
		h.draw_polyline(PackedVector2Array([tip+Vector2(.55,-.7)*r,tip,tip+Vector2(.55,.7)*r]),MINT,2,true)

static func course(h,rect):
	# On the small radar only draw a route the pilot actually chose.
	var nav = h.chart.bearing
	var run = h.a.run
	var steps = run.path
	var ink = h.AQUA
	if steps.is_empty():
		if not nav.followed or run.tide.active:
			return
		steps = nav.route
		ink = h.GOLD
	var start = project(rect,run.pos)
	for step in steps:
		var end = project(rect,step)
		if start.distance_to(end)>8:
			h.draw_line(start,end,Color(NIGHT,.78),2.6,true)
			h.draw_dashed_line(start,end,ink,1.4,4)
		start = end

static func contacts(h,rect,full):
	var a = h.a
	var run = a.run
	for e in run.enemies:
		var i = e.get("tide",-1)
		if e.dormant or i in [0,1,2,3] or e.hp<=0:
			continue
		var p = project(rect,e.pos)
		if i>=4:
			if full or e.pos.distance_to(run.pos)<850:
				var size = Vector2.ONE*(7 if full else 3.6)
				h.draw_rect(Rect2(p-size*.5,size),h.RED)
		else:
			h.draw_circle(p,3.2 if full else 1.8,h.RED)
	for s in run.map.sites:
		var p = project(rect,s.pos)
		if s.kind=="cache":
			cache(h,p,6 if full else 3)
		else:
			beacon(h,p,10 if full else 5)
	for i in 4:
		var e = run.tide.sites[i]
		if not e:
			var where = run.tide.wreck if i==3 else Tide.position(i)
			offline(h,project(rect,where),8 if full else 4)
		elif i==3:
			dredge(h,project(rect,e.pos),11 if full else 5.5,e.locked)
		else:
			pump(h,project(rect,e.pos),11 if full else 5.5,Art.COLORS[i])
	var bio = Surface.signal_at(a)
	if bio:
		if full:
			for p in bio.trail:
				light(h,project(rect,p),6)
		light(h,project(rect,bio.pos),10 if full else 5)
	var pilot = project(rect,run.pos)
	var r = 9 if full else 5
	h.draw_arc(pilot,r,0,TAU,24,NIGHT,3.8,true)
	h.draw_arc(pilot,r,0,TAU,24,h.GREEN,1.9,true)
	h.draw_circle(pilot,r*.4,h.GREEN,true,-1,true)

func paint(h,rect,full):
	coast(h,rect,full)
	if not full:
		course(h,rect)
	contacts(h,rect,full)

static func legend(h):
	var state = h.a.run.record
	pump(h,Vector2(180,594),9,Art.COLORS[0])
	h.caption(199,600,"PUMP",17,h.SILVER)
	offline(h,Vector2(282,594),8)
	h.caption(300,600,"OFFLINE",17,h.SILVER)
	if Tide.won(state):
		offline(h,Vector2(400,594),9)
	else:
		dredge(h,Vector2(400,594),9,not Tide.open(state))
	h.caption(418,600,"SUNK" if Tide.won(state) else "DREDGE",17,h.SILVER)
	cache(h,Vector2(514,594),6)
	h.caption(532,600,"SUPPLIES",17,h.SILVER)
	if Surface.signal_at(h.a):
		light(h,Vector2(644,594),9)
		h.caption(662,600,"LIGHT",17,h.SILVER)
	else:
		beacon(h,Vector2(644,594),9)
		h.caption(662,600,"EXIT",17,h.SILVER)
	var scale = h.CHART.size.x*1000/Tide.BOUNDS.size.x
	h.middle(811,592,"1 km",15,h.SILVER)
	h.line(811-scale*.5,599,811+scale*.5,599,h.SILVER)
	for sign_x in [-1,1]:
		var x = 811+sign_x*scale*.5
		h.line(x,595,x,602,h.SILVER)

static func badge_pos(i):
	return Vector2(627+62*i,142)

static func header(h,focus):
	var state = h.a.run.record
	h.caption(378,137,"SALTGLASS    /    TIDEWORKS",18,MINT)
	h.label(378,164,"%d of 3 pumps offline"%Tide.count(state),18,h.SILVER)
	h.line(627,142,751,142,h.STEEL,2)
	h.chevron(Vector2(782,142),h.STEEL,.85)
	for i in 4:
		var p = badge_pos(i)
		if i==focus or (not h.a.controller and h.a.mouse.distance_to(p)<=22):
			h.draw_arc(p,21,0,TAU,36,h.ICE,1.6,true)
		if state.taken.has(Tide.id(i)):
			offline(h,p,14)
		elif i==3:
			dredge(h,p,16,not Tide.open(state))
		else:
			pump(h,p,16,Art.COLORS[i])
