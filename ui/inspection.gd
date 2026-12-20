extends RefCounted

const Assembly = preload("res://world/assembly.gd")
const Hardware = preload("res://world/hardware.gd")
const AREA = Rect2(47,132,900,630)
const INSPECT = Rect2(750,145,192,44)
const SPREAD = Rect2(62,147,222,44)
const RESET = Rect2(293,147,123,44)
const ZOOM_OUT = Rect2(801,690,54,44)
const ZOOM_IN = Rect2(868,690,54,44)
const YAW = -.52
const TILT = .58

var room
var dragging = false
var yaw = YAW
var tilt = TILT
var ratio = 1.0
var expanded = false
var amount = 0.0
var start = Vector2.ZERO
var axis = Vector2.ZERO
var repaint = true

func restore():
	yaw = YAW
	tilt = TILT
	ratio = 1.0
	expanded = false
	repaint = true
	axis = Vector2.ZERO
	dragging = false

func toggle(yard):
	yard.armed = false
	yard.game.sfx("tick")
	if room:
		room.queue_free()
		room = null
		return
	restore()
	amount = 0
	room = Assembly.new()
	room.variant = yard.game.gear.airframe
	room.core = yard.game.gear.core
	yard.add_child(room)
	update_parts(yard)

func update_parts(yard):
	if not room:
		return
	room.install(yard.candidate,yard.mount)
	repaint = true
	step(yard,0)

func step(yard,dt):
	if not yard.game.controls.pad or yard.game.controls.guide:
		axis = Vector2.ZERO
	if axis.length()>.25:
		orbit(axis*dt*250)
	var goal = float(expanded)
	if amount!=goal:
		amount = goal if yard.game.options.values.reduced_motion else move_toward(amount,goal,dt*3.2)
		repaint = true
	if repaint:
		room.pose(yaw,tilt,ratio,smoothstep(0,1,amount))
		repaint = false

func orbit(distance):
	yaw = wrapf(yaw-distance.x*.009,-PI,PI)
	tilt = clampf(tilt+distance.y*.008,0,1.27)
	repaint = true

func zoom(delta):
	ratio = clampf(ratio+delta,1.0,2.5)
	repaint = true

func point(part,anchor=false):
	return AREA.position+AREA.size*room.project(part,anchor)

func pick(yard,p):
	var distance = 43.0
	var index = -1
	var side = 1
	for i in room.pieces.size():
		for part in room.pieces[i]:
			var d = p.distance_to(point(part))
			if d<distance:
				index = i
				side = part.side
				distance = d
	if index>=0:
		room.side_focus = side
		if yard.mount!=index:
			yard.select_port(index)
		repaint = true
		yard.game.sfx("tick")

func handle(yard,event):
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_ESCAPE,KEY_O:
				if not event.echo:
					toggle(yard)
			KEY_SPACE:
				if not event.echo:
					expanded = not expanded
			KEY_HOME: restore()
			KEY_EQUAL,KEY_PLUS,KEY_KP_ADD: zoom(.25)
			KEY_MINUS,KEY_KP_SUBTRACT: zoom(-.25)
			KEY_Q,KEY_A: orbit(Vector2(-33,0))
			KEY_W: orbit(Vector2(0,-22))
			KEY_S: orbit(Vector2(0,22))
			KEY_D: orbit(Vector2(33,0))
			_: return false
		return true
	if event is InputEventMouseMotion and dragging:
		if event.button_mask&MOUSE_BUTTON_MASK_LEFT:
			orbit(event.relative)
		else:
			dragging = false
		return true
	if not event is InputEventMouseButton:
		return false
	var p = event.position
	if not event.pressed:
		if event.button_index==MOUSE_BUTTON_LEFT and dragging:
			dragging = false
			if p.distance_to(start)<5 and AREA.has_point(p):
				pick(yard,p)
			return true
		return false
	if not AREA.has_point(p):
		return false
	if event.button_index==MOUSE_BUTTON_WHEEL_DOWN:
		zoom(-.25)
	elif event.button_index==MOUSE_BUTTON_WHEEL_UP:
		zoom(.25)
	elif event.button_index==MOUSE_BUTTON_LEFT:
		if INSPECT.has_point(p):
			toggle(yard)
		elif SPREAD.has_point(p):
			expanded = not expanded
		elif RESET.has_point(p):
			restore()
		elif ZOOM_OUT.has_point(p):
			zoom(-.25)
		elif ZOOM_IN.has_point(p):
			zoom(.25)
		else:
			start = p
			dragging = true
	return true

func draw(yard):
	var center = AREA.get_center()
	var item = yard.candidate[yard.mount]
	var tint = Hardware.Bio.Strain.color(item) if Hardware.Bio.alien(item) else yard.AQUA
	yard.box(47,132,900,630,Color("091424"))
	for i in 24:
		yard.line(51+i*38,132,51+i*38,761,Color("122239"))
	for i in 17:
		yard.line(47,138+i*38,947,138+i*38,Color("122239"))
	yard.draw_texture_rect(yard.game.glow,AREA,false,Color(tint,.14))
	for r in [207,257,273]:
		yard.ring(center.x,center.y,r,Color(tint,.19))
	for i in 120:
		var u = Vector2.from_angle(i*TAU/120+yaw)
		yard.draw_line(center+u*(262 if i%10==0 else 269),center+u*273,Color(tint,.57),1.4,true)
	yard.draw_texture_rect(room.get_texture(),AREA,false)
	for i in room.pieces.size():
		for part in room.pieces[i]:
			var p = point(part)
			if not AREA.grow(-20).has_point(p):
				continue
			var focus = i==yard.mount
			var c = tint if focus else yard.SILVER
			if amount>.02:
				var socket = point(part,true)
				if AREA.grow(-6).has_point(socket):
					yard.draw_dashed_line(socket,p,Color(c,.7*amount),1.6,5,true,true)
					yard.draw_circle(socket,3,Color(c,amount))
			if focus:
				var radius = minf(54,27*ratio)
				for j in 4:
					var offset = PI*.5*j+.2
					yard.draw_arc(p,radius,offset,offset+.98,14,yard.INK,5,true)
					yard.draw_arc(p,radius,offset,offset+.98,14,c,2.4,true)
			elif not yard.candidate[i]:
				yard.ring(p.x,p.y,8,c,1.4)
	var pad = yard.game.controls.pad
	yard.button(SPREAD,("Assemble" if expanded else "Separate")+("   [RB]" if pad else "   [Space]"))
	yard.button(RESET,"Reset")
	yard.button(INSPECT,"Top view   [LB]" if pad else "Top view   [I]")
	yard.button(ZOOM_OUT,"−",false,ratio<=1)
	yard.button(ZOOM_IN,"+",false,ratio>=2.5)
	yard.right(786,718,"%d%%"%roundi(100*ratio),16,yard.ICE,true)
	yard.cut_panel(Rect2(63,681,244,62),Color("08111af0"),7)
	yard.caption(78,705,yard.mount_title(yard.mount).to_upper(),16,tint)
	yard.label(78,729,yard.game.gear.title(yard.candidate[yard.mount]),19,yard.ICE,true)
