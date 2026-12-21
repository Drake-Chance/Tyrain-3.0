extends RefCounted

# A lead follows one chosen lock across the sector boundaries. Only IDs
# survive travel. A normal local pin still identifies a single chart entry.
const Sector = preload("res://world/rogue_map.gd")
const Story = preload("res://world/campaign.gd")
const Frontier = preload("res://world/frontier.gd")
var id = ""
var _branch = -1
var _cycle = -1

func active():
	return id!=""

func clear():
	id = ""
	_branch = -1
	_cycle = -1

func start(a,site):
	var state = a.run.record
	var gates = state.gates
	if site is not Dictionary or not gates.known(site.get("id","")):
		return false
	var goal = gates.get_site(site.id)
	if gates.requirement(a.gear,goal)=="":
		return false
	id = goal.id
	_cycle = state.cycle
	# Either branch opens the Boneyard. Favor a gate the pilot has sighted.
	_branch = 2 if gates.known(Frontier.record(2)) and not gates.known(Frontier.record(1)) else 1
	return true

func arrived(a,site):
	if active() and site.id==id and a.run.record.gates.requirement(a.gear,site)=="":
		clear()

func destination(a):
	if not active():
		return null
	var state = a.run.record
	var gates = state.gates
	if _cycle!=state.cycle or not gates.known(id):
		clear()
		return null
	var goal = gates.get_site(id)
	var i = goal.index
	match goal.route:
		"story":
			var next = Story.unlocked(a.gear)
			if next<i:
				return gates.get_site("story-"+str(next))
		"frontier":
			if not Frontier.unlocked(a.gear,i):
				if not Frontier.won(a.gear,0):
					return gates.get_site(Frontier.record(0))
				# Entering the other freighter is also a valid choice.
				if a.run.map.area in [Sector.CINDER,Sector.MERCY]:
					_branch = 1 if a.run.map.area==Sector.CINDER else 2
				return gates.get_site(Frontier.record(_branch))
		"secret","vault":
			if not a.gear.maps[i]:
				return gates.get_site(str(i))
			if goal.route=="vault" and not a.gear.vaults[i]:
				return gates.get_site("secret-"+str(i))
	return goal

func hint(a):
	var next = destination(a)
	if not next:
		return ""
	# Unvisited freighters have no direct waypoint at Breakwater.
	if a.run.map.area==Sector.PORT and next.area in [Sector.CINDER,Sector.MERCY] and not a.run.record.seen(next.area):
		return "Board "+Sector.NAMES[next.area]+" from Picket Drift to reach "+next.title
	if next.id==id:
		return "Return to "+next.title+"    /    "+next.location
	match next.route:
		"sector": return "Break the gold dish in "+next.title
		"secret": return next.title+"    /    Hit all six, then fly through the ring"
	return "Clear "+next.title+"    /    "+next.location

func waypoint(a):
	var next = destination(a)
	if not next:
		return -1
	var state = a.run.record
	return next.area if state.seen(next.area) and state.unlocked(next.area) else Sector.DRIFT

func target(a):
	var next = destination(a)
	if not next:
		return null
	var map = a.run.map
	if map.area==next.area:
		for marker in map.sites:
			if marker.id==next.id:
				return marker
		# A bearing can point to a signal, but the ship still has to reach
		# line of sight to chart it. The course itself cannot open the gate.
		return {"kind":"lead","id":"gate-lead","title":"Gate signal","pos":next.pos,"to":-1}
	return passage(map,next.area)

# Gate leads and wanted pilots use the same physical exits. At Breakwater
# they both start at the waypoint terminal, never at a remote coordinate.
static func passage(map,area):
	var hop = Sector.DRIFT
	match map.area:
		Sector.PORT: hop = Sector.SERVICES.find("Waypoints")
		Sector.DRIFT: hop = Sector.REACH if area==Sector.COURT else area
		Sector.REACH: hop = Sector.COURT if area==Sector.COURT else Sector.DRIFT
		Sector.COURT: hop = Sector.REACH
	for marker in map.sites:
		if marker.to==hop:
			return marker
	return null
