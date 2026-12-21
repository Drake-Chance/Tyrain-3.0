extends RefCounted

# The case file is a view of the current warrant. Boarding a sector reveals
# its squadron. The ordinary combat record is the only proof of a kill.
const Sector = preload("res://world/rogue_map.gd")
const Pursuit = preload("res://world/pursuit.gd")
const Lead = preload("res://world/gate_lead.gd")
const AREAS = [Sector.DRIFT,Sector.CINDER,Sector.MERCY,Sector.REACH,Sector.COURT]

# Like a gate lead, a chosen bounty can outlive a map rebuild. Keep no
# enemy or scene references when the pilot departs through a docking collar.
var area = 0
var _cycle = -1

static func paid(record,zone):
	return zone in AREAS and record.taken.has(Pursuit.id(zone))

static func known(record,zone):
	return zone in AREAS and (record.seen(zone) or paid(record,zone))

static func count(record):
	var n = 0
	for zone in AREAS:
		n += int(paid(record,zone))
	return n

static func next_hint(record,zone):
	for offset in AREAS.size()-1:
		var next = AREAS[(zone+offset)%AREAS.size()]
		if known(record,next) and not paid(record,next):
			return "Next signal    /    "+Pursuit.NAMES[next]+" in "+Sector.NAMES[next]
	if count(record)==AREAS.size():
		return "All five Ministry aces defeated on this warrant."
	return "Visit another sector to intercept more Ministry signals."

static func roster(a):
	# Leave the first jump focused on the Rift and the derelicts. The
	# local contact remains inspectable on the chart from the start.
	var record = a.run.record
	for zone in AREAS:
		if zone!=Sector.DRIFT and known(record,zone):
			return true
	return paid(record,Sector.DRIFT)

static func towards(a,zone):
	var record = a.run.record
	if not known(record,zone) or paid(record,zone) or not record.unlocked(zone):
		return null
	var map = a.run.map
	if map.area==zone:
		var key = Pursuit.id(zone)
		for enemy in a.run.enemies:
			if enemy.id==key and enemy.hp>0:
				return enemy
		return null
	return Lead.passage(map,zone)

static func approach(run,key):
	# Stop inside the patrol's engagement radius instead of steering through
	# a moving ship. Trim only the chosen path, never the player's steering.
	if key!=Pursuit.id(run.map.area):
		return
	var pilot = run.pursuit.leader
	if not pilot or run.path.back()!=pilot.pos:
		return # An intervening bridge officer is still the actual destination.
	var center = pilot.home if pilot.dormant else pilot.pos
	var range_limit = Pursuit.HOLD_RANGE if run.map.inside() else Pursuit.RANGE
	var start = run.pos
	for i in run.path.size():
		var end = run.path[i]
		if start.distance_to(center)<=range_limit and run.map.clear_ray(start,pilot.pos):
			run.path.resize(i)
			return
		var t = Geometry2D.segment_intersects_circle(start,end,center,range_limit-10)
		if t>=0:
			var stop = start.lerp(end,t)
			if run.map.clear_ray(stop,pilot.pos):
				run.path.resize(i+1)
				run.path[i] = stop
				return
		start = end

func clear():
	area = 0
	_cycle = -1

func start(a,zone):
	if not towards(a,zone):
		return false
	area = zone
	_cycle = a.run.record.cycle
	return true

func target(a):
	if not area:
		return null
	var next = towards(a,area) if _cycle==a.run.record.cycle else null
	if not next:
		clear()
	return next

func waypoint(a):
	return area if target(a) else -1

func hint(a):
	if not target(a):
		return ""
	return "Track "+Pursuit.NAMES[area]+"    /    "+Sector.NAMES[area]
