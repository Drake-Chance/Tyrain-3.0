extends RefCounted

const PORT = 0
const DRIFT = 1
const CINDER = 2
const MERCY = 3
const REACH = 4
const COURT = 5
const NAMES = ["Breakwater","Picket Drift","Cinder Maru","Blue Mercy","Crown Reach","High Court"]
const KINDS = ["FREE PORT","BLOCKADE","FREIGHTER   /   ORE","FREIGHTER   /   MEDICAL","INNER ORBIT","MINISTRY   /   TRANSMITTER"]
const MUSIC = [5,10,12,11,6,13]
const OFFICERS = ["","Lt. Brand","Major Locke","Inspector Gray","Marshal Pell","Colonel Pryce"]
const BOSSES = ["","","Warden Krail","Director Ives","","Chancellor Voss"]
const START = [Vector2.ZERO,Vector2(0,650),Vector2(-1600,0),Vector2(-1600,0),Vector2(-1600,0),Vector2(-1600,0)]
const CELLS = {CINDER:Vector2(-1550,650),MERCY:Vector2(0,-630),COURT:Vector2(-770,650)}
const LOCKS = [Vector2.ZERO,Vector2(0,-330),Vector2(0,-640),Vector2(-800,640),Vector2(540,0),Vector2(800,-640)]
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

func inside():
	return area in [CINDER,MERCY,COURT]

func site(kind,title,p,to=-1):
	sites.append({"kind":kind,"title":title,"pos":p,"to":to,"id":"%d/%s/%d"%[area,kind,sites.size()]})

func build(zone,record):
	state = record
	area = zone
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
		REACH:
			site("gate",NAMES[DRIFT],Vector2(-1730,0),DRIFT)
			site("citadel",NAMES[COURT],Vector2(1570,0),COURT)
			site("cache","Patrol locker",Vector2(690,-700))
			site("cache","Patrol locker",Vector2(-260,710))
		_:
			var retreat = REACH if area==COURT else DRIFT
			site("exit",NAMES[retreat],Vector2(-1820,0),retreat)
			site("cache","Bonded cargo",Vector2(-1650,-680))
			site("cache","Officer's safe",Vector2(780,690))
			site("cache","Flight case",Vector2(1670,-630))
			site("witness","Detention pod",CELLS[area])
			sites.back().id = "%d/witness"%area
	sites = sites.filter(func(s): return not state.taken.has(s.id))
	layout()

func officer():
	return "%d/officer"%area

func boss():
	return "%d/boss"%area

func jailer():
	return "%d/jailer"%area

# Each column has an open spine. Adjacent columns join at one or more
# bulkheads. Room centers and aligned doorways make a navigation graph
# for point-and-click travel. Collision and both maps use these same walls.
func layout():
	walls.clear()
	paths.clear()
	seal = inside() and not state.taken.has(officer())
	if not inside():
		return
	var routes = {
		CINDER:[[0,1],[0,2],[1,2],[1]],
		MERCY:[[0,2],[1,2],[0,1],[1]],
		COURT:[[1,2],[0,1],[0,2],[1]]
	}[area]
	for row in 3:
		for col in 5:
			var id = row*5+col
			var p = Vector2(col-2,row-1)*ROOM
			paths.add_point(id,p)
			if row>0:
				paths.connect_points(id,id-5)
				for dx in [-400,150]:
					walls.append(Rect2(p+Vector2(dx,-342),Vector2(250,44)))
			if col==0:
				continue
			var top = p+Vector2(-424,-320)
			# Alternate the bulkhead openings on successive warrants.
			var side = 2-row if state.cycle%2 else row
			if side in routes[col-1]:
				for dy in [0,458]:
					walls.append(Rect2(top+Vector2(0,dy),Vector2(48,182)))
				if col!=4 or not seal:
					paths.connect_points(id,id-1)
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
	if area==PORT:
		return "Open Waypoints and launch into Picket Drift"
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
