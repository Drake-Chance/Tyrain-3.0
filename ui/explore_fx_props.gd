extends RefCounted

# In-world devices can be shot or pulsed. Their footprints are deliberately
# distinct from the diamond gates and the blue rings used for local travel.
const Combat = preload("res://ui/explore_fx_combat.gd")
const Scenery = preload("res://world/rogue_environment.gd")
const TINT = {"cell":Color("ffb141"),"med":Color("71ffb7"),"sentry":Color("ff7262")}
const NAME = {"cell":"Fuel cell","med":"Repair unit","sentry":"Sentry"}
const TILE = {"cell":Vector3i(1,0,1),"med":Vector3i(1,2,2),"sentry":Vector3i(2,1,3)}
const SCREEN = Rect2(-86,-86,1612,1072)
const PLAYFIELD = Rect2(0,80,1440,726)
var fields = {}
var seal = false

func reset():
	fields.clear()

static func edge_angles(angles,rect,r):
	# At an intersection with a wall the visible rim changes abruptly from
	# circular to straight. Include those exact angles to avoid a dark wedge.
	for axis in 2:
		for edge in [rect.position[axis],rect.end[axis]]:
			if absf(edge)>r:
				continue
			var span = sqrt(r*r-edge*edge)
			for offset in [-span,span]:
				if offset>=rect.position[1-axis] and offset<=rect.end[1-axis]:
					var dir = Vector2(edge,offset) if axis==0 else Vector2(offset,edge)
					angles.append(fposmod(dir.angle(),TAU))

func footprint(map,item):
	# A circle cuts off at the first solid panel. Extra rays graze the two
	# sides of every nearby corner so a hatch casts a sharp shadow. These
	# local outlines survive camera movement, but not a bridge unlocking.
	if map.seal!=seal:
		seal = map.seal
		fields.clear()
	if fields.has(item.id):
		return fields[item.id]
	var local = {"bounds":map.bounds,"walls":[]}
	var angles = PackedFloat32Array()
	for i in 72:
		angles.append(i*TAU/72)
	edge_angles(angles,Rect2(map.bounds.position-item.pos,map.bounds.size),item.reach)
	# Don't cut across a map corner when both edges lie inside the field.
	for x in [map.bounds.position.x,map.bounds.end.x]:
		for y in [map.bounds.position.y,map.bounds.end.y]:
			var tip = Vector2(x,y)-item.pos
			if tip.length_squared()<item.reach*item.reach:
				angles.append(fposmod(tip.angle(),TAU))
	for wall in map.walls:
		if not wall.grow(item.reach).has_point(item.pos):
			continue
		local.walls.append(wall)
		edge_angles(angles,Rect2(wall.position-item.pos,wall.size),item.reach)
		for x in [wall.position.x,wall.end.x]:
			for y in [wall.position.y,wall.end.y]:
				var corner = Vector2(x,y)-item.pos
				if corner.length()<item.reach:
					angles.append(fposmod(corner.angle()-.0003,TAU))
					angles.append(fposmod(corner.angle()+.0003,TAU))
	angles.sort()
	var points = PackedVector2Array()
	var previous = -1.0
	for a in angles:
		if a-previous<.00001 or TAU-a<.00001:
			continue
		previous = a
		var end = Combat.intercept(local,item.pos,Vector2.from_angle(a),item.reach,0)
		points.append(end-item.pos)
	fields[item.id] = points
	return points

func preview(c,item,p):
	# A quiet dotted line belongs to the unarmed device under the cursor.
	# Players can move an enemy into the blast or duck behind a bulkhead
	# before committing to the shot. Active fields always have a solid rim.
	var shape = footprint(c.run.map,item)
	var tint = TINT[item.kind]
	c.draw_set_transform(p)
	c.draw_colored_polygon(shape,Color(tint,.048))
	var segments = PackedVector2Array()
	for n in shape.size():
		var point = shape[n]
		var next = shape[(n+1)%shape.size()]
		segments.append(point)
		segments.append(point.lerp(next,.58))
	c.draw_multiline(segments,Color(tint,.67),2.0)
	c.draw_set_transform(Vector2.ZERO)

