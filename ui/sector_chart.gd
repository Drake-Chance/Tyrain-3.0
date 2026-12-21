extends RefCounted

# Label positions and hit boxes are fixed for the lifetime of the paused chart.
# Route each selection to the real point in space, never to the text offset.
const Gate = preload("res://ui/explore_fx_gate.gd")
const Bearing = preload("res://ui/bearing.gd")
const Intel = preload("res://world/pursuit_intel.gd")
const Wanted = preload("res://ui/wanted_intel.gd")
const Bridge = preload("res://ui/bridge_intel.gd")
const Convoy = preload("res://ui/freight_intel.gd")
const Coast = preload("res://ui/salt_coast.gd")
const Surface = preload("res://ui/surface_course.gd")
const Survey = preload("res://ui/surface_map.gd")
const CoastIntel = preload("res://ui/surface_intel.gd")
const Tide = Surface.Tide
const Forge = preload("res://ui/foundry_map.gd")
const ForgeIntel = preload("res://ui/foundry_intel.gd")
const LABEL = Color("061322f7")
const TARGET = Color("ffc783")
const PIN = Rect2(693,659,168,44)
var bearing = Bearing.new()
var survey = Survey.new()
var pins = []
var index = -1
var marked = ""
var preview = null
var route = []
var preview_id = ""
var dossier = 0
var roster = false
var badge_selected = false

func reset():
	bearing.reset()
	dossier = 0
	roster = false
	badge_selected = false
	pins.clear()
	index = -1
	marked = ""
	preview = null
	route.clear()
	preview_id = ""

func hover(p):
	# Do not flip cards as the pointer crosses the chart on its way from
	# a squadron badge to the Pin button. Direct clicks remain available.
	if badge_selected:
		return
	var i = at(p)
	if i>=0:
		dossier = 0
		index = i

func inspect_badge(h,key,status):
	var point = pins.find_custom(func(item):return item.id==key)
	if point<0:
		h.note(status)
	else:
		index = -1 if index==point else point
		badge_selected = index>=0
		h.feedback = ""
		h.a.g.sfx("tick")

func click(h,p):
	if h.a.run.map.area==Forge.Ash.ZONE:
		for i in 2:
			if p.distance_to(Forge.badge(i))<=24:
				inspect_badge(h,Forge.Ash.id(i),Forge.Ash.PAIR[i]+" disabled.")
				return true
	if h.a.run.map.area==Tide.ZONE and not roster:
		for i in 4:
			if p.distance_to(Survey.badge_pos(i))<=22:
				inspect_badge(h,Tide.id(i),Tide.name_of(i)+(" sunk." if i==3 else " offline."))
				return true
	var zone = Wanted.badge_at(p) if roster else 0
	if zone:
		select_ace(h,0 if contact()==zone else zone)
		badge_selected = dossier==zone
		return true
	if PIN.has_point(p):
		toggle(h)
		return true
	if h.CHART.has_point(p):
		dossier = 0
		badge_selected = false
	return false

func right_click(h,p):
	if not h.CHART.has_point(p):
		return
	dossier = 0
	badge_selected = false
	var i = at(p)
	if i>=0:
		index = i
		toggle(h)
	elif marked!="":
		set_pin(h,"")
		h.a.g.sfx("tick")

func toggle(h):
	if pins.is_empty():
		return
	var zone = contact()
	if zone:
		if index<0:
			select_ace(h,0)
			return
		if bearing.hunt.area==zone:
			set_pin(h,"")
		else:
			set_pin(h,pins[index].id,zone)
		select_ace(h,zone)
		return
	index = maxi(0,index)
	var key = pins[index].id
	set_pin(h,"" if marked==key else key)
	h.a.g.sfx("equip")

func set_pin(h,key,zone=0):
	# A short trip below Cinder must not retire an orbital lead or bounty.
	if h.a.run.map.area==Forge.Ash.ZONE:
		bearing.tracked = key
		bearing.course = ""
		marked = key
		h.feedback = ""
		return
	var rebuild = bearing.lead.active()
	if not zone:
		bearing.hunt.clear()
	elif not bearing.hunt.start(h.a,zone):
		return
	bearing.lead.clear()
	bearing.tracked = "" if zone else key
	bearing.course = ""
	marked = key
	h.feedback = ""
	# An unsighted signal only belongs on the chart while the pilot
	# is following this particular lead.
	if rebuild:
		build(h)

