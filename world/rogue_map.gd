extends RefCounted

const PORT = 0
const DRIFT = 1
const CINDER = 2
const MERCY = 3
const REACH = 4
const COURT = 5
const Tide = preload("res://world/tide.gd")
const SALT = Tide.ZONE
const Ash = preload("res://world/ash.gd")
const ASH = Ash.ZONE
const NAMES = ["Breakwater","Picket Drift","Cinder Maru","Blue Mercy","Crown Reach","High Court","Saltglass","Black Foundry"]
const KINDS = ["FREE PORT","BLOCKADE","FREIGHTER   /   ORE","FREIGHTER   /   MEDICAL","INNER ORBIT","MINISTRY   /   TRANSMITTER","COAST   /   TIDEWORKS","LOWER DECK"]
const MUSIC = [5,10,12,11,6,13,7,12]
const OFFICERS = ["","Lt. Brand","Major Locke","Inspector Gray","Marshal Pell","Colonel Pryce","Pump crew"]
const BOSSES = ["","","Warden Krail","Director Ives","","Chancellor Voss","Dredge Nine"]
const START = [Vector2.ZERO,Vector2(0,650),Vector2(-1600,0),Vector2(-1600,0),Vector2(-1600,0),Vector2(-1600,0),Tide.START,Ash.START]
const CELLS = {CINDER:Vector2(-1550,650),MERCY:Vector2(0,-630),COURT:Vector2(-770,650)}
const LOCKS = [Vector2.ZERO,Vector2(0,-330),Vector2(0,-640),Vector2(-800,640),Vector2(540,0),Vector2(800,-640),Tide.SITES[0]]
const LIMIT = Rect2(-2000,-960,4000,1920)
const DOOR = Rect2(1176,-138,48,276)
const ROOM = Vector2(800,640)
const SERVICES = ["Stash","Outfitter","Gamble","Mercenaries","Waypoints","Case file"]
const BERTH = [Vector2(-340,-150),Vector2(340,-150),Vector2(340,150),Vector2(-340,150),Vector2(0,-263),Vector2(0,263)]
const RADIUS = 125
var area = PORT
var bounds = LIMIT
var sites = []
var walls = []
var seal = false
var state
var paths = AStar2D.new()
var descent = false
var lift = false

func inside():
	return area in [CINDER,MERCY,COURT]

func site(kind,title,p,to=-1):
	sites.append({"kind":kind,"title":title,"pos":p,"to":to,"id":"%d/%s/%d"%[area,kind,sites.size()]})

func check_descent():
	if area!=DRIFT or descent or not Tide.available(state):
		return false
	descent = true
	site("descent",NAMES[SALT],Tide.DESCENT,SALT)
	sites.back().id = "1/descent"
	return true

func check_lift():
	if area!=CINDER or lift or not Ash.available(state):
		return false
	lift = true
	site("lift",NAMES[ASH],Ash.LIFT,ASH)
	sites.back().id = Ash.LIFT_ID
	return true

func build(zone,record):
	state = record
	area = zone
	descent = false
	lift = false
	sites.clear()
	bounds = Rect2(-540,-325,1080,650) if area==PORT else LIMIT
	match area:
		PORT:
			for i in SERVICES.size():
				site("service",SERVICES[i],BERTH[i],i)
		DRIFT:
			site("gate",NAMES[PORT],Vector2(0,820),PORT)
			site("wreck",NAMES[CINDER],Vector2(-1500,-485),CINDER)
			site("wreck",NAMES[MERCY],Vector2(1500,-485),MERCY)
			site("gate",NAMES[REACH],Vector2(0,-740),REACH)
			site("cache","Seized freight",Vector2(1650,600))
			site("cache","Seized freight",Vector2(-1650,600))
			check_descent()
		SALT:
			bounds = Tide.BOUNDS
			site("gate",NAMES[DRIFT],Tide.EXIT,DRIFT)
			for i in Tide.CACHES.size():
				site("cache",["Dock locker","Floodgate stores","Spare parts"][i],Tide.CACHES[i])
		REACH:
			site("gate",NAMES[DRIFT],Vector2(-1730,0),DRIFT)
			site("citadel",NAMES[COURT],Vector2(1570,0),COURT)
			site("cache","Patrol locker",Vector2(690,-700))
			site("cache","Patrol locker",Vector2(-260,710))
		ASH:
			site("exit",NAMES[CINDER],Ash.EXIT,CINDER)
			sites.back().id = "7/exit"
			for i in Ash.CACHE.size():
				site("cache","North locker" if not i else "South locker",Ash.CACHE[i])
		_:
			var retreat = REACH if area==COURT else DRIFT
			site("exit",NAMES[retreat],Vector2(-1820,0),retreat)
			site("cache","Bonded cargo",Vector2(-1650,-680))
			site("cache","Officer's safe",Vector2(780,690))
			site("cache","Flight case",Vector2(1670,-630))
			site("witness","Detention pod",CELLS[area])
			sites.back().id = "%d/witness"%area
			check_lift()
	sites = sites.filter(func(s): return not state.taken.has(s.id))
	layout()