func field(c,item,p):
	var healing = item.kind=="med"
	var timer = clampf(item.timer/maxf(.001,item.duration),0,1)
	var tint = TINT.med if healing else Color("ff6244")
	var shape = footprint(c.run.map,item)
	var strength = .11 if healing else lerpf(.18,.075,timer)
	c.draw_set_transform(p)
	c.draw_colored_polygon(shape,Color(tint,strength))
	var rim = shape.duplicate()
	rim.append(shape[0])
	c.draw_polyline(rim,Color(tint,.24),8,true)
	c.draw_polyline(rim,Color(tint,.89),2.1,true)
	c.draw_set_transform(Vector2.ZERO)
	if not c.options.values.reduced_motion:
		var k = fposmod(1.0-timer, .25)*4.0 if healing else 1.0-timer
		c.draw_set_transform(p,0,Vector2.ONE*maxf(.02,k))
		c.draw_polyline(rim,Color(tint,.54*(1-k)),2,true)
		c.draw_set_transform(Vector2.ZERO)
	if healing:
		for i in range(3,shape.size(),9):
			if shape[i].length()<55:
				continue
			var q = p+shape[i]*.85
			c.line(q.x-5,q.y,q.x+5,q.y,Color(tint,.63),2)
			c.line(q.x,q.y-5,q.x,q.y+5,Color(tint,.63),2)
	else:
		for i in range(1,shape.size(),4):
			var v = shape[i]
			c.draw_line(p+v,p+v*.95,Color(tint,.8),2,true)

static func cannon(c,item,p,d):
	var q = item.end+d
	if p.distance_squared_to(q)<1:
		return
	var live = item.state=="live"
	var normal = p.direction_to(q).orthogonal()
	var k = 1.0-clampf(item.timer/maxf(.001,item.duration),0,1)
	var tint = TINT.sentry
	# Hold the exact collision width throughout the windup and strike.
	c.draw_line(p,q,Color(tint,.13+.14*k),Scenery.BEAM_HALF_WIDTH*2,true)
	for side in [-1,1]:
		var edge = normal*Scenery.BEAM_HALF_WIDTH*side
		c.draw_line(p+edge,q+edge,Color(tint,.61),1.6,true)
	if live:
		c.draw_line(p,q,Color("ff4837"),22,true)
		c.draw_line(p,q,Color("ffcc65"),12,true)
		c.draw_line(p,q,Color(c.ICE,.43 if c.options.values.low_flash else .91),5,true)
		c.halo(q,45,Color(tint,.78))
		return
	c.draw_line(p,q,Color(tint,.64+k*.33),1.8,true)
	for i in 6:
		var phase = 0 if c.options.values.reduced_motion else k*.45
		var point = p.lerp(q,fposmod(i/6.0+phase,1.0))
		var side = normal*(13-10*k)
		c.draw_line(point-side,point+side,Color(c.ICE,.88),1.7,true)
	c.ring(q.x,q.y,8+7*(1-k),tint,1.9)

