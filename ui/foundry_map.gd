extends RefCounted

const Ash = preload("res://world/ash.gd")
const Art = preload("res://ui/foundry_art.gd")
const Lift = preload("res://ui/foundry_lift.gd")
const Sector = preload("res://world/rogue_map.gd")
const NIGHT = Color("071321")
const STEEL = Color("66859f")
const COOL = Color("61cfe9")
const HOT = Color("ff7556")
const GOLD = Color("ffc86d")
const READY = Color("83eabe")
const RANGE = 265.0
const TRIGGER = 460

# A local objective follows the living presses and finally the lift. Keep
# one target as they turn so that the steering arrow never swaps mid-dash.
static func objective(run,suggested):
	var contact = null
	for enemy in run.enemies:
		if enemy.get("press",-1)<0 or enemy.hp<=0:
			continue
		if enemy.id==suggested:
			return enemy
		if not contact or run.pos.distance_squared_to(enemy.pos)<run.pos.distance_squared_to(contact.pos):
			contact = enemy
	if contact:
		return contact
	for site in run.map.sites:
		if site.kind=="exit":
			return site
	return null

static func route(run,target):
	var map = run.map
	var start = run.pos
	var path = map.route(start,target.pos)
	if target.kind not in ["cache","exit"] or run.forge.active or run.forge.won or start.x>=TRIGGER:
		return path
	if not path.any(func(p):return p.x>=TRIGGER):
		return path
	# On the lip of the bay, the room graph can send a departing ship
	# through the center of the arena before doubling back to its hatch.
	var hatch = []
	if start.x>=400:
		var middle = Vector2(0,roundf(start.y/Sector.ROOM.y)*Sector.ROOM.y)
		if not map.clear_ray(start,middle,20):
			hatch.append(Vector2(start.x,middle.y))
		hatch.append(middle)
		start = middle
		path = map.route(start,target.pos)
	# Both galleries are open before the fight. Cross between them at
	# the west lift instead of waking the bosses to reach a locker.
	if path.any(func(p):return p.x>=TRIGGER):
		path = map.route(start,Ash.START)
		path.append_array(map.route(Ash.START,target.pos))
	return hatch+path

static func approach(run,target):
	var path = route(run,target)
	if target.get("press",-1)<0:
		return path
	# Plot the contact itself on the chart, then let the pilot take over
	# at firing range instead of steering all the way into a live wire.
	var start = run.pos
	for i in path.size():
		if start.distance_to(target.pos)<=RANGE and run.map.clear_ray(start,target.pos):
			return path.slice(0,i)
		var t = Geometry2D.segment_intersects_circle(start,path[i],target.pos,RANGE)
		if t>=0:
			var p = start.lerp(path[i],t)
			if run.map.clear_ray(p,target.pos):
				path.resize(i+1)
				path[i] = p
				return path
		start = path[i]
	return path

static func project(rect,p):
	return rect.get_center()+p*rect.size/Sector.LIMIT.size

static func lift(h,p,r,up):
	h.draw_circle(p,r+3,NIGHT)
	Lift.icon(h,p,r,Lift.RISE if up else Lift.DROP,up)

static func locker(h,p,r):
	var b = Rect2(p-Vector2.ONE*r,Vector2.ONE*r*2)
	h.draw_rect(b.grow(2),NIGHT)
	h.draw_rect(b,GOLD,false,1.6)
	h.draw_line(p-Vector2(r,0),p+Vector2(r,0),GOLD,1.5)
	h.draw_circle(p,1.7,GOLD)

static func patrol(h,p,r):
	var mark = PackedVector2Array([p+Vector2.UP*r,p+Vector2(1,.83)*r,p+Vector2(-1,.83)*r])
	h.draw_circle(p,r+1,NIGHT)
	h.draw_colored_polygon(mark,h.RED)

static func press(h,p,r,i):
	h.draw_circle(p,r+2,NIGHT)
	h.draw_arc(p,r,.125*TAU,.125*TAU+TAU,8,Art.COLORS[i],2,true)
	var side = Vector2.LEFT*r*.58
	var axis = Vector2.DOWN*r*.46
	if i==0:
		h.draw_line(p-axis,p+axis,Art.COLORS[i],2)
		h.draw_line(p-axis-side,p-axis+side,Art.COLORS[i],2)
	else:
		h.draw_polyline(PackedVector2Array([p+side-axis,p,p-side-axis]),Art.COLORS[i],2,true)
		h.draw_line(p,p+axis,Art.COLORS[i],2)
		h.draw_line(p+axis-side*.65,p+axis+side*.65,Art.COLORS[i],2)

