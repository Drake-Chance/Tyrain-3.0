extends "res://tests/arcade.gd"

# Follow the actual chart, key, controller and gate lifecycle. Jump to the
# destination coordinates and force combat outcomes to isolate navigation.
var lead
var gates

func test():
	seed(750)
	path = "user://gate-lead-%d.json"%Time.get_ticks_usec()
	boot()
	game.gear.arcade.enter(game.gear)
	mode.start()
	lead = panel.chart.bearing.lead
	gates = run.record.gates
	check(not lead.active() and lead.target(mode)==null and lead.waypoint(mode)==-1,"No lead on a new pilot")
	check(not lead.start(mode,{}) and not lead.start(mode,gates.get_site("story-2")),"Unknown signals cannot start a lead")
	verify_clues()
	story_chain()
	planet_chain()
	hidden_chain()
	reset_case()
	game.free()
	DirAccess.remove_absolute(path)
	print("%d of %d gate lead checks passed"%[checks-failures,checks])
	quit(int(failures>0))

func verify_clues():
	# Validate the in-flight directions against real, shootable targets.
	for i in 3:
		var field = gates.Field.new()
		field.begin(i,false)
		field.position_planes(20)
		var dishes = field.targets.filter(func(t): return t.kind=="relay")
		var clue = panel.Briefing.clue(mode,gates.get_site("secret-"+str(i)))
		var lane = "far left" if dishes and dishes[0].pos.x<360 else "just left of center"
		check(dishes.size()==1 and dishes[0].pos.x<720 and clue.contains(lane) and clue.contains("20 seconds"),"Gold dish direction "+str(i))
		field.begin(i,true)
		var total = 0
		for plane in field.planes:
			for target in plane.sites:
				total += int(target.objective)
		var pilot = {"gear":{"maps":[true,true,true]}}
		clue = panel.Briefing.clue(pilot,gates.get_site("vault-"+str(i)))
		check(total==6 and clue.contains("six") and panel.font.get_string_size(clue,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x<1125,"Vault target count and briefing fit "+str(i))

func tap(code):
	press(code)
	press(code,false)

func pad_y():
	var event = InputEventJoypadButton.new()
	event.button_index = JOY_BUTTON_Y
	event.device = 0
	for down in [true,false]:
		event.pressed = down
		game._input(event)

func inspect(id):
	var site = gates.get_site(id)
	mode.arrive(site.area,site.pos)
	var marker = run.map.closest(run.pos)
	check(marker and marker.id==id,"Physical marker "+id)
	mode.interact(marker)
	check(panel.panel=="gate" and game.trip.site.id==id,"Inspect "+id)
	if marker.locked:
		var clue = panel.Briefing.clue(mode,marker)
		var width = panel.font.get_string_size(clue,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
		check(width<1125 and clue!="","Readable lock clue for "+id)

func follow(to):
	var gate = lead.target(mode)
	check(gate.to==to,"Cross-sector hop to "+Sector.NAMES[to])
	run.pos = gate.pos
	mode.interact(gate)
	check(lead.active() and run.map.area==to,"Journey survives transition to "+Sector.NAMES[to])

func finish(id,won):
	check(game.flying and game.record_id()==id,"Correct prerequisite launch "+id)
	game.finish(won)
	game.trip.resume()
	check(mode.visible and panel.panel=="","Return to the expedition")

func jump(area):
	mode.arrive(Sector.PORT)
	check(lead.target(mode).title=="Waypoints","Port routes to the jump terminal")
	panel.open("jumps")
	check(panel.selected==area-1 and lead.waypoint(mode)==area,"Recommend a reachable waypoint")
	if area==Sector.DRIFT and lead.destination(mode).area==Sector.CINDER:
		check(lead.hint(mode).contains("Board Cinder Maru from Picket Drift"),"Explain why a fresh waypoint needs a stop in Drift")
	tap(KEY_ENTER)
	check(run.map.area==area and lead.active(),"Waypoint follows the same lead")

func story_chain():
	inspect("story-2")
	tap(KEY_ENTER)
	check(not game.flying and not lead.active() and panel.panel=="gate","A locked crossing cannot launch")
	panel.chart.bearing.tracked = "3/officer"
	tap(KEY_L)
	check(lead.id=="story-2" and panel.chart.bearing.tracked=="" and panel.panel=="","Keyboard starts a lead and clears stale pins")
	check(lead.destination(mode).id=="story-0","Start with the first missing chapter")
	tap(KEY_E)
	click(panel.GO.get_center())
	check(not lead.active() and panel.panel=="","Stop tracking by mouse")
	tap(KEY_E)
	pad_y()
	check(lead.id=="story-2" and panel.panel=="","Start tracking with Y")
	tap(KEY_E)
	pad_y()
	check(not lead.active(),"Stop tracking with Y")
	tap(KEY_E)
	click(panel.GO.get_center())
	check(lead.active(),"Start tracking by mouse")
	follow(Sector.DRIFT)
	var beacon = lead.target(mode)
	check(beacon.kind=="lead" and not gates.known("story-0"),"Bearing does not grant first sight")
	inspect("story-0")
	check(lead.target(mode).kind=="stargate" and lead.id=="story-2","Preserve destination while at an intermediate gate")
	tap(KEY_L)
	check(panel.panel=="gate" and lead.id=="story-2","L on an open gate never cancels a different lead")
	tap(KEY_ENTER)
	finish("story-0",true)
	check(lead.destination(mode).id=="story-1","The next chapter takes over immediately")
	check(not run.record.seen(Sector.CINDER),"Maru not yet visited")
	jump(Sector.DRIFT)
	follow(Sector.CINDER)
	inspect("story-1")
	tap(KEY_ENTER)
	finish("story-1",true)
	check(lead.destination(mode).id=="story-2" and lead.hint(mode).contains("Return"),"Lead returns to the now open gate")
	follow(Sector.DRIFT)
	check(lead.target(mode).to==Sector.MERCY,"Board the other freighter")
	jump(Sector.MERCY)
	inspect("story-2")
	check(not lead.active() and not game.trip.site.locked,"Finish only on inspecting the original unlocked gate")
	check(not lead.start(mode,game.trip.site),"No new leads on open gates")
	tap(KEY_ESCAPE)

func planet_chain():
	run.record.taken["2/boss"] = true
	run.record.taken["3/boss"] = true
	inspect("frontier-2")
	tap(KEY_ESCAPE)
	inspect("frontier-3")
	tap(KEY_L)
	check(lead.destination(mode).id=="frontier-0","Sundown first requires Iona")
	follow(Sector.DRIFT)
	inspect("frontier-0")
	tap(KEY_ENTER)
	finish("frontier-0",true)
	check(lead.destination(mode).id=="frontier-2" and lead.hint(mode).contains("Nacre"),"Favor the branch previously sighted")
	inspect("frontier-1")
	check(lead.destination(mode).id=="frontier-1","Choosing the other freighter is equally valid")
	tap(KEY_ENTER)
	finish("frontier-1",true)
	check(lead.destination(mode).id=="frontier-3" and not game.gear.records.has("frontier-2"),"One branch opens the Boneyard")
	follow(Sector.DRIFT)
	follow(Sector.REACH)
	inspect("frontier-3")
	check(not lead.active() and not game.trip.site.locked,"Sundown can be challenged")
	tap(KEY_ESCAPE)

func hidden_chain():
	inspect("1")
	tap(KEY_ENTER)
	finish("1",false)
	inspect("secret-1")
	click(panel.GO.get_center())
	check(lead.destination(mode).id=="1" and lead.hint(mode).contains("dish"),"Missing dish points to the sector")
	inspect("1")
	tap(KEY_ENTER)
	for sec in 40:
		game.field.position_planes(sec)
		for t in game.field.targets:
			if t.kind=="relay":
				game.field.strike(game,t,999)
	finish("1",false)
	check(lead.target(mode).id=="secret-1" and lead.hint(mode).contains("Return"),"Map leads back after a failed flight")
	inspect("secret-1")
	check(not lead.active(),"Reached the open secret route")
	tap(KEY_ENTER)
	finish("secret-1",false)
	inspect("vault-1")
	pad_y()
	check(lead.destination(mode).id=="secret-1" and lead.hint(mode).contains("six"),"Trace the gold ring through the secret flight")
	inspect("secret-1")
	tap(KEY_ENTER)
	for sec in 78:
		game.field.position_planes(sec)
		for t in game.field.targets:
			if t.objective and t.hp>0:
				game.field.strike(game,t,999)
	game.pilot = game.vault.gate
	game.vault.claim(game,1.0/60)
	finish("secret-1",false)
	check(lead.target(mode).id=="vault-1","Claiming the ring is sufficient even after a loss")
	inspect("vault-1")
	check(not lead.active() and not game.trip.site.locked,"Reach the unsealed vault")
	tap(KEY_ESCAPE)

func reset_case():
	inspect("2")
	tap(KEY_ENTER)
	finish("2",false)
	inspect("secret-2")
	tap(KEY_L)
	check(lead.active(),"A second signal can be followed")
	mode.arrive(Sector.PORT)
	run.record.taken["5/boss"] = true
	panel.open("reset")
	tap(KEY_ENTER)
	check(not lead.active() and lead.target(mode)==null,"A new warrant clears the route")
	check(gates.known("secret-2"),"A new warrant preserves the contact")
