extends RefCounted

# The nav computer keeps a destination ID, never a reference to an enemy
# or site after its sector has been unloaded.
const Sector = preload("res://world/rogue_map.gd")
const Intel = preload("res://world/pursuit_intel.gd")
const Craft = preload("res://ui/pursuit_craft.gd")
const Convoy = preload("res://ui/freight_intel.gd")
const Surface = preload("res://ui/surface_course.gd")
const Forge = preload("res://ui/foundry_map.gd")
const PIN_COLOR = Color("ffc66d")
const EDGES = Rect2(16,95,1408,696)
const HEIGHT = 40
const SCREEN = Rect2(0,81,1440,725)
# Match the pilot's slide radius while allowing a ray tangent to a bulkhead.
const CLEARANCE = 19.999
var lead = preload("res://world/gate_lead.gd").new()
var hunt = Intel.new()
var tracked = ""
var followed = ""
var course = ""
var course_end = Vector2.ZERO
var intercepting = false
var suggested = ""
var id = ""
var title = ""
var route = []
var distance = 0.0
var direction = Vector2.ZERO
var seal = false
var origin = Vector2.ZERO
var goal = Vector2.ZERO
var marker = Rect2()
var turn = PackedVector2Array()
var direct = false
var sample = Vector2.ZERO
var offline = -1

func reset():
	# Local pins expire at the airlock. Leads and bounties resolve a new
	# local waypoint after travel without retaining the old scene.
	tracked = ""
	followed = ""
	course = ""
	intercepting = false
	offline = -1
	suggested = ""
	id = ""
	title = ""
	route.clear()
	direction = Vector2.ZERO
	distance = 0.0
	marker = Rect2()
	turn.clear()

static func units(length):
	return "%.1f km"%(length/1000.0) if length>=1000 else "%d m"%roundi(length)

static func length_from(start,steps):
	var total = 0.0
	for point in steps:
		total += start.distance_to(point)
		start = point
	return total

static func rescue(a):
	if a.run.map.area==Sector.ASH:
		return null
	var point = a.lantern.target(a)
	if point==null:
		return null
	return {"kind":"lantern","id":"lantern-%d"%a.run.map.area,"pos":point,"title":"Rescue signal"}

static func find(a,key):
	if key=="" or a.run.record.taken.has(key):
		return null
	if key.begins_with("lantern-"):
		return rescue(a)
	if key==Surface.NEST:
		return Surface.signal_at(a)
	for site in a.run.map.sites:
		if site.id==key:
			return site
	for enemy in a.run.enemies:
		if enemy.id==key and (enemy.get("freight",false) or (enemy.elite and enemy.hp>0)):
			return enemy
	return null

func objective(a):
	var run = a.run
	var map = run.map
	var state = run.record
	var dest = -1
	match map.area:
		Sector.ASH:
			return Forge.objective(run,suggested)
		Sector.SALT:
			return Surface.objective(a,suggested)
		Sector.PORT:
			dest = 5 if state.evidence(2) else 4
		Sector.DRIFT:
			if state.evidence(2):
				dest = Sector.PORT
			elif state.unlocked(Sector.REACH):
				dest = Sector.REACH
			elif state.evidence(0) or state.evidence(1):
				dest = Sector.MERCY if state.evidence(0) else Sector.CINDER
			else:
				# Both routes are valid. Keep the last suggestion near the
				# center line so a little strafing cannot swap the bearing.
				var last = find(a,suggested)
				dest = Sector.MERCY if run.pos.x>0 else Sector.CINDER
				if last and last.kind=="wreck" and absf(run.pos.x)<130:
					dest = last.to
		Sector.REACH:
			if state.evidence(2):
				dest = Sector.DRIFT
			elif not state.unlocked(Sector.COURT):
				return find(a,map.officer())
			else:
				dest = Sector.COURT
		_:
			if not state.evidence(2):
				if map.seal:
					return find(a,map.officer())
				if not state.taken.has(map.boss()):
					return find(a,map.boss())
			dest = Sector.REACH if map.area==Sector.COURT else Sector.DRIFT
	for site in map.sites:
		if site.to==dest:
			return site
	return null

# The east side of a sealed bridge is unreachable. Guide the pilot to
# the key holder first, keeping the original pin for when the door opens.
static func reachable(a,target):
	if target and target.get("tide",-1)==3 and not Sector.Tide.open(a.run.record):
		return Surface.pump(a.run)
	if target and a.run.map.seal and target.pos.x>Sector.DOOR.end.x:
		return find(a,a.run.map.officer())
	return target

static func interaction(target):
	return null if target.has("elite") or target.kind in ["lantern","lead","brine"] else target

func waypoint(a):
	if a.run.map.area==Sector.ASH:
		return -1
	if lead.active():
		hunt.clear()
		return lead.waypoint(a)
	return hunt.waypoint(a)

