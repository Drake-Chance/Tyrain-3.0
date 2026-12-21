extends RefCounted

const Tide = preload("res://world/tide.gd")
const NEST = "6/nest"
# Open water between emplacements. In particular, either lift is a valid
# first stop. A straight line from the west would always wake the Intake.
const PASSES = [
	Vector2(-2750,0),Vector2(-2120,-1140),Vector2(-1680,1140),
	Vector2(-820,-1320),Vector2(-810,1360),Vector2(-360,0),Vector2(330,20),
	Vector2(1330,0),Vector2(1560,-875),Vector2(1550,920),Vector2(2580,0)]
const OUTER = [Vector2(3530,-1140),Vector2(3530,1140),Vector2(250,-1695),Vector2(360,1695),Vector2(-560,-620)]

static func signal_at(a):
	var p = a.brine.target(a)
	if p==null:
		return null
	var n = a.brine.count(a.run.record)
	var name = "Molt nest" if n==2 else "Bio-light   %d / 3"%(n+1)
	return {"id":NEST,"kind":"brine","title":name,"pos":p,"to":-1,"trail":a.brine.LIGHTS.slice(n+1)}

static func pump(run,previous=""):
	var best = INF
	var found
	for e in run.enemies:
		if e.get("tide",-1) not in [0,1,2] or e.hp<=0:
			continue
		if e.engaged:
			return e
		var distance = run.pos.distance_to(e.pos)
		# Keep a steady recommendation in the channel between the lifts.
		if e.id==previous:
			distance -= 150
		if distance<best:
			best = distance
			found = e
	return found

static func objective(a,previous=""):
	var run = a.run
	if run.tide.active:
		return run.tide.target
	if a.brine.count(run.record) in [1,2]:
		return signal_at(a)
	if Tide.won(run.record):
		for s in run.map.sites:
			if s.kind=="gate":
				return s
	if Tide.open(run.record):
		for e in run.enemies:
			if e.get("tide",-1)==3:
				return e
	return pump(run,previous)

static func clear_segment(start,end,avoid):
	for circle in avoid:
		var near = Geometry2D.get_closest_point_to_segment(circle[0],start,end)
		if near.distance_squared_to(circle[0])<circle[1]:
			return false
	return true

static func route(run,target,origin=null):
	# First try the sheltered channels. Near a cape, use the outer coast
	# and a smaller margin. A pilot caught in overlapping firing arcs may
	# have to cross one of those arcs to leave the engagement.
	var start = run.pos if origin==null else origin
	var sheltered = chart_path(run,start,target,0)
	if sheltered:
		# A closed channel between two turrets can otherwise send the
		# pilot around the entire island for a nearby supply locker.
		var length = path_length(start,sheltered)
		var direct = start.distance_to(target.pos)
		if length<maxf(direct*1.25,direct+1000):
			return sheltered
	var outer = chart_path(run,start,target,1)
	if sheltered:
		return outer if outer and path_length(start,outer)<path_length(start,sheltered) else sheltered
	if outer:
		return outer
	var escape = chart_path(run,start,target,2)
	return escape if escape else [target.pos]

static func path_length(start,steps):
	var length = 0.0
	for p in steps:
		length += start.distance_to(p)
		start = p
	return length

static func chart_path(run,start,target,attempt):
	var end = target.pos
	var avoid = []
	for e in run.enemies:
		var station = e.get("tide",-1)
		# A nursery flight also skirts the patrols still on radar.
		if station<0 and (target.id!=NEST or e.dormant):
			continue
		if e.hp<=0 or (station>=4 and e.dormant):
			continue
		if e.id==target.id or e.pos.distance_squared_to(end)<360*360:
			continue
		# When already inside turret range, allow a route out without
		# first cutting across the gun. These are detours, not walls.
		var initial = e.pos.distance_to(start)
		var activation = 565.0 if station==4 else 640.0
		if attempt==2 and initial<activation:
			continue
		var margin = 800 if attempt==0 else 580 if station==4 else 660
		if station==3 and e.dormant:
			margin = 180
		var radius = minf(margin,minf(initial,e.pos.distance_to(end))-2)
		# A tangent course starting within two pixels of the boundary
		# must still stay outside the weapon's actual activation radius.
		if margin>activation and initial>activation:
			radius = maxf(radius,minf(activation+.001,initial))
		if radius>0:
			avoid.append([e.pos,radius*radius])
	if clear_segment(start,end,avoid):
		return [end]
	var graph = AStar2D.new()
	var points = [start,end]+PASSES
	if attempt>0:
		points.append_array(OUTER)
	for i in points.size():
		graph.add_point(i,points[i])
		for j in i:
			if clear_segment(points[j],points[i],avoid):
				graph.connect_points(i,j)
	var path = graph.get_point_path(0,1)
	return Array(path.slice(1)) if path.size()>1 else []

static func plot(run,target):
	# Only an explicit plot commits to a chain. Each light is still a
	# physical checkpoint, collected by the normal free-flight update.
	var steps = route(run,target)
	if target.id==NEST:
		for p in target.trail:
			steps.append_array(route(run,{"id":NEST,"pos":p},steps.back()))
	return steps

static func approach(run,target):
	var steps = plot(run,target)
	var station = target.get("tide",-1)
	if station<0:
		return steps
	# A course brings the pilot within Pulse range, not over the emitter.
	var range_limit = 240 if station==3 else 210
	var start = run.pos
	for i in steps.size():
		if start.distance_to(target.pos)<=range_limit:
			return steps.slice(0,i)
		var t = Geometry2D.segment_intersects_circle(start,steps[i],target.pos,range_limit)
		if t>=0:
			steps[i] = start.lerp(steps[i],t)
			return steps.slice(0,i+1)
		start = steps[i]
	return steps
