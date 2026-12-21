extends RefCounted

# The inspection camera reuses the flight geometry and the actual parts.
# This viewport renders only while inspecting, and only on pose or part
# changes. Nothing here mutates the pilot, saved build or flight equipment.
const Assembly = preload("res://world/assembly.gd")
const Hardware = preload("res://world/hardware.gd")
const Dock = preload("res://ui/model_dock.gd")
const GLASS = Dock.GLASS
const BUTTON = Rect2(380,114,125,36)
const LEFT = Rect2(336,114,37,36)
const BACK = Rect2(378,114,85,36)
const RIGHT = Rect2(468,114,37,36)
const PITCH = .59
const ANGLE = .44

var room
var index = 0
var snapshot = []
var projection = Transform2D.IDENTITY
var inverse = Transform2D.IDENTITY

func active():
	return is_instance_valid(room)

func clear():
	if active():
		room.queue_free()
	room = null
	snapshot.clear()

func start(h):
	var previous = room
	clear()
	room = Assembly.new()
	if is_instance_valid(previous):
		# Swapping a frame or computer keeps the same equipment atlases.
		# Reuse the sampled silhouettes while the pilot is inspecting.
		room.samples = previous.samples
		room.shape_cache = previous.shape_cache
		room.lamp_cache = previous.lamp_cache
	room.variant = h.frame_id
	room.core = h.core_id
	h.add_child(room)
	room.size = Vector2i(GLASS.size*2)
	room.msaa_3d = Viewport.MSAA_2X
	if not h.hidden.is_connected(clear):
		h.hidden.connect(clear)

func fit():
	var aspect = GLASS.size.x/GLASS.size.y
	var rotation = Basis(Vector3.RIGHT,-PITCH)*Basis(Vector3.BACK,index*ANGLE)
	room.stage.basis = rotation
	room.stage.position = Vector3(0,-.04,0)
	# Keep the far wing and both escort craft inside the glass at every
	# angle, including a grown set of alien fins.
	var height = 1.115
	for i in room.pieces.size():
		var margin = (Hardware.SIZES[i].length()*.5+7.)/336.
		for part in room.pieces[i]:
			part.node.position = part.dock
			var q = room.stage.transform*part.dock
			height = maxf(height,2.*maxf(absf(q.y)+margin,(absf(q.x)+margin)/aspect))
	room.camera.size = height
	# Project the footprint of each socket onto the glass. The click test
	# applies its inverse, so paired barrels and angled wings stay distinct.
	var magnification = GLASS.size.y/(336.*height)
	projection.x = Vector2(rotation.x.x,-rotation.x.y)*magnification
	projection.y = Vector2(-rotation.y.x,rotation.y.y)*magnification
	inverse = projection.affine_inverse()
	room.render_target_update_mode = SubViewport.UPDATE_ONCE

func bellwire(node):
	# Gold jaws linked by a live conductor, as on the in-flight sprite.
	for side in [-1,1]:
		var tip = Vector3(side*12,22,14)
		room.ribbon(node,Vector3(side*17,0,7),tip,Color("fbbd56"))
		room.ribbon(node,tip,Vector3(0,24,15),Color("93fbed"))
		room.beacon(node,tip,4.,Color("ffdc7a"))
		room.beacon(node,tip+Vector3.BACK*3.,1.9,Color("fff9d2"))
	room.beacon(node,Vector3(0,0,14),4.,Color("93fbed"))

func finish_mount(i,item):
	# Keep the same identifiers as Hardware.paint on the top view. Mesh
	# details are attached at the socket and turn with the mounted part.
	if not item:
		return
	var size = Hardware.SIZES[i]
	var height = Assembly.HEIGHTS[i]
	for part in room.pieces[i]:
		var node = part.node
		if item.has("bellwire"):
			bellwire(node)
		if item.has("mastery"):
			var tint = Hardware.Mastery.TINT[item.mastery]
			for side in [-1,1]:
				var base = Vector3(side*size.x*.28,-size.y*.12,height*.6)
				var tip = Vector3(side*size.x*.48,size.y*(-.39 if item.mastery==0 else .20),height*.7)
				room.ribbon(node,base,tip,tint)
		if item.has("vault"):
			var jewel = [Color("55ffe1"),Color("ff944a"),Color("fd92ff")][item.vault]
			for side in [-1,1]:
				room.beacon(node,Vector3(side*size.x*.43,-size.y*.06,height*.64),size.x*.10,jewel)
		if item.has("freight"):
			if i==6:
				for side in [-1,1]:
					var bend = Vector3(side*13,3,8)
					room.ribbon(node,Vector3(side*10,11,6),bend,Color("25efb2"))
					room.ribbon(node,bend,Vector3(side*11,-14,7),Color("25efb2"))
			else:
				room.beacon(node,Vector3(0,0,13),3.2,Color("fff2ae"))
				for j in 3:
					var axis = Vector2.from_angle(j*TAU/3)
					var tip = axis.rotated(1.36)*11.
					room.ribbon(node,Vector3(axis.x*11,axis.y*11,11),Vector3(tip.x,tip.y,11),Color("ffc475"))

func glow(i,strength):
	if i>=0:
		for part in room.pieces[i]:
			for mesh in part.node.get_children():
				if mesh.material_override is ShaderMaterial:
					mesh.material_override.set_shader_parameter("glow",strength)

func sync(h):
	if not active():
		return
	if room.variant!=h.frame_id or room.core!=h.core_id:
		start(h)
	var selected = h.PORTS.find(h.port)
	if snapshot!=h.candidate:
		snapshot = h.candidate.duplicate(true)
		room.install(snapshot,selected)
		for i in snapshot.size():
			finish_mount(i,snapshot[i])
		fit()
	elif room.focused!=selected:
		glow(room.focused,0.)
		room.focused = selected
		glow(selected,.38)
		room.render_target_update_mode = SubViewport.UPDATE_ONCE

func select(h):
	if active():
		clear()
	else:
		index = -1
		start(h)
		sync(h)

func spin(direction):
	index = posmod(index+direction+1,3)-1
	fit()

func cycle(h):
	if not active() or index==1:
		select(h)
	else:
		spin(1)
	h.g.sfx("tick")

func click(h,p):
	if active() and (LEFT.has_point(p) or RIGHT.has_point(p)):
		spin(1 if RIGHT.has_point(p) else -1)
	elif (BACK if active() else BUTTON).has_point(p):
		select(h)
	else:
		return false
	h.g.sfx("tick")
	return true

func point(i,side):
	var group = room.pieces[i]
	var part = group[1 if group.size()>1 and side>0 else 0]
	return GLASS.position+GLASS.size*room.project(part)

func control(h):
	if active():
		h.action(BACK,"Top view",false,true,true)
		for right in [false,true]:
			var r = RIGHT if right else LEFT
			h.action(r,"")
			h.chevron(r.get_center(),h.AQUA,.87,1 if right else -1)
	else:
		h.action(BUTTON,"")
		var text = "3D   Flick RS" if h.pad else "3D view  [V]"
		h.fit_text(BUTTON.position.x+32,BUTTON.position.y+24,text,86,16,h.ICE,true)
		var center = BUTTON.position+Vector2(17,18)
		var hex = PackedVector2Array()
		for i in 7:
			hex.append(center+Vector2.from_angle(-PI*.5+i*TAU/6)*9.)
		h.draw_polyline(hex,h.AQUA,1.5,true)
		for i in [1,3,5]:
			h.draw_line(center,hex[i],h.AQUA,1.3,true)

func draw(h):
	h.draw_texture_rect(room.get_texture(),GLASS,false)