func pinned(a):
	var item = find(a,tracked)
	if item:
		return item
	tracked = ""
	if a.run.map.area==Sector.ASH:
		return null
	if lead.active():
		hunt.clear()
		return lead.target(a)
	return hunt.target(a)

func hold_course(a,key):
	if a.run.path and a.run.map.area==Sector.ASH:
		var target = find(a,key)
		if target:
			a.run.path = Forge.approach(a.run,target)
	elif a.run.path and a.run.map.area==Sector.SALT:
		var target = reachable(a,find(a,key))
		if target:
			a.run.path = Surface.approach(a.run,target)
	elif a.run.path:
		Intel.approach(a.run,key)
	if not a.run.path:
		return
	# Confirm each planned segment against the actual hull clearance before
	# handing control to the pilot, including at the edge of an open doorway.
	var start = a.run.pos
	for step in a.run.path:
		if not a.run.map.clear_ray(start,step,CLEARANCE):
			a.stop()
			a.run.tell("No flight path")
			return
		start = step
	course = key
	course_end = a.run.path.back()
	var haul = a.run.convoy.hauler
	if haul and haul.id==key:
		intercepting = true
		advance(a)
	a.g.sfx("tick")

func cancel_intercept(a):
	if not intercepting and course!=Surface.NEST:
		return
	if intercepting:
		intercepting = false
		a.run.convoy.tracked = false
	if a.run.path and a.run.path.back()==course_end:
		a.run.path.clear()
	course = ""

# A pin tracks the live contact but never touches the helm. Only a plotted
# course grants control, and even a single tick of manual input takes it back.
func advance(a,input=Vector2.ZERO):
	if course==Surface.NEST:
		if input!=Vector2.ZERO or a.run.blink>0 or a.run.hull<=0:
			cancel_intercept(a)
		return
	if not intercepting:
		return
	var run = a.run
	var convoy = run.convoy
	if input!=Vector2.ZERO or run.blink>0 or run.hull<=0 or convoy.claimed or not convoy.hauler or convoy.hauler.id!=course:
		cancel_intercept(a)
		return
	convoy.tracked = true
	course_end = Convoy.intercept(run)
	run.path = [course_end]

func click(h,p):
	if not marker.has_point(p):
		return false
	var a = h.a
	# Resolve the ID that was actually painted. A moving target may be gone
	# by the next input frame, and the click should never fall through.
	var target = pinned(a) if id==followed else find(a,id)
	if not target or target.id!=id:
		return true
	target = reachable(a,target)
	if target:
		var site = interaction(target)
		if site and a.run.pos.distance_to(site.pos)<=Sector.RADIUS and a.run.map.clear_ray(a.run.pos,site.pos,CLEARANCE):
			a.interact(site)
		else:
			a.navigate(target.pos,site)
			hold_course(a,target.id)
	return true

func choose(a):
	var target = pinned(a)
	followed = target.id if target else ""
	# Charting an enemy or a rescue point has no automatic interaction at
	# the end. A new free-space click must still cancel that named course.
	if a.run.path and a.waypoint:
		course = a.waypoint.id
		course_end = a.run.path.back()
	elif not intercepting and (not a.run.path or a.run.path.back()!=course_end):
		course = ""
	var active = target if course==followed else find(a,course)
	if active:
		target = active
	else:
		course = ""
	if not target:
		target = objective(a)
		suggested = target.id if target else ""
	return reachable(a,target)

func update(a):
	var run = a.run
	var map = run.map
	var target = choose(a)
	direction = Vector2.ZERO
	distance = 0.0
	if not target:
		id = ""
		route.clear()
		return
	var start = run.pos
	var changed = id!=target.id or seal!=map.seal
	title = target.title
	id = target.id
	seal = map.seal
	# A clear straight line only needs a ray test. Interior routes use the
	# movement graph and are kept across frames, including during a firefight.
	if map.area==Sector.ASH and run.path and course==target.id:
		route = run.path.duplicate()
		if route.back()!=target.pos:
			route.append(target.pos)
		direct = route.size()==1
	elif map.area==Sector.SALT:
		coastal_route(run,target,changed)
	elif map.clear_ray(start,target.pos,CLEARANCE):
		route = [target.pos]
		direct = true
	else:
		var travel = start.distance_to(origin)
		var lost = route and start!=sample and not map.clear_ray(start,route[0],CLEARANCE)
		if changed or direct or travel>110 or goal.distance_to(target.pos)>38 or lost:
			origin = start
			goal = target.pos
			route = Forge.route(run,target) if map.area==Sector.ASH else map.route(start,goal)
		direct = false
		while route.size()>1 and map.clear_ray(start,route[1],CLEARANCE):
			route.pop_front()
	sample = start
	if not route:
		return
	distance = length_from(start,route)
	direction = start.direction_to(route[0])