static func sprite(c,item,p,t,spent):
	var id = TILE[item.kind]
	var atlas = c.Textures.fetch(c.Hardware.ATLAS[id.z])
	var tile = atlas.get_size()/Vector2(4,2 if id.z==3 else 3)
	var source = Rect2(Vector2(id.x,id.y)*tile+Vector2.ONE*3,tile-Vector2.ONE*6)
	var radius = item.radius*(1.16 if item.kind=="sentry" else 1.06)
	var target = Rect2(-Vector2.ONE*radius,Vector2.ONE*radius*2)
	var angle = Vector2.UP.angle_to(item.aim) if item.kind=="sentry" else 0.0
	var tint = TINT[item.kind]
	if spent:
		c.draw_set_transform(p,angle+.27)
		c.draw_texture_rect_region(atlas,target,source,Color("313744cb"))
		c.draw_set_transform(Vector2.ZERO)
		c.halo(p,radius*1.21,Color("060810bf"))
		for i in 5:
			var v = Vector2.from_angle(i*2.4+angle)*radius
			c.draw_line(p+v*.21,p+v*1.08,Color("03050a8e"),3,true)
		return
	var flash = item.flash>0 and not c.options.values.low_flash
	var glow = .49 if c.options.values.low_flash else .56+.13*sin(t*3+item.pos.x*.01)
	c.halo(p,radius*2.36,Color(tint,glow))
	c.draw_set_transform(p+Vector2(4,7),angle)
	c.draw_texture_rect_region(atlas,target,source,Color("010310ce"))
	c.draw_set_transform(p,angle)
	c.draw_texture_rect_region(atlas,target,source,Color(1.9,1.9,1.9) if flash else Color.WHITE)
	match item.kind:
		"cell":
			c.halo(Vector2.ZERO,24,Color(tint,.58))
			c.poly([-9,7,0,-9,9,7],c.INK)
			c.poly([-7,6,0,-7,7,6],Color("ffc651"))
			c.line(0,-2,0,1,c.INK,1.7)
			c.draw_circle(Vector2(0,3.5),1,c.INK)
		"med":
			c.draw_circle(Vector2.ZERO,11,Color("073633"))
			c.box(-2.5,-8,5,16,tint)
			c.box(-8,-2.5,16,5,tint)
		"sentry":
			var hot = item.state in ["charging","live"]
			for x in [-8,8]:
				c.halo(Vector2(x,-23),19 if hot else 10,Color(tint,.78))
				c.draw_circle(Vector2(x,-24),2.5,c.ICE if hot else tint)
	c.draw_set_transform(Vector2.ZERO)

static func markings(c,item,p,hover):
	var tint = TINT[item.kind]
	var r = item.radius+7
	for i in 4:
		var angle = (i+.5)*TAU*.25
		c.draw_arc(p,r,angle-.32,angle+.32,9,c.INK,4.6,true)
		c.draw_arc(p,r,angle-.32,angle+.32,9,c.ICE if hover else tint,2.1,true)
	if item.state in ["primed","field","charging"]:
		var remaining = clampf(item.timer/maxf(.001,item.duration),0,1)
		c.draw_arc(p,r+4,-PI*.5,TAU*remaining-PI*.5,44,tint,2.8,true)
	if item.hp>0 and (hover or item.hp<item.max or item.state=="charging"):
		c.box(p.x-24,p.y-r-10,48,6,c.INK)
		c.meter(p.x-23,p.y-r-9,46,item.hp/float(item.max),tint,4)
	if item.kind=="sentry" and item.state!="live":
		var locked = item.state=="charging"
		var color = Scenery.Chips.COLOR[item.chip]
		# Keep the prize on the back of the gun, clear of the firing line.
		var q = p-item.aim*(r-6)
		c.draw_circle(q,16 if locked else 12,c.INK)
		c.ring(q.x,q.y,15 if locked else 11,Color(color,1.0 if locked else .45),2)
		Scenery.Chips.icon(c,item.chip,q,29 if locked else 21)

static func nearest_hint(c,items,d):
	if c.hud.panel!="" or not c.controller and not PLAYFIELD.has_point(c.mouse):
		return null
	var hint
	var best = INF
	for item in items:
		if item.state not in ["idle","charging"]:
			continue
		var distance = c.run.pos.distance_to(item.pos)
		if c.controller and not c.focus:
			var reach = Scenery.SPECS[item.kind].pulse
			if distance>reach or not c.run.map.clear_ray(c.run.pos,item.pos):
				continue
		else:
			distance = c.mouse.distance_to(item.pos+d)
			if not item.focused and (distance>item.radius+12 or not c.run.map.clear_ray(c.run.pos,item.pos)):
				continue
		if distance<best:
			hint = item
			best = distance
	return hint