static func stripe(h,b,tint):
	h.draw_rect(b,Color(tint,.2))
	h.draw_rect(b,tint,false,1.2)
	var width = b.size.x
	for i in int(b.size.y/(width*.75)):
		var p = b.position+Vector2(1,i*width*.75)
		h.draw_line(p+Vector2(0,width*.55),p+Vector2(width-2,0),tint,2,true)

static func route_line(h,rect,points,tint,full):
	var path = PackedVector2Array()
	for p in points:
		path.append(project(rect,p))
	h.draw_polyline(path,Color(tint,.14),10 if full else 4,true)
	h.draw_polyline(path,Color(tint,.64),2.1 if full else 1.3,true)

static func draw_layout(h,walls,rect,full,westbound=false):
	var center = rect.get_center()
	var scale = rect.size/Sector.LIMIT.size
	h.draw_rect(rect,NIGHT)
	var p = project(rect,Vector2(-1176,-298))
	var size = Vector2(1552,596)*scale
	h.draw_rect(Rect2(p,size),Color("3c1e26"))
	for y in [-640,640]:
		h.draw_rect(Rect2(p+Vector2(0,y)*scale,size),Color("0d2b40"))
	var ring = project(rect,Ash.CENTER)
	var r = 540*scale.x
	h.draw_circle(ring,r,Color("132539"),true,-1,true)
	h.draw_arc(ring,r,0,TAU,48,Color("30485f"),1.2,true)
	if full:
		for j in 4:
			var angle = j*PI*.5
			h.draw_arc(ring,r+6,angle-.36,angle+.36,18,STEEL,1.8,true)
			var axis = Vector2.RIGHT.rotated(angle)
			h.draw_line(ring+axis*(r-12),ring+axis*(r+8),STEEL,2)
		for y in [-640,0,640]:
			for x in [-1600,-800,0,800,1600]:
				var mid = project(rect,Vector2(x,y))
				h.draw_line(mid-Vector2(6,0),mid+Vector2(6,0),Color(STEEL,.55))
				h.draw_line(mid-Vector2(0,6),mid+Vector2(0,6),Color(STEEL,.55))
	for wall in walls:
		var b = Rect2(center+wall.position*scale,wall.size*scale).intersection(rect)
		h.draw_rect(b,STEEL if not full else Color("344c63"))
		if full:
			h.draw_rect(b,STEEL,false,1)
	for y in [-640,640]:
		route_line(h,rect,[Ash.START,Vector2(-1600,y),Vector2(630,y),Ash.CENTER],COOL,full)
	route_line(h,rect,[Ash.START,Ash.CENTER],HOT,full)
	if full:
		var sign_x = -1 if westbound else 1
		for y in [-640,0,640]:
			for x in [-1200,-400,400]:
				var at = project(rect,Vector2(x,y))
				var ink = COOL if y!=0 else HOT
				h.draw_polyline(PackedVector2Array([at+Vector2(-4*sign_x,-7),at+Vector2(3*sign_x,0),at+Vector2(-4*sign_x,7)]),ink,2.4,true)
	h.draw_rect(rect,h.STEEL,false,1.5)

static func floor_plan(h,run,rect,full):
	var west = run.forge.won
	if full and h.chart.index>=0:
		var stop = h.chart.pins[h.chart.index].entity
		west = stop.kind=="exit" or (stop.kind=="cache" and stop.pos.x<run.pos.x)
	draw_layout(h,run.map.walls,rect,full,west)
	var scale = rect.size/Sector.LIMIT.size
	for plume in run.forge.plumes:
		var box = Rect2(project(rect,plume.a-Vector2(plume.radius,0)),Vector2(plume.radius*2,plume.b.y-plume.a.y)*scale)
		var tint = Art.Heat.heat(plume)
		if full:
			stripe(h,box,tint)
		else:
			h.draw_rect(box,tint)