func coastal_route(run,target,changed):
	var n = Sector.Tide.count(run.record)
	if run.path and course==target.id:
		# Show the bearing to the current light even when the radar and
		# the helm already know the rest of the route to the nursery.
		var next = run.path.find(target.pos) if target.id==Surface.NEST else -1
		route = run.path.slice(0,next+1) if next>=0 else run.path.duplicate()
		if route.back()!=target.pos:
			route.append(target.pos)
	elif changed or not route or n!=offline or origin.distance_to(run.pos)>100 or goal.distance_to(target.pos)>65:
		route = Surface.route(run,target)
		origin = run.pos
		goal = target.pos
		offline = n
	else:
		route[-1] = target.pos
		while route.size()>1 and run.pos.distance_to(route.front())<65:
			route.pop_front()
	direct = route.size()==1

func exclusions(h):
	var a = h.a
	var run = a.run
	var blocked = []
	if run.map.area:
		blocked.append(h.LOCAL_MAP.grow(10))
		if a.radio.left>0:
			blocked.append(a.radio.LINK.grow(8))
		if run.record.enlisted():
			blocked.append(Rect2(17,100,251,116))
		if a.recall>0 or run.map.closest(run.pos):
			blocked.append(h.PROMPT.grow(8))
	if run.notice_time>0:
		blocked.append(Rect2(342,741,756,56))
	if h.loot_rect.has_area():
		blocked.append(h.loot_rect.grow(10))
	if h.bridge_rect.has_area():
		blocked.append(h.bridge_rect.grow(10))
	if run.map.area==Sector.ASH and run.forge.active:
		blocked.append(h.Foundry.EDGE.grow(10))
	var offset = a.offset()
	if run.map.area==Sector.SALT:
		var light = a.brine.target(a)
		if light!=null:
			blocked.append(Rect2(light+offset-Vector2.ONE*78,Vector2.ONE*156))
	if run.map.seal:
		blocked.append(Rect2(Sector.DOOR.get_center()+offset-Vector2(99,24),Vector2(198,48)))
	for site in run.map.sites:
		var rect = h.View.site_rect(a,site)
		if EDGES.intersects(rect):
			blocked.append(rect.grow(7))
		# The hull as well as its nameplate is clickable in free flight.
		var half = Vector2.ONE*(81 if site.kind=="stargate" else 57)
		var icon = Rect2(site.pos+offset-half,half*2)
		if EDGES.intersects(icon):
			blocked.append(icon)
	for prop in run.scenery:
		# A live device may show a focus hint or a detonation timer.
		var p = prop.pos+offset
		if prop.state!="spent" and SCREEN.has_point(p):
			blocked.append(Rect2(p-Vector2(120,89),Vector2(240,178)))
	for enemy in run.enemies:
		var p = enemy.pos+offset
		var radius = enemy.radius+20
		if not EDGES.grow(radius).has_point(p):
			continue
		blocked.append(Rect2(p-Vector2.ONE*radius,Vector2.ONE*radius*2))
		if enemy.get("freight",false) and Convoy.Art.PLAYFIELD.has_point(p):
			blocked.append(Convoy.Art.plate(p,run.pos+offset,enemy.aim,a.radio.left>0).grow(7))
		elif enemy.elite:
			# Reserve both possible health banner positions. The label flips
			# under the hull when the ship closes on the top of the viewport.
			for side in [-1,1]:
				var center = Vector2(clampf(p.x,109,1331),p.y+side*(enemy.radius+73))
				blocked.append(Rect2(center-Vector2(110,30),Vector2(220,60)))
	return blocked

static func safe(rect,blocked):
	for obstacle in blocked:
		if rect.intersects(obstacle):
			return false
	return true

# Project the next turn onto an inset rail. If HUD or a fighter occupies the
# spot, slide along the edge while preserving the true orientation of the arrow.
static func place(actor,heading,size,blocked):
	if heading==Vector2.ZERO:
		return Rect2()
	var half = size*.5
	var lo = EDGES.position+half
	var hi = EDGES.end-half
	var start = actor.clamp(lo,hi)
	var dx = INF if absf(heading.x)<.0001 else ((hi.x if heading.x>0 else lo.x)-start.x)/heading.x
	var dy = INF if absf(heading.y)<.0001 else ((hi.y if heading.y>0 else lo.y)-start.y)/heading.y
	var point = start+heading*minf(dx,dy)
	var ideal = Rect2((point-half).round(),size)
	if safe(ideal,blocked):
		return ideal
	var best = INF
	var found = Rect2()
	# The closest free slot on any edge starts or ends beside an obstacle.
	# This keeps movement smooth when an enemy passes under the indicator.
	for axis in 2:
		var along = 1-axis
		for edge in [EDGES.position[axis],EDGES.end[axis]-size[axis]]:
			var base = ideal.position
			base[axis] = edge
			if base.distance_squared_to(ideal.position)>=best:
				continue
			var slots = [base[along]]
			for block in blocked:
				if block.end[axis]>edge and block.position[axis]<edge+size[axis]:
					slots.append(floorf(block.position[along]-size[along]-3))
					slots.append(ceilf(block.end[along]+3))
			for slot in slots:
				base[along] = slot
				var cost = base.distance_squared_to(ideal.position)
				if cost<best:
					var rect = Rect2(base,size)
					if EDGES.encloses(rect) and safe(rect,blocked):
						found = rect
						best = cost
	return found