func officer():
	return "%d/officer"%area

func boss():
	return "%d/boss"%area

func jailer():
	return "%d/jailer"%area

# The two digit room labels follow the nav graph
#    0   1   2   3  |  4
#    5   6   7   8  |  9   ← bridge
#   10  11  12  13  | 14
# Never change the original chart or move the sealed bridge. Subsequent
# warrants close a mix of hatches around a different pair of side loops.
func refit_deck():
	var required = []
	var omit = []
	var odd = state.cycle%2==1
	match area:
		CINDER:
			# Pass the western gate. Alternate a north or south detour.
			required = [Vector2i(5,6)]
			omit = [Vector2i(0,5),Vector2i(5,10)] if odd else [Vector2i(0,1),Vector2i(10,11)]
		MERCY:
			# The first ward is by the southwest gate. Keep the ambulance
			# passage clear even if its neighbors are closed.
			required = [Vector2i(5,10),Vector2i(10,11),Vector2i(8,13)]
			omit = [Vector2i(5,6)] if odd else [Vector2i(6,11)]
			required.append(Vector2i(6,11) if odd else Vector2i(5,6))
		COURT:
			# Reach the atrium by the center, north or south aisle.
			# The final approach to Pryce alternates between the east airlock
			# and the upper corridor. Preserve direct access to the bridge.
			required = [Vector2i(3,8)]
			match state.cycle%4:
				1:
					required.append_array([Vector2i(5,6),Vector2i(6,7),Vector2i(7,8)])
					omit = [Vector2i(0,5),Vector2i(1,6)]
				2:
					required.append_array([Vector2i(0,5),Vector2i(0,1),Vector2i(1,6),Vector2i(6,7),Vector2i(2,7),Vector2i(2,3)])
					omit = [Vector2i(5,6),Vector2i(5,10),Vector2i(1,2),Vector2i(7,8)]
				3:
					required.append_array([Vector2i(5,10),Vector2i(10,11),Vector2i(11,12),Vector2i(7,12),Vector2i(7,8)])
					omit = [Vector2i(0,5),Vector2i(5,6),Vector2i(6,11),Vector2i(12,13)]
				_:
					required.append_array([Vector2i(5,6),Vector2i(6,7),Vector2i(2,7),Vector2i(2,3)])
					omit = [Vector2i(1,2),Vector2i(7,8)]
	var pool = []
	for i in 14:
		if i%5==4:
			continue
		for step in [1,5]:
			if (i%5==3 and step==1) or i+step>13:
				continue
			var link = Vector2i(i,i+step)
			if link in omit:
				continue
			paths.connect_points(link.x,link.y)
			if link not in required:
				pool.append(link)
	# Shuffle without disturbing combat rolls. Only remove a link if its
	# ends still have a route between them. Keep one or two optional loops.
	var rng = RandomNumberGenerator.new()
	rng.seed = state.cycle*7919+area*109
	var cut = 0
	var count = 4+int(rng.randi()%2)-omit.size()
	while pool and cut<count:
		var link = pool.pop_at(rng.randi_range(0,pool.size()-1))
		paths.disconnect_points(link.x,link.y)
		if paths.get_id_path(link.x,link.y).is_empty():
			paths.connect_points(link.x,link.y)
		else:
			cut += 1

# Collision, route planning and both maps all use these same bulkheads.
func layout():
	walls.clear()
	paths.clear()
	seal = inside() and not state.taken.has(officer())
	if area==ASH:
		Ash.layout(self)
		return
	if not inside():
		return
	var routes = {
		CINDER:[[0,1],[0,2],[1,2],[1]],
		MERCY:[[0,2],[1,2],[0,1],[1]],
		COURT:[[1,2],[0,1],[0,2],[1]]
	}[area]
	for id in 15:
		paths.add_point(id,Vector2(id%5-2,id/5-1)*ROOM)
	if state.cycle>0:
		refit_deck()
	for row in 3:
		for col in 5:
			var id = row*5+col
			var p = paths.get_point_position(id)
			if row>0:
				if state.cycle==0 or col==4:
					paths.connect_points(id,id-5)
				if paths.are_points_connected(id,id-5):
					for dx in [-400,150]:
						walls.append(Rect2(p+Vector2(dx,-342),Vector2(250,44)))
				else:
					walls.append(Rect2(p+Vector2(-400,-342),Vector2(800,44)))
			if col==0:
				continue
			var top = p+Vector2(-424,-320)
			if (state.cycle==0 and row in routes[col-1]) or (col==4 and row==1):
				if col!=4 or not seal:
					paths.connect_points(id,id-1)
			if paths.are_points_connected(id,id-1) or (col==4 and row==1):
				for dy in [0,458]:
					walls.append(Rect2(top+Vector2(0,dy),Vector2(48,182)))
			else:
				walls.append(Rect2(top,Vector2(48,640)))
	if seal:
		walls.append(DOOR)