func ace_blip(h,e,p,full):
	return Wanted.blip(h,e,p,full)

func surface_map(h,rect,full):
	if h.a.run.map.area==Forge.Ash.ZONE:
		Forge.paint(h,rect,full)
		return true
	if h.a.run.map.area!=Tide.ZONE:
		return false
	survey.paint(h,rect,full)
	return true

func surface_legend(h):
	if h.a.run.map.area==Forge.Ash.ZONE:
		Forge.legend(h)
		return true
	if h.a.run.map.area!=Tide.ZONE:
		return false
	Survey.legend(h)
	return true

func descent_blip(h,site,p,full):
	if site.kind=="lift":
		Forge.lift(h,p,10 if full else 5,false)
		return true
	if site.kind!="descent":
		return false
	h.draw_circle(p,13 if full else 6,h.INK)
	Coast.icon(h,p,10 if full else 5)
	return true

func freight_blip(h,e,p,full):
	if not e.get("freight",false):
		return false
	Convoy.Art.badge(h,p,12 if full else 6,Convoy.tint(h.a.run.convoy))
	return true

func contact():
	if dossier:
		return dossier
	return pins[index].entity.get("ace",-1)+1 if index>=0 else 0

func bridge_target():
	# The first pin can be a suggested destination. Only an actual selection
	# (mouse, controller or a course the pilot chose) replaces the case file.
	if index<0 or dossier:
		return null
	var target = pins[index].entity
	# Gate descriptors also name a boss, but only enemy hulls are elites.
	return target if target.get("elite",false) and target.boss else null

func freight_target():
	if index<0 or dossier:
		return null
	var target = pins[index].entity
	return target if target.get("freight",false) else null

func ace_card(h):
	if not contact():
		var site = pins[index].entity if index>=0 else null
		if h.a.run.map.area==Forge.Ash.ZONE or (site and site.kind=="lift"):
			ForgeIntel.card(h,site)
			return true
		if h.a.run.map.area==Tide.ZONE:
			CoastIntel.card(h,site)
			return true
		if site and site.kind=="descent":
			CoastIntel.descent(h,survey)
			return true
	if freight_target():
		Convoy.card(h)
		return true
	var boss = bridge_target()
	if boss:
		Bridge.card(h,boss)
		return true
	var zone = contact()
	if not zone:
		return false
	Wanted.card(h,zone)
	return true

func select_ace(h,zone):
	if zone and not Intel.known(h.a.run.record,zone):
		h.note("Visit another sector to identify this pilot.")
		return
	index = -1
	dossier = zone
	badge_selected = false
	if zone:
		var target = Intel.towards(h.a,zone)
		if target:
			index = pins.find_custom(func(item): return item.id==target.id)
	h.feedback = ""
	h.a.g.sfx("tick")

func next_ace(h):
	if not roster:
		return false
	for zone in Intel.AREAS:
		if zone>contact() and Intel.known(h.a.run.record,zone):
			select_ace(h,zone)
			return true
	select_ace(h,0)
	return true