static func sentry_label(c,p,item):
	var charging = item.state=="charging"
	var prize = Scenery.Chips.NAMES[item.chip]+" chip"
	var text = ("Interrupt now" if charging else "Destroy during lock")+"    /    "+prize
	var width = c.bold.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+25
	var x = clampf(p.x,14+width*.5,1426-width*.5)
	var side = -1 if item.aim.y>=0 else 1
	# The beam and its edges must stay readable even when the battery
	# points straight at the pilot. Put the label behind the barrel.
	var choice = Vector2(x,p.y+side*73)
	var offset = c.offset()
	for q in [choice,Vector2(p.x-signf(item.aim.x)*(62+width*.5),p.y),
			Vector2(x,p.y-side*69)]:
		var area = Rect2(q-Vector2(width*.5,15),Vector2(width,30))
		if not PLAYFIELD.grow(-4).encloses(area) or area.intersects(c.hud.LOCAL_MAP):
			continue
		if area.grow(44).has_point(c.run.pos+offset) or area.grow(37).has_point(p):
			continue
		if charging and (q-p).dot(item.aim)>0:
			continue
		choice = q
		break
	if choice.y<104 or choice.y>780:
		return
	var box = Rect2(choice-Vector2(width*.5,15),Vector2(width,30))
	var color = Scenery.Chips.COLOR[item.chip]
	c.cut_panel(box,color,5)
	c.cut_panel(box.grow(-1.5),Color("041120f5"),5)
	c.middle(choice.x,choice.y+6,text,16,c.ICE,true)

static func label(c,p,item):
	if item.kind=="sentry":
		sentry_label(c,p,item)
		return
	var words = NAME[item.kind]
	var color = TINT[item.kind]
	match item.state:
		"primed":
			words = "Blast  %.1fs"%(ceilf(item.timer*10)*.1)
			color = Color("ff8c66")
		"field":
			words = "Repairs  %.1fs"%(ceilf(item.timer*10)*.1)
		_:
			var action = "Fire  [RMB]"
			if c.focus and item.focused:
				action = "Targeted"
			elif c.controller:
				action = "Pulse  [X]" if c.run.charge<=0 else "Pulse  %.1fs"%c.run.charge
			words += "    /    "+action
	var width = c.bold.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+24
	var y = p.y+item.radius+30
	var hero = c.run.pos+c.offset()
	if y>779 or absf(p.x-hero.x)<width*.5+48 and absf(y-hero.y)<61:
		y = p.y-item.radius-36
	var x = clampf(p.x,14+width*.5,1426-width*.5)
	var box = Rect2(x-width*.5,y-14,width,28)
	c.cut_panel(box,Color(color,.83),5)
	c.cut_panel(box.grow(-1.2),Color("041120ef"),5)
	c.middle(x,y+5,words,15,color,true)

func floor_pass(c,d):
	var hint = nearest_hint(c,c.run.scenery,d)
	if hint and hint.kind!="sentry":
		preview(c,hint,hint.pos+d)
	for item in c.run.scenery:
		var p = item.pos+d
		if item.state=="spent" and SCREEN.has_point(p):
			sprite(c,item,p,0.0,true)
		elif item.state in ["primed","field"] and SCREEN.grow(item.reach).has_point(p):
			field(c,item,p)
	return hint

func active_pass(c,d,hint):
	# Smoke from the first cell shouldn't hide the countdown on the next.
	var t = 0.0 if c.options.values.reduced_motion else c.clock
	for item in c.run.scenery:
		var p = item.pos+d
		if item.state in ["charging","live"]:
			cannon(c,item,p,d)
		if item.state=="spent" or not SCREEN.has_point(p):
			continue
		sprite(c,item,p,t,false)
		markings(c,item,p,hint==item)
		if (hint==item or item.state in ["primed","field"] or (item.state=="charging" and not hint)) and PLAYFIELD.has_point(p):
			label(c,p,item)