func room(p):
	var cell = (p-LIMIT.position)/ROOM
	return clampi(floori(cell.y),0,2)*5+clampi(floori(cell.x),0,4)

func passable(p,r=0):
	if not bounds.grow(-r).has_point(p):
		return false
	for wall in walls:
		if wall.grow(r).has_point(p):
			return false
	return true

func slide(p,v,r):
	for step in [Vector2(v.x,0),Vector2(0,v.y)]:
		if passable(p+step,r):
			p += step
	return p

func clear_ray(a,b,r=0):
	# Test the two deck axes and the normal of the shot against each rectangle.
	var center = (a+b)*.5
	var half = (b-a).abs()*.5
	var normal = (b-a).orthogonal()
	for wall in walls:
		var delta = center-wall.get_center()
		var ext = wall.size*.5+Vector2.ONE*r
		if absf(delta.x)>ext.x+half.x or absf(delta.y)>ext.y+half.y:
			continue
		if absf(delta.dot(normal))<=ext.dot(normal.abs()):
			return false
	return true

func route(a,b):
	if not passable(b,21):
		return []
	if clear_ray(a,b,21):
		return [b]
	var nodes = paths.get_point_path(room(a),room(b))
	if nodes.is_empty():
		return []
	var results = []
	var anchor = a
	for i in range(1,nodes.size()):
		if not clear_ray(anchor,nodes[i],21):
			results.append(nodes[i-1])
			anchor = nodes[i-1]
	if not clear_ray(anchor,b,21):
		results.append(nodes[-1])
	results.append(b)
	return results

func closest(p):
	var found
	var best = RADIUS
	for s in sites:
		var dist = p.distance_to(s.pos)
		if dist<=best and clear_ray(p,s.pos):
			found = s
			best = dist
	return found

func patrols():
	if area in [SALT,ASH]:
		return []
	if area==DRIFT:
		return [Vector2(-700,490),Vector2(750,450),Vector2(-1200,-280),Vector2(1210,-300),
			Vector2(-1450,550),Vector2(1480,600),Vector2(0,-650)]
	if area==REACH:
		return [Vector2(-950,0),Vector2(-550,590),Vector2(0,-560),Vector2(700,-580),
			Vector2(800,590),Vector2(1410,0)]
	var centers = []
	for id in 15:
		var p = paths.get_point_position(id)
		if id not in [5,9] and p!=LOCKS[area]:
			centers.append(p)
	return centers

func objective():
	if area==ASH:
		if Ash.won(state):
			return "Recorder secured    /    Return to the west lift"
		for i in 2:
			if state.taken.has(Ash.id(i)):
				return "Destroy %s in the casting bay"%Ash.PAIR[1-i]
		return "Find Hammer and Anvil in the casting bay"
	if area==SALT:
		if Tide.won(state):
			return "Dredge sunk    /    Return west to Picket Drift"
		if Tide.open(state):
			return "Sink Dredge Nine in the eastern basin"
		return "Cut power to the dredge    /    Pumps   %d of 2"%Tide.count(state)
	if area==PORT:
		return "Open Waypoints and launch into Picket Drift"
	if state.evidence(2):
		return "Broadcast sent    /    Return south to Breakwater" if area==DRIFT else "Broadcast sent    /    Return through the west exit"
	if area==DRIFT:
		if state.unlocked(REACH):
			return "Take the north gate to Crown Reach"
		if not state.evidence(0) and not state.evidence(1):
			return "Board either freighter and recover its log"
		return "Board "+NAMES[MERCY if state.evidence(0) else CINDER]
	if area==REACH:
		return "Board High Court" if state.unlocked(COURT) else "Defeat Marshal Pell to breach High Court"
	if seal:
		return "Defeat "+OFFICERS[area]+" for the bridge key"
	if not state.taken.has(boss()):
		return "Breach the east bridge and defeat "+BOSSES[area]
	return "Log secured    /    Return to port or take the west exit"
