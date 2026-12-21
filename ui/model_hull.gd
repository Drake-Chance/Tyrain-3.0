extends RefCounted

const Gear = preload("res://gear.gd")
const Hardware = preload("res://world/hardware.gd")
const Dock = preload("res://ui/model_dock.gd")
const CENTER = Dock.CENTER
const INK = Dock.DEEP
const SIZE = Vector2(336,336)

# Keep the hit areas in the same orthographic space as Hardware.paint.
# A paired weapon has two interchangeable targets. The two sidekicks
# are independent slots, even when identical parts are installed.
static func point(frame,i,side=1,viewer=null):
	if viewer and viewer.active() and viewer.room.variant==frame:
		return viewer.point(i,side)
	return CENTER+Hardware.port(frame,i,side)

static func piece(frame,p,viewer=null):
	if not Dock.GLASS.has_point(p):
		return -1
	var target = -1
	var inverse = viewer.inverse if viewer and viewer.active() and viewer.room.variant==frame else Transform2D.IDENTITY
	var nearest = 1.
	for i in Hardware.PAINT_ORDER:
		var extent = Hardware.SIZES[i]*.5+Vector2.ONE*8
		for side in [-1,1] if Hardware.paired(i) else [1]:
			var key = point(frame,i,side,viewer)
			var distance = (inverse.basis_xform(p-key)/extent).length_squared()
			if distance<=nearest:
				target = i
				nearest = distance
	return target

static func exhaust(h,frame,part,t):
	var port = Gear.Hull.OUTLET[frame]
	var jet = Hardware.exhaust(part,frame)
	for side in [-1,1]:
		var p = CENTER+Vector2(side*port.x,port.y)
		var length = (26 if part else 9)*(1.+.047*sin(t*11.8+side))
		Dock.light(h,p+Vector2.DOWN*11,Vector2(51,54),Color(jet,.58))
		var skirt = PackedVector2Array([p-Vector2(13,0),p+Vector2(13,0),p+Vector2(5,length),p+Vector2(-5,length)])
		h.draw_polygon(skirt,PackedColorArray([jet,jet,Color(jet,0.),Color(jet,0.)]))

static func body(h,frame,parts,core,t):
	var texture = h.Textures.fetch(Gear.Hull.LIVERY[frame])
	var rect = Rect2(CENTER-SIZE*.5,SIZE)
	for i in 3:
		var depth = Vector2(4+i*2,6+i*3)
		h.draw_texture_rect(texture,Rect2(rect.position+depth,rect.size),false,Color("01080fa1"))
	exhaust(h,frame,parts[6],t)
	h.draw_texture_rect(texture,rect,false,Hardware.skin(parts))
	Hardware.paint(h,parts,frame,CENTER,1.,0,false,-1,t)
	Hardware.core(h,core,frame,CENTER,1.,0)
	var outlet = Gear.Hull.OUTLET[frame]
	var jet = Hardware.exhaust(parts[6],frame)
	for side in [-1,1]:
		var p = CENTER+Vector2(side*outlet.x,outlet.y+4)
		Dock.light(h,p,Vector2(29,28),Color(jet.lightened(.31),.77))
		Dock.light(h,p,Vector2(14,8),Color(jet.lightened(.81),.71))

static func socket(h,p):
	h.draw_circle(p,13,Color("060e1aec"),true,-1,true)
	h.draw_arc(p,12,0,TAU,28,h.STEEL,1.5,true)
	h.box(p.x-6,p.y-1,12,2,h.SILVER)
	h.box(p.x-1,p.y-6,2,12,h.SILVER)

static func brackets(h,p,i,tint,charge,projection):
	projection.origin = p
	h.draw_set_transform_matrix(projection)
	var d = Hardware.SIZES[i]*.5+Vector2.ONE*(3+charge)
	var edge = minf(10.,minf(d.x,d.y)*.52)
	for x in [-1,1]:
		for y in [-1,1]:
			var at = Vector2(x*d.x,y*d.y)
			var path = PackedVector2Array([at-Vector2(edge*x,0),at-Vector2(3*x,0),
				at-Vector2(0,3*y),at-Vector2(0,edge*y)])
			h.draw_polyline(path,INK,4.7,true)
			h.draw_polyline(path,tint,2.2,true)

	h.draw_set_transform(Vector2.ZERO)

static func locator(h,frame,i,sign_x,tint,projection):
	# Connect the selected socket to a short cutaway label over the deck.
	var side = -1 if i==8 else 1 if i==9 else sign_x
	var p = h.model.point(frame,i,side)
	var at = p+projection.basis_xform(Vector2(side*Hardware.SIZES[i].x*.5,-Hardware.SIZES[i].y*.5))
	var x = 44 if side<0 else 499
	var baseline = 206.
	var a = Vector2(x,baseline)
	var bend = Vector2(at.x,baseline)
	var length = minf(38.,absf(at.x-x)*.5)
	var b = bend+Vector2(side*length,0)
	if absf(at.x-x)<24:
		b = bend
	var c = at-Vector2(0,minf(41.,at.y-baseline))
	var path = PackedVector2Array([a,b,c,at])
	h.draw_polyline(path,Color("03101ad9"),3.8,true)
	h.draw_polyline(path,Color(tint,.69),1.5,true)
	h.draw_circle(a,3,tint,true,-1,true)
	var label = h.NAMES[i].to_upper()
	var left = x if side<0 else x-h.SECTION_FONT.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
	h.caption(left,196,label,18,tint)

static func paint(h,active,hot,t):
	var frame = h.frame_id
	var target = active if hot<0 else hot
	var side = -1
	if hot>=0 and not h.pad and Dock.GLASS.has_point(h.mouse):
		var a = h.model.point(frame,target,-1)
		var b = h.model.point(frame,target,1)
		if h.mouse.distance_squared_to(a)>h.mouse.distance_squared_to(b):
			side = 1
	var tint = h.ICE if hot>=0 and hot!=active else h.AQUA
	var viewer = h.model.viewer
	var projection = viewer.projection if viewer.active() else Transform2D.IDENTITY
	Dock.paint(h,t,viewer.active())
	locator(h,frame,target,side,tint,projection)
	if viewer.active():
		viewer.draw(h)
	else:
		body(h,frame,h.candidate,h.core_id,t)
	for i in Hardware.PAINT_ORDER:
		var marked = i==target
		if h.candidate[i] and not marked and i!=active:
			continue
		for sign_x in [-1,1] if Hardware.paired(i) else [1]:
			var p = h.model.point(frame,i,sign_x)
			if not h.candidate[i]:
				socket(h,p)
			if marked or i==active:
				var accent = tint if marked else Color(h.AQUA,.72)
				Dock.light(h,p,Hardware.SIZES[i]*.87,Color(accent,.24 if marked else .10))
				brackets(h,p,i,accent,.8+.62*sin(t*2.84) if marked else 0.,projection)
