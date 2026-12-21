extends RefCounted

# Tap once to route around a wall. Hold in free space or drag off a route
# to steer continuously. Steering uses a fixed origin so camera lead, recoil
# and parallax can never feed back into the next simulation tick.
const HOLD = .16
const DRAG = 13.0
# Includes the 42 px of camera lead at cruise, plus a hull impact.
const DEAD = 52.0
const FULL = 122.0
var anchor = Vector2.ZERO
var time = 0.0
var pressed = false
var steering = false
var targeted = false
var nearby
var detour
var command = Vector2.ZERO

func stop():
	pressed = false
	steering = false
	targeted = false
	nearby = null
	detour = null
	command = Vector2.ZERO
	time = 0.0

func begin(a,site=null):
	if not a.run.map.area or a.hud.panel!="" or (not site and a.direction()!=Vector2.ZERO):
		return
	pressed = true
	anchor = a.mouse
	nearby = site
	targeted = site!=null or a.waypoint!=null

func release(a):
	# After a flight the pilot is sitting on top of the gate. A tap should
	# reopen its briefing, a drag from the exact same spot should depart.
	var site = nearby
	var target = detour
	var moved = steering or anchor.distance_squared_to(a.mouse)>=DRAG*DRAG
	stop()
	if moved or a.hud.panel!="":
		return
	if site and site in a.run.map.sites:
		a.interact(site)
	elif target!=null:
		a.navigate(target)

static func intent(delta):
	var radius = delta.length()
	if radius<=DEAD:
		return Vector2.ZERO
	return delta.normalized()*smoothstep(DEAD,FULL,radius)

func update(a,dt):
	if not pressed:
		return
	time += dt
	if not steering and (anchor.distance_squared_to(a.mouse)>=DRAG*DRAG or (not targeted and time>=HOLD)):
		steering = true
		nearby = null
		detour = null
		a.run.path.clear()
		a.waypoint = null
	if steering:
		command = intent(a.mouse-a.CENTER)

func paint(c):
	if not steering or c.hud.panel!="":
		return
	var p = c.mouse
	var power = command.length()
	if not c.focus:
		# Brackets keep the actual pointer hotspot and the destination clear.
		c.draw_arc(p,13,0,TAU,30,Color(c.INK,.82),4,true)
		c.draw_arc(p,13,0,TAU,30,Color(c.AQUA,.42),1.5,true)
		if power>0:
			c.draw_arc(p,13,-PI*.5,TAU*power-PI*.5,30,c.AQUA,2,true)
	if power<=0:
		return
	var dir = command.normalized()
	var side = dir.orthogonal()
	var nose = c.run.pos+c.offset()
	# A small thrust indicator lives on the hull. Even if a held cursor
	# leaves the playable viewport, direction and analog speed remain clear.
	for i in (2 if power>.68 else 1):
		var point = nose+dir*(63+i*10)
		var edge = point-dir*6
		var path = PackedVector2Array([edge+side*7,point,edge-side*7])
		c.draw_polyline(path,Color(c.INK,.94),5,true)
		c.draw_polyline(path,Color(c.AQUA,.55+.45*power),2.1,true)
