extends SceneTree

# Test world-space routes, not just connectivity in AStar. Doors on the
# chart, flight collision and the graph must describe the exact same ship.
const Map = preload("res://world/rogue_map.gd")
const Gear = preload("res://gear.gd")
const Props = preload("res://world/rogue_environment.gd")
const ORDER = [Map.CINDER,Map.MERCY,Map.COURT]
const REQUIRED = [Vector2(-800,80),Vector2(-1600,625),Vector2(0,35)]
const CASES = 128
var checks = 0
var failures = 0
var stamp = ""
var paths = 0

func check(ok,message):
	checks += 1
	if not ok:
		failures += 1
		if failures<=8:
			push_error(stamp+" / "+message)

func route(map,start,goal,reachable=true):
	var course = map.route(start,goal)
	if not reachable:
		check(course.is_empty(),"Security door "+str(goal))
		return
	check(course.size()>0 and course[-1]==goal,"Route ends at "+str(goal))
	for stop in course:
		check(map.clear_ray(start,stop,21),"Traversable from %s to %s"%[start,stop])
		paths += 1
		start = stop

func edges(map):
	var result = []
	for i in 14:
		for j in [1,5]:
			if i%5==4 or (j==1 and i%5==3) or i+j>13:
				continue
			if map.paths.are_points_connected(i,i+j):
				result.append(Vector2i(i,i+j))
	return result

func natural_discovery(map):
	var start = Map.START[map.area]
	var gate = REQUIRED[ORDER.find(map.area)]
	for goal in [Map.LOCKS[map.area],Vector2(800,0)]:
		for corner in map.route(start,goal):
			var nearest = Geometry2D.get_closest_point_to_segment(gate,start,corner)
			if nearest.distance_to(gate)<360 and map.clear_ray(nearest,gate):
				return true
			start = corner
	return false

func run_case(map,state,cycle,area):
	state.cycle = cycle
	state.taken.clear()
	map.build(area,state)
	stamp = "%s warrant %d"%[Map.NAMES[area],cycle+1]
	var layout = edges(map)
	if cycle:
		check(layout.size() in [12,13],"One or two alternate roads")
	check(map.seal and map.walls.has(Map.DOOR),"Bridge sealed")
	check(natural_discovery(map),"Follow the case past a playable gate")
	var start = Map.START[area]
	for site in state.gates.catalog():
		if site.area!=area:
			continue
		check(map.passable(site.pos,Map.RADIUS),"Gate clearance "+site.title)
		route(map,start,site.pos,site.route!="gauntlet")
	for fixture in Props.build(area,{}):
		route(map,start,fixture.pos)
	for site in map.sites:
		route(map,start,site.pos,site.pos.x<1200)
	for i in 15:
		route(map,start,map.paths.get_point_position(i),i%5!=4)
	route(map,start,Map.LOCKS[area])
	if area==Map.MERCY:
		check(map.clear_ray(Vector2(800,147),Vector2(800,330),45),"Shuttle clearance")
	state.taken[map.officer()] = true
	map.layout()
	check(not map.seal and not map.walls.has(Map.DOOR),"Officer opens the door")
	check(edges(map)==layout,"No bulkheads shift on unlocking")
	for i in 15:
		var p = map.paths.get_point_position(i)
		route(map,Map.LOCKS[area],p)
		route(map,p,Vector2(1600,0))
	var restored = Map.new()
	var reloaded = state.decode(state.encode())
	restored.build(area,reloaded)
	check(restored.walls==map.walls and edges(restored)==layout,"Reload keeps doors")
	return layout

func _initialize():
	var map = Map.new()
	var gear = Gear.new()
	seed(436)
	var expected = randi()
	seed(436)
	for area in ORDER:
		var distinct = {}
		var last = []
		var min_diff = 17
		var total = 0
		for cycle in CASES:
			var layout = run_case(map,gear.arcade,cycle,area)
			var difference = layout.filter(func(e):return not last.has(e)).size()+last.filter(func(e):return not layout.has(e)).size()
			check(difference>0,"Successive layouts differ")
			if last:
				min_diff = mini(min_diff,difference)
				total += difference
			distinct[str(layout)] = true
			last = layout
		check(distinct.size()>=24,"Layout variety")
		print(Map.NAMES[area]," / ",distinct.size()," plans / ",min_diff," to ",snappedf(total/float(CASES-1),.1)," (minimum to mean) doors changed")
		run_case(map,gear.arcade,99999,area)
	check(randi()==expected,"Plotting a map does not consume loot or combat rolls")
	print("%d of %d deck checks passed, %d route segments"%[checks-failures,checks,paths])
	quit(1 if failures else 0)