func corner(a,blocked):
	# Only mark a visible bend during manual flight. The automatic course
	# already draws the entire path and its own direction chevrons.
	if a.run.path or route.size()<2 or a.run.pos.distance_to(route[0])<100:
		return
	var p = route[0]+a.offset()
	var out = route[0].direction_to(route[1])
	var box = Rect2(p-Vector2(27,27),Vector2(54,54))
	if absf(direction.dot(out))>.86 or not EDGES.encloses(box) or not safe(box,blocked):
		return
	var tip = p+out*22
	var side = out.orthogonal()*7
	turn = PackedVector2Array([p-direction*22,p,tip,tip-out*8+side,tip,tip-out*8-side])

func locate(h):
	var a = h.a
	var previous = marker
	var last = id
	marker = Rect2()
	turn.clear()
	if a.run.map.area==Sector.PORT:
		return
	update(a)
	if not route or direction==Vector2.ZERO:
		return
	# Leave room for attack telegraphs during a duel or chase. A pilot
	# following the convoy can still find it after dodging off-screen.
	if a.run.bridge.active:
		return
	if a.run.map.area==Sector.ASH and a.run.forge.active:
		for twin in a.run.forge.twins:
			if twin and id==twin.id and SCREEN.grow(-40).has_point(twin.pos+a.offset()):
				return
	if id==Surface.NEST and course==id and SCREEN.has_point(route.back()+a.offset()):
		return
	if a.run.map.area==Sector.SALT and a.run.tide.active:
		var station = a.run.tide.target
		if station and station.id==id and SCREEN.has_point(station.pos+a.offset()):
			return
	var convoy = a.run.convoy
	if convoy.active and (id!=convoy.hauler.id or Convoy.Art.PLAYFIELD.has_point(convoy.hauler.pos+a.offset())):
		return
	# The captain's in-world banner already identifies this exact contact.
	# Keep tracking it and restore the arrow as soon as the banner leaves.
	var ace = a.run.pursuit.leader
	if ace and id==ace.id and Craft.PLAYFIELD.has_point(ace.pos+a.offset()):
		return
	var actor = a.run.pos+a.offset()
	var nearby = direct and SCREEN.grow(-55).has_point(actor+direction*distance)
	var blocked = exclusions(h)
	corner(a,blocked)
	# Keep the click target still while the mouse is on it. A sharp turn,
	# a new destination or a passing enemy always takes precedence.
	if not a.controller and last==id and previous.has_point(a.mouse):
		if actor.direction_to(previous.get_center()).dot(direction)>.8 and safe(previous,blocked):
			marker = previous
			return
	var width = 106
	if not nearby:
		width = ceili(h.bold.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x)+127
	marker = place(actor,direction,Vector2(width,HEIGHT),blocked)
	if not marker.has_area() and not nearby:
		marker = place(actor,direction,Vector2(106,HEIGHT),blocked)

func draw(h):
	locate(h)
	if not marker.has_area():
		return
	var tint = PIN_COLOR if followed!="" and course in ["",followed] else h.AQUA
	var hot = not h.a.controller and marker.has_point(h.a.mouse)
	if turn and not marker.grow(30).has_point(turn[1]):
		h.draw_polyline(turn,Color(h.INK,.76),6,true)
		h.draw_polyline(turn,Color(tint,.86),2.5,true)
	h.cut_panel(marker,h.ICE if hot else Color(tint,.78),7)
	h.cut_panel(marker.grow(-1.5),Color("16394b") if hot else Color("041020f5"),6)
	var p = marker.position+Vector2(22,HEIGHT*.5)
	var side = direction.orthogonal()*8
	h.draw_colored_polygon(PackedVector2Array([p+direction*12,p-direction*8+side,p-direction*4,p-direction*8-side]),tint)
	if marker.size.x>106:
		h.label(p.x+19,p.y+6,title,17,h.ICE,true)
	h.right(marker.end.x-11,p.y+6,units(distance),16,tint,true)
