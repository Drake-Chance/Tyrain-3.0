extends SceneTree

const Game = preload("res://main.gd")
const Gear = preload("res://gear.gd")
const Sector = preload("res://world/rogue_map.gd")
const Record = preload("res://world/rogue.gd")
var game
var mode
var run
var panel
var checks = 0
var failures = 0
var path = ""

func _initialize():
	test.call_deferred()

func check(ok,description):
	checks += 1
	if not ok:
		failures += 1
		push_error(description)

func press(key,down=true):
	var event = InputEventKey.new()
	event.keycode = key
	event.pressed = down
	game._input(event)

func click(p):
	var event = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = p
	event.pressed = true
	game._input(event)

func tick(n):
	for i in n:
		game._physics_process(1.0/60)

func boot():
	game = Game.new()
	game.save_path = path
	root.add_child(game)
	game.set_physics_process(false)
	mode = game.arcade
	panel = mode.hud
	run = mode.run

func tests_market():
	var gear = Gear.new()
	gear.initial()
	var state = gear.arcade
	check(state.purchase(gear,0,false)==-1,"Cannot buy before payment")
	check(not state.hire(gear,1),"Cannot hire without money")
	state.enter(gear)
	state.enter(gear)
	check(gear.scrap==Record.OPENING,"One advance per profile")
	gear.scrap = 12000
	for slot in 10:
		var stock = state.stock(gear,slot)
		var balance = gear.scrap
		var item = gear.at(state.purchase(gear,slot,false))
		check(item==stock and balance-gear.scrap==Record.PRICE[slot],"Exact stock and price for mount %d"%slot)
		balance = gear.scrap
		item = gear.at(state.purchase(gear,slot,true))
		check(item.slot==slot and balance-gear.scrap==Record.BET,"Gambling guarantees slot %d"%slot)
	while gear.free_slot()>=0:
		gear.collect(gear.roll())
	var before = gear.scrap
	check(state.purchase(gear,1,false)<0 and state.purchase(gear,2,true)<0 and before==gear.scrap,"No charge on full bays")
	check(state.purchase(gear,-1,true)<0 and state.purchase(gear,10,false)<0,"No invalid slots")
	check(Record.decode({"escort":3})==null and Record.decode({"escort":1,"fallen":2})==null,"Reject impossible rosters")
	check(gear.save_game(path),"Write candidate for v7 migration")
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	data.erase("arcade")
	var f = FileAccess.open(path,FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	var older = Gear.new()
	check(older.restore(path) and older.cargo==gear.cargo and older.reserve==gear.reserve and not older.arcade.started,"Pre-Arcade v7 still loads")
	DirAccess.remove_absolute(path)

func geometry():
	for case_id in 2:
		for area in [2,3,5]:
			var map = Sector.new()
			var state = Record.new()
			state.cycle = case_id
			map.build(area,state)
			var start = Sector.START[area]
			var bridge = Vector2(1600,0)
			check(not map.clear_ray(Vector2(1090,0),bridge),"Beam cannot cross sealed bridge")
			check(not map.route(start,Sector.LOCKS[area]).is_empty(),"Officer reachable before key")
			check(not map.route(start,Sector.CELLS[area]).is_empty(),"Jailer reachable before key")
			check(map.route(start,bridge).is_empty(),"Locked gate blocks routing")
			check(map.slide(Vector2(1150,0),Vector2(22,0),20)==Vector2(1150,0),"Sliding respects radius")
			state.taken[map.officer()] = true
			map.layout()
			check(map.clear_ray(Vector2(1090,0),bridge),"Key opens bridge")
			for i in 15:
				var dest = map.paths.get_point_position(i)
				var route = map.route(start,dest)
				var last = start
				var clear = true
				for step in route:
					clear = clear and map.clear_ray(last,step,20)
					last = step
				check(clear and last==dest,"Route through hatch %d on deck %d"%[i,area])

func interface_and_crew():
	boot()
	var gear = game.gear
	click(game.front.title_rect(0).get_center())
	check(mode.visible and not game.front.visible and panel.panel=="intro" and not game.browsing_gear(),"Clickable Arcade entry isolates hangar")
	press(KEY_ESCAPE)
	check(not mode.visible and game.front.visible and gear.scrap==0,"Declining the mission pays nothing")
	press(KEY_F3)
	press(KEY_ENTER)
	check(gear.scrap==160 and panel.panel=="" and run.enemies.is_empty(),"Start in safe port")
	click(mode.CENTER+Vector2(340,-150))
	click(panel.GO.get_center())
	check(gear.scrap==85 and gear.cargo[1]==gear.arcade.stock(gear,0),"Click outfitter to purchase")
	press(KEY_ESCAPE)
	press(KEY_4)
	press(KEY_ENTER)
	check(gear.scrap==15 and gear.arcade.enlisted() and run.wing_hp==160,"Hire Rook")
	press(KEY_ENTER)
	check(not gear.arcade.enlisted() and gear.arcade.berthed and gear.scrap==15,"Leave merc safely at port")
	press(KEY_ENTER)
	press(KEY_ESCAPE)
	press(KEY_1)
	check(panel.selected==1 and is_same(panel.finds[1],gear.cargo[1]),"Uninspected purchase is highlighted")
	var ship = game.ship_ui
	click(ship.parts.cell(0).get_center())
	gear.builds.assign(gear,0)
	var gun = gear.equipped[0]
	var spare = gear.cargo[0]
	gear.add_xp(spare,81)
	press(KEY_ENTER)
	click(ship.parts.cell(0).get_center())
	press(KEY_T)
	check(is_same(gear.reserve[0],gun) and is_same(gear.equipped[0],spare) and spare.level==2,"Transfer preserves identity and XP")
	press(KEY_X)
	press(KEY_X)
	check(is_same(gear.reserve[0],gun) and gear.builds.holds(gun),"Saved part cannot be sold")
	click(ship.parts.cell(1).get_center())
	press(KEY_X)
	check(gear.cargo[1]!=null and gear.scrap==15,"Sale requires confirmation")
	press(KEY_X)
	check(gear.cargo[1]==null and gear.scrap==39,"Confirmed sale credits once")
	press(KEY_ESCAPE)
	press(KEY_5)
	press(KEY_DOWN)
	press(KEY_ENTER)
	check(panel.panel=="jumps" and run.map.area==0,"Cannot warp to unvisited freighter")
	press(KEY_UP)
	press(KEY_ENTER)
	check(run.map.area==1 and run.record.seen(1) and run.wing_hp==160,"Launch with merc")
	var origin = run.pos
	press(KEY_W)
	press(KEY_A)
	tick(15)
	press(KEY_W,false)
	press(KEY_A,false)
	check(run.pos.x<origin.x and run.pos.y<origin.y,"Northwest flight")
	press(KEY_DOWN)
	press(KEY_RIGHT)
	tick(15)
	press(KEY_DOWN,false)
	press(KEY_RIGHT,false)
	check(run.pos.distance_to(origin)<1,"Reverse flight")
	press(KEY_TAB)
	var snapshot = run.pos
	tick(120)
	check(panel.panel=="map" and run.pos==snapshot,"Map pauses combat")
	click(panel.CHART.get_center())
	check(panel.panel=="" and run.path==[Vector2.ZERO],"Plot a course on the expanded map")
	click(mode.CENTER+Vector2(173,-72))
	tick(38)
	check(run.pos.x>origin.x+153 and run.pos.y<origin.y-52,"Click-to-fly with camera tracking")
	game.pause_on_blur()
	check(panel.panel=="pause","Focus loss pauses Arcade")
	press(KEY_ENTER)
	var beacon = run.pos
	press(KEY_T)
	tick(83)
	check(run.map.area==0 and mode.anchor.pos.distance_to(beacon)<1,"Recall places return beacon")
	press(KEY_ENTER)
	press(KEY_ENTER)
	check(run.map.area==1 and run.pos.distance_to(beacon)<1,"Re-enter at beacon")
	run.wing_guard = 0
	run.wing_hp = 5
	run.fire(run.wing,Vector2.ZERO,0,10,"tracer",true)
	tick(1)
	check(run.record.lost(0) and run.record.escort==-1,"Lethal round kills merc")
	var copy = Gear.new()
	check(copy.restore(path) and copy.arcade.lost(0) and copy.builds.holds(copy.reserve[0]),"Death and loadout links persisted immediately")
	game.free()
	boot()
	press(KEY_F3)
	check(run.record.lost(0) and run.record.escort==-1 and game.gear.scrap==copy.scrap,"Reopen without a resurrection or another advance")
	game.gear.scrap = 1000
	check(not run.record.hire(game.gear,0) and run.record.hire(game.gear,1),"Only surviving recruits can sign")
	run.dock_crew()
	mode.jump(1)
	run.hull = 0
	tick(1)
	check(panel.panel=="down" and run.record.escort==1 and run.record.lost(0),"Defeat returns survivors to port")
	press(KEY_ENTER)
	press(KEY_ESCAPE)
	press(KEY_T)
	check(game.front.visible and not mode.visible and game.dock and not game.flying,"Return to normal title")
	game.free()
	DirAccess.remove_absolute(path)

func optional_rescues():
	boot()
	press(KEY_F3)
	press(KEY_ENTER)
	for area in [2,3,5]:
		mode.arrive(area)
		var pod = run.map.sites.back()
		run.pos = pod.pos
		mode.interact(pod)
		check(panel.panel=="" and not run.record.taken.has(pod.id),"Jailer blocks rescue")
		for e in run.enemies:
			if e.id==run.map.jailer():
				run.hit(e,e.max)
		tick(1)
		mode.interact(pod)
		check(panel.panel=="witness" and run.record.taken.has(pod.id) and run.map.seal,"Jailer does not open bridge")
		press(KEY_ENTER)
		var scrap = game.gear.scrap
		mode.interact(pod)
		check(game.gear.scrap==scrap,"No duplicate rescue")
		mode.arrive(area)
		check(not run.map.sites.any(func(s):return s.id==pod.id),"Rescue persists on re-entry")
	check(run.record.witnesses()==3 and game.gear.cargo.any(func(p):return p and p.get("living",false)),"All three rescue a living part")
	mode.arrive(1)
	var cache = run.map.sites.back()
	run.pos = cache.pos
	var before = game.gear.scrap
	mode.interact(cache)
	mode.interact(cache)
	check(game.gear.scrap-before==21,"Cache pays once")
	game.free()
	DirAccess.remove_absolute(path)

func test():
	seed(713)
	path = "user://arcade-test-%d.json"%Time.get_ticks_usec()
	tests_market()
	geometry()
	interface_and_crew()
	optional_rescues()
	campaign([2,3,4,5])
	campaign([3,2,4,5])
	print("%d of %d Arcade checks passed"%[checks-failures,checks])
	quit(1 if failures else 0)

# Play the mission using normal pathfinding, weapons, enemy AI and persistence.
# No repositioning, direct damage calls, invulnerability or gear grants.
func drive(point,goal=""):
	var zone = run.map.area
	mode.navigate(point)
	var retries = 0
	var lap = 0
	var circuit = [Vector2(-157,128),Vector2(157,128),Vector2(157,-128),Vector2(-157,-128)]
	for j in 45*60:
		if (goal=="" and run.pos.distance_to(point)<76) or run.record.taken.has(goal):
			return true
		if panel.panel=="down":
			retries += 1
			if retries>4:
				break
			press(KEY_ENTER)
			mode.jump(zone)
			mode.navigate(point)
		if run.charge<=0 and run.nearest(run.pos,300):
			press(KEY_Q)
		if goal and run.pos.distance_to(point)<285 and (run.path.is_empty() or lap==0):
			mode.navigate(point+circuit[lap%4])
			lap += 1
		tick(1)
	return false

func transit(zone):
	for site in run.map.sites:
		if site.to==zone:
			if not drive(site.pos):
				return false
			press(KEY_E)
			return run.map.area==zone
	return false

func campaign(order):
	seed(727)
	boot()
	press(KEY_F3)
	press(KEY_ENTER)
	press(KEY_1)
	press(KEY_ENTER)
	press(KEY_ESCAPE)
	press(KEY_4)
	press(KEY_ENTER)
	press(KEY_ESCAPE)
	press(KEY_5)
	press(KEY_ENTER)
	check(run.map.area==1 and not run.record.unlocked(4),"North gate requires both logs")
	for zone in order:
		var reached = transit(zone)
		check(reached,"Enter area %d from %d"%[zone,run.map.area])
		if not reached:
			break
		check(drive(Sector.LOCKS[zone],run.map.officer()),"Miniboss %s"%Sector.OFFICERS[zone])
		if zone==4:
			continue
		check(drive(Vector2(1600,0),run.map.boss()) and panel.panel=="evidence","Recover log at %s"%Sector.NAMES[zone])
		press(KEY_ENTER)
		if zone==order[0]:
			check(not run.record.unlocked(4),"One log cannot open the north gate")
		if zone in [2,3]:
			check(transit(1),"Backtrack to Drift")
	check(run.record.wins==1 and run.record.evidence(2) and game.gear.spores==3,"Broadcast resolves warrant")
	print("Flight order ",order," / ",run.record.taken.size()," cleared / gun level ",game.gear.equipped[0].level)
	var old = run.record.fallen
	var backup = Gear.new()
	check(backup.restore(path) and backup.arcade.wins==1 and backup.arcade.taken.size()==run.record.taken.size(),"Final victory serialized")
	check(run.record.next_case() and run.record.fallen==old and not run.record.unlocked(4) and not run.record.seen(5),"Replay keeps casualties and resets the route")
	game.free()
	DirAccess.remove_absolute(path)