# Keep chart labels away from the cable, especially the tell for a Reel.
static func protect_wire(rect,forge,avoid):
	var a
	var b
	if forge.reel and not forge.reel.hit:
		a = project(rect,forge.reel.a)
		b = project(rect,forge.reel.b)
	elif forge.twins[0] and forge.twins[1] and forge.stun<=0:
		a = project(rect,forge.twins[0].pos)
		b = project(rect,forge.twins[1].pos)
	else:
		return
	var steps = maxi(1,ceili(a.distance_to(b)/8))
	for i in steps+1:
		var p = a.lerp(b,float(i)/steps)
		avoid.append(Rect2(p-Vector2.ONE*6,Vector2.ONE*12))

static func cable(h,rect,full,forge):
	var pair = forge.twins
	var reel = forge.reel
	if pair[0] and pair[1]:
		var left = project(rect,pair[0].pos)
		var right = project(rect,pair[1].pos)
		if forge.link:
			h.draw_line(left,right,HOT,3.0 if full else 1.5,true)
		elif not forge.active or forge.stun<=0:
			h.draw_dashed_line(left,right,GOLD,1.8 if full else 1.2,5 if full else 3)
	elif reel and not reel.hit:
		var color = HOT if reel.live else GOLD
		if full:
			# Only show the remaining arc. Clip it against the same room
			# edges as the moving cable, leaving the safe hub clear.
			var turn = reel.turn*(reel.timer/reel.duration if reel.live else 1.0)
			var rim = PackedVector2Array()
			for j in 49:
				var axis = reel.axis.rotated(turn*j/48.0)
				var tip = forge.reel_tip(axis)
				if tip.distance_to(reel.pos)>reel.inner:
					rim.append(project(rect,tip))
				else:
					if rim.size()>1:
						h.draw_polyline(rim,Color(color,.72),1.6,true)
					rim.clear()
			if rim.size()>1:
				h.draw_polyline(rim,Color(color,.72),1.6,true)
		h.draw_line(project(rect,reel.a),project(rect,reel.b),color,3.0 if full else 1.5,true)

static func paint(h,rect,full):
	var run = h.a.run
	floor_plan(h,run,rect,full)
	if not full and run.path:
		var points = PackedVector2Array([project(rect,run.pos)])
		for step in run.path:
			points.append(project(rect,step))
		h.draw_polyline(points,h.ICE,1.6,true)
	cable(h,rect,full,run.forge)
	for e in run.enemies:
		var p = project(rect,e.pos)
		if e.get("press",-1)>=0:
			press(h,p,11 if full else 5,e.press)
		else:
			patrol(h,p,5.6 if full else 2.7)
	for site in run.map.sites:
		var p = project(rect,site.pos)
		if site.kind=="exit":
			lift(h,p,10 if full else 5,true)
		elif site.kind=="cache":
			locker(h,p,7 if full else 4)
	var pilot = project(rect,run.pos)
	h.ring(pilot.x,pilot.y,10 if full else 6,h.GREEN,2)
	h.draw_circle(pilot,4 if full else 3,h.GREEN)

static func badge(i):
	return Vector2(705+94*i,142)

static func header(h,focus):
	var run = h.a.run
	var n = run.forge.twins.count(null)
	h.caption(375,136,"BLACK FOUNDRY",19,Lift.DROP)
	h.label(375,164,"Presses offline    %d / 2"%n,18,READY if n==2 else h.SILVER)
	h.line(599,142,640,142,h.STEEL,2)
	for i in 2:
		var p = badge(i)
		var tint = Art.COLORS[i] if run.forge.twins[i] else READY
		if i==focus or (not h.a.controller and h.a.mouse.distance_to(p)<=24):
			h.ring(p.x,p.y,23,h.ICE,1.5)
		if run.forge.twins[i]:
			press(h,p,16,i)
		else:
			h.draw_polyline(PackedVector2Array([p+Vector2(-9,0),p+Vector2(-3,6),p+Vector2(9,-7)]),READY,3,true)
		h.middle(p.x,183,Ash.PAIR[i],15,tint,true)

static func legend(h):
	stripe(h,Rect2(168,583,14,20),HOT)
	h.caption(194,600,"HEAT VENTS",17,h.SILVER)
	patrol(h,Vector2(346,594),8)
	h.caption(364,600,"PATROL",17,h.SILVER)
	locker(h,Vector2(480,594),7)
	h.caption(499,600,"LOCKER",17,h.SILVER)
	lift(h,Vector2(614,594),8,true)
	h.caption(634,600,"LIFT",17,h.SILVER)
	h.draw_line(Vector2(722,594),Vector2(753,594),COOL,3,true)
	h.caption(766,600,"GALLERY",17,h.SILVER)