func build(h):
	index = -1
	dossier = 0
	badge_selected = false
	preview_id = ""
	pins.clear()
	var run = h.a.run
	var map = run.map
	var scale = h.CHART.size/map.bounds.size
	var origin = h.CHART.get_center()
	var avoid = [Rect2(origin+run.pos*scale-Vector2(13,13),Vector2(26,26)),Rect2(origin-Vector2.ONE*4,Vector2.ONE*8)]
	var threats = []
	for enemy in run.enemies:
		var p = origin+enemy.pos*scale
		if enemy.get("press",-1)>=0:
			avoid.append(Rect2(p-Vector2.ONE*15,Vector2.ONE*30))
			pins.append(pin(enemy,p,Forge.Art.COLORS[enemy.press]))
		elif enemy.get("tide",-1) in [0,1,2,3]:
			avoid.append(Rect2(p-Vector2(14,14),Vector2(28,28)))
			pins.append(pin(enemy,p,Survey.Art.COLORS[enemy.tide]))
		elif enemy.get("freight",false):
			avoid.append(Rect2(p-Vector2(14,14),Vector2(28,28)))
			pins.append(pin(enemy,p,Convoy.tint(run.convoy)))
		elif enemy.elite:
			avoid.append(Rect2(p-Vector2(13,13),Vector2(26,26)))
			if enemy.id!=map.jailer():
				pins.append(pin(enemy,p,Wanted.Art.GOLD if enemy.get("ace",-1)>=0 else TARGET))
		elif map.area==Forge.Ash.ZONE:
			avoid.append(Rect2(p-Vector2.ONE*7,Vector2.ONE*14))
		elif not enemy.get("dormant",false) or map.area!=Tide.ZONE:
			threats.append(p)
	for s in map.sites:
		var p = origin+s.pos*scale
		var color = h.ICE
		match s.kind:
			"stargate": color = Gate.color(h,s)
			"cache": color = h.GOLD
			"lift": color = Forge.Lift.DROP
			"exit" when map.area==Forge.Ash.ZONE: color = Forge.Lift.RISE
			"descent": color = Coast.FOAM
			"witness": color = h.GREEN
			_: color = h.AQUA if not map.area or run.record.unlocked(s.to) else h.RED
		avoid.append(Rect2(p-Vector2(13,13),Vector2(26,26)))
		pins.append(pin(s,p,color))
	if map.area==Forge.Ash.ZONE:
		Forge.protect_wire(h.CHART,run.forge,avoid)
	elif map.area==Tide.ZONE:
		for i in 4:
			if not run.tide.sites[i]:
				var wreck = run.tide.wreck if i==3 else Tide.position(i)
				avoid.append(Rect2(origin+wreck*scale-Vector2.ONE*10,Vector2.ONE*20))
		var bio = Surface.signal_at(h.a)
		if bio:
			var p = origin+bio.pos*scale
			avoid.append(Rect2(p-Vector2(13,13),Vector2(26,26)))
			var trail = pin(bio,p,Survey.LIME)
			trail.lights = []
			for light in bio.trail:
				var point = origin+light*scale
				trail.lights.append(point)
				avoid.append(Rect2(point-Vector2.ONE*8,Vector2.ONE*16))
			pins.append(trail)
	var rescue = Bearing.rescue(h.a)
	if rescue:
		var p = origin+rescue.pos*scale
		avoid.append(Rect2(p-Vector2(13,13),Vector2(26,26)))
		pins.append(pin(rescue,p,h.GREEN))
	var active = bearing.pinned(h.a)
	roster = map.area!=Forge.Ash.ZONE and ((map.area!=Tide.ZONE and Intel.roster(h.a)) or bearing.hunt.area>0)
	marked = active.id if active else ""
	if active and active.kind=="lead":
		var p = origin+active.pos*scale
		avoid.append(Rect2(p-Vector2(13,13),Vector2(26,26)))
		pins.append(pin(active,p,Bearing.PIN_COLOR))
	# First D-pad step selects the current case objective, even when a
	# newly discovered optional gate has moved to the front of map.sites.
	var mission = bearing.objective(h.a)
	if mission:
		for i in pins.size():
			if pins[i].id==mission.id:
				pins.push_front(pins.pop_at(i))
				break
	for i in pins.size():
		if pins[i].id==marked:
			index = i
		if pins[i].id==bearing.course:
			index = i
			break
	if roster and bearing.hunt.area and index>=0 and pins[index].id==marked and map.area!=bearing.hunt.area:
		dossier = bearing.hunt.area
	for item in pins:
		# Lockers get the same hover/selection affordance without filling
		# narrow corridors with duplicate labels.
		if item.goal and item.goal.kind=="cache" and map.area!=Forge.Ash.ZONE:
			continue
		var width = h.bold.get_string_size(item.title,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+12
		item.box = place(h.CHART,item.point,width,avoid,threats)
		avoid.append(item.box.grow(2))

func pin(entity,p,color):
	var goal = Bearing.interaction(entity)
	return {"id":entity.id,"entity":entity,"world":entity.pos,"goal":goal,"point":p,"title":entity.title,"color":color,"box":Rect2()}

func place(chart,p,width,avoid,threats):
	var best = INF
	var rect = Rect2()
	var size = Vector2(width,23)
	var half = size*.5
	var area = chart.grow(-3)
	var shifts = [Vector2(0,30),Vector2(0,-30),Vector2(half.x+19,0),Vector2(-half.x-19,0),
			Vector2(29,30),Vector2(-29,30),Vector2(29,-30),Vector2(-29,-30),Vector2(0,51),Vector2(0,-51)]
	for x in [half.x+32,-half.x-32]:
		for y in [22,-22,47,-47]:
			shifts.append(Vector2(x,y))
	for shift in shifts:
		var pos = (p+shift-half).clamp(area.position,area.end-size).round()
		var candidate = Rect2(pos,size)
		var cost = candidate.get_center().distance_to(p)
		for block in avoid:
			if candidate.intersects(block):
				cost += 200+candidate.intersection(block).get_area()
		for enemy in threats:
			if candidate.grow(4).has_point(enemy):
				cost += 30
		if cost<best:
			best = cost
			rect = candidate
	return rect

func at(p):
	for i in pins.size():
		if pins[i].box.has_point(p):
			return i
	var nearest = -1
	var radius = 15*15
	for i in pins.size():
		var d = pins[i].point.distance_squared_to(p)
		for light in pins[i].get("lights",[]):
			d = minf(d,light.distance_squared_to(p))
		if d<radius:
			radius = d
			nearest = i
	return nearest

func cycle(h,step):
	if pins.is_empty():
		return
	dossier = 0
	badge_selected = false
	index = posmod((0 if step<0 and index<0 else index)+step,pins.size())
	h.feedback = ""
	h.a.g.sfx("tick")

func plot(h,i):
	var item = pins[i]
	var zone = contact() if i==index else 0
	var step = Bearing.reachable(h.a,item.entity)
	if not step:
		h.note("No route to this destination.")
		return
	if step.id!=item.id and not bearing.lead.active() and not bearing.hunt.area:
		bearing.tracked = item.id
	h.course_to(step.pos,item.goal if step.id==item.id else null)
	bearing.hold_course(h.a,step.id if h.a.run.map.area==Tide.ZONE else item.id)
	if zone and h.panel=="jumps":
		h.selected = zone-1

func preview_course(h,item):
	if preview_id==item.id:
		return
	preview_id = item.id
	preview = Bearing.reachable(h.a,item.entity)
	var run = h.a.run
	if preview and run.map.area==Forge.Ash.ZONE:
		route = Forge.route(run,preview)
	elif preview and run.map.area==Tide.ZONE:
		route = Surface.plot(run,preview)
	else:
		route = run.map.route(run.pos,preview.pos) if preview else []

func trace(h,tint):
	var scale = h.CHART.size/h.a.run.map.bounds.size
	var center = h.CHART.get_center()
	var start = center+h.a.run.pos*scale
	for i in route.size():
		var end = center+route[i]*scale
		var delta = start.direction_to(end)
		var light = preview.id==Surface.NEST and (route[i]==preview.pos or route[i] in preview.trail)
		if start.distance_to(end)>29:
			var p = start+delta*(12 if i==0 or light else 4)
			var q = end-delta*(13 if i==route.size()-1 or light else 4)
			h.draw_dashed_line(p,q,Color(tint,.78),2.2,6)
		if i<route.size()-1 and not light:
			h.draw_circle(end,4,h.INK)
			h.draw_circle(end,2.6,tint)
		start = end

func details(h,item,pinned):
	var zone = contact()
	var color = Bearing.PIN_COLOR if pinned or zone else h.AQUA
	var prefix = "PINNED" if pinned else "NEXT" if index<0 else "COURSE"
	h.caption(166,677,prefix,17,color)
	h.label(248,677,item.title,18,h.ICE,true)
	var info = ""
	if not route:
		info = "No flight path"
	elif h.a.run.map.area==Forge.Ash.ZONE or item.entity.kind=="lift":
		info = ForgeIntel.detail(h.a.run,item.entity)
	elif not zone and not (pinned and bearing.lead.active()) and (h.a.run.map.area==Tide.ZONE or item.entity.kind=="descent"):
		info = CoastIntel.detail(h.a,item.entity,preview,pinned)
	elif preview.id!=item.id and bridge_target():
		info = "Your pin returns to the commander when the bridge opens." if pinned else "Pin the commander to track the key holder first."
	elif preview.id!=item.id:
		info = "Bridge sealed. Defeat "+preview.title+" for the key."
	elif zone:
		if zone==h.a.run.map.area:
			info = Wanted.Rewards.summary(zone)
		else:
			info = ("Tracking " if pinned else "Pin to track ")+Intel.Pursuit.NAMES[zone]+" across sectors."
	elif pinned and bearing.lead.active():
		info = bearing.lead.hint(h.a)
	elif item.entity.get("freight",false):
		var convoy = h.a.run.convoy
		if convoy.disabled==2:
			info = "Stay close to finish boarding." if convoy.distance<=convoy.tether else "Plot a course to board the disabled hauler."
		else:
			info = "Plot a course to follow the hauler. Steer to take control."
	elif item.entity.kind=="lantern":
		info = h.a.lantern.hint(h.a)
	elif item.entity.kind=="stargate":
		info = h.a.run.record.gates.requirement(h.a.gear,item.goal)
		if info=="":
			info = item.goal.duration+"    /    "+item.goal.reward
	elif item.entity.kind=="witness":
		info = "Release the witness" if h.a.run.record.taken.has(h.a.run.map.jailer()) else "Defeat the jailer to release the witness."
	elif item.entity.kind=="service":
		info = "Open this service at Breakwater."
	elif item.entity.kind=="cache":
		info = "Recover cargo and repair your hull."
	elif item.entity.get("elite",false):
		info = Bridge.objective(h.a.run) if item.entity.boss else "Intercept the officer"
	else:
		info = "Plot a course to the entrance."
	if route:
		var distance = Bearing.length_from(h.a.run.pos,route)
		h.right(666,677,Bearing.units(distance),18,color,true)
	var size = 16
	while size>13 and h.font.get_string_size(info,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>511:
		size -= 1
	h.label(166,700,info,size,h.SILVER,false,511)
	h.button(PIN,("Unpin" if pinned else "Pin")+"    "+("[X]" if h.a.controller else "[Q]"),pinned)

func draw(h):
	if pins.is_empty():
		return
	var zone = contact()
	if roster:
		Wanted.strip(h,zone,bearing.hunt.area)
	elif h.a.run.map.area==Forge.Ash.ZONE:
		Forge.header(h,pins[index].entity.get("press",-1) if index>=0 else -1)
	elif h.a.run.map.area==Tide.ZONE:
		Survey.header(h,pins[index].entity.get("tide",-1) if index>=0 else -1)
	var focus = maxi(0,index)
	var target = pins[focus]
	var pinned = bearing.hunt.area==zone if zone else target.id==marked
	var archived = zone and index<0
	if not archived:
		preview_course(h,target)
		trace(h,Bearing.PIN_COLOR if pinned or zone else h.AQUA)
		if (bridge_target() or h.a.run.map.area==Tide.ZONE) and preview and preview.id!=target.id:
			Bridge.key_target(h,preview)
	for i in pins.size():
		var item = pins[i]
		var hot = i==index
		var selected = item.id==marked
		if item.entity.kind=="lantern":
			h.ring(item.point.x,item.point.y,8,h.GREEN,2)
			for axis in [Vector2.RIGHT,Vector2.UP]:
				h.draw_line(item.point-axis*4,item.point+axis*4,h.GREEN,2)
		elif item.entity.kind=="lead":
			h.draw_circle(item.point,3,Bearing.PIN_COLOR)
			for angle in [0,PI]:
				h.draw_arc(item.point,9,angle-.89,angle+.89,12,Bearing.PIN_COLOR,2,true)
		if selected:
			h.ring(item.point.x,item.point.y,15,Bearing.PIN_COLOR,2)
		if hot:
			h.ring(item.point.x,item.point.y,19,h.ICE,1.6)
		if not item.box.has_area():
			continue
		var rect = item.box
		var nearest = item.point.clamp(rect.position,rect.end)
		h.draw_line(item.point.move_toward(nearest,12),nearest,Color(item.color,.68),1.3,true)
		h.draw_rect(rect,item.color if hot else LABEL)
		if selected:
			h.draw_rect(rect.grow(1),Bearing.PIN_COLOR,false,1.6)
		h.middle(rect.get_center().x,rect.position.y+17,item.title,16,h.INK if hot else item.color,true)
	if archived:
		var record = h.a.run.record
		var done = Intel.paid(record,zone)
		h.caption(166,677,"PAID" if done else "AWAY",17,h.GREEN if done else h.SILVER)
		h.label(248,677,Intel.Pursuit.NAMES[zone],18,h.ICE,true)
		h.label(166,700,Intel.next_hint(record,zone) if done else "No signal. Return to this sector.",16,h.SILVER)
		h.button(PIN,"Back    "+("[X]" if h.a.controller else "[Q]"))
	else:
		details(h,target,pinned)
