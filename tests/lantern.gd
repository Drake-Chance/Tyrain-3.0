extends "res://tests/arcade.gd"

const Lantern = preload("res://world/lantern.gd")
const Logbook = preload("res://world/lantern_log.gd")
const Challenge = preload("res://world/difficulty.gd")
var mission
var logbook

func test():
	seed(742)
	path = "user://lantern-test-%d.json"%Time.get_ticks_usec()
	legacy_pilots()
	boot()
	game.gear.arcade.enter(game.gear)
	game.gear.arcade.hire(game.gear,0)
	mode.start()
	mission = mode.lantern
	logbook = run.record.lantern
	for lines in [Lantern.CALLS,Lantern.RESCUED,Lantern.HOME,Lantern.COURT]:
		for area in logbook.AREAS:
			var voice = lines[area].split("    /    ")
			check(lines[area].length()<=80 and mode.radio.wrap_lines(panel,voice[1],338).size()<=2,"Fits radio "+voice[0])
	rescue_pods()
	rescue_workers()
	evacuate_patients()
	testimony()
	game.free()
	DirAccess.remove_absolute(path)
	print("%d of %d Lantern checks passed"%[checks-failures,checks])
	quit(int(failures>0))

func legacy_pilots():
	check(Record.decode({}).lantern.calls==0,"Load a pre-rescue pilot")
	for bad in [[],{"calls":8},{"steps":[7,7,7]},{"calls":3.5},{"steps":[0,0]},{"calls":2,"steps":[0,4,0]}]:
		check(Record.decode({"lantern":bad})==null,"Reject impossible checkpoint sequence")
	var coverage = 0
	for site in Record.new().gates.catalog():
		if site.area not in Logbook.AREAS:
			continue
		for rank in 6 if site.route=="sector" else 1:
			var gear = Gear.new()
			gear.maps.fill(true)
			gear.vaults.fill(true)
			var state = gear.arcade
			var map = Sector.new()
			map.build(site.area,state)
			state.gates.scan(map,site.pos,gear)
			var a = {"gear":gear,"run":{"record":state,"map":map}}
			var rescue = Lantern.new()
			var route = site.id if not rank else state.gates.Commanders.record(site.sector,rank)
			var key = Challenge.record(route,coverage%4)
			gear.records[key] = {"score":250,"wins":0}
			check(rescue.arrive(a)=="","No call on loss "+route)
			gear.records[key].wins = 1
			check(rescue.arrive(a)==rescue.CALLS[site.area],"A prior clear reaches civilians "+route)
			check(rescue.arrive(a)=="" and state.lantern.calls==1<<(site.area-1),"Only one local call "+route)
			coverage += 1
	check(coverage==30,"All local routes including 15 Overrun ranks")

# Exercise actual gate launch, debrief and return. Clear existing patrols to
# isolate the rescue controls from the player's combat performance.
func quiet_arrival(area,point=null):
	mode.arrive(area,point)
	run.enemies.clear()
	run.scenery.clear()

func trip(id,success):
	var site = run.record.gates.get_site(id)
	quiet_arrival(site.area,site.pos)
	mode.interact(run.map.closest(site.pos))
	game.trip.launch()
	check(game.flying and game.record_id()==site.id,"Entered "+id)
	game.finish(success)
	game.trip.resume()
	check(mode.visible and panel.panel=="","No added menu on return from "+id)

func snapshot():
	var saved = Gear.new()
	check(saved.restore(path),"Read the actual checkpoint file")
	check(saved.arcade.lantern.encode()==logbook.encode(),"Persist exact rescue checkpoints")

func move_to(point):
	mode.navigate(point)
	for frame in 600:
		if not run.path:
			break
		tick(1)
	check(run.pos.distance_to(point)<1,"Route to "+str(point))

func rescue_pods():
	trip("frontier-0",false)
	check(mission.target(mode)==null and mission.hint(mode)=="","No unrelated signal on first approach")
	trip("frontier-0",true)
	check(logbook.active(1) and mode.radio.speaker=="Lantern Six","A planet clear opens the first rescue")
	check(mode.hud.incoming_rescue() and run.notice_time<=0,"First call has room to speak without a second order")
	var arrival_gate = run.map.closest(run.pos)
	check(arrival_gate and not mode.hud.show_prompt(arrival_gate),"Do not advertise immediate replay over a rescue call")
	mode.radio.left = 0
	check(arrival_gate and mode.hud.show_prompt(arrival_gate),"Replay prompt returns after the call")
	check(mission.target(mode)==mission.PODS[0],"Nearest pod from the east")
	check(not run.record.evidence(0) and not run.record.evidence(1),"Gates grant no case evidence")
	quiet_arrival(1,mission.PODS[2])
	run.hull -= 35
	run.wing_hp -= 20
	var before = run.hull
	var wing = run.wing_hp
	var enemy = run.fire(run.pos+Vector2(90,0),Vector2.UP,200,8,"flak",true)
	var ally = run.fire(run.pos+Vector2(90,0),Vector2.RIGHT,200,8,"tracer")
	var far = run.fire(run.pos+Vector2(420,0),Vector2.DOWN,200,8,"flak",true)
	mission.advance(mode,1.0/60)
	check(not run.rounds.has(enemy) and run.rounds.has(ally) and run.rounds.has(far),"Rescue cover clears only nearby hostile rounds")
	run.rounds.clear()
	check(logbook.marked(1,2) and run.hull==before+12 and run.wing_hp==wing+8,"Fly through pods in any order for repairs")
	tick(15)
	check(logbook.progress(1)==1 and run.hull==before+12,"Cannot farm a pod by hovering")
	snapshot()
	quiet_arrival(0)
	quiet_arrival(1)
	move_to(mission.PODS[0])
	move_to(mission.PODS[1])
	check(logbook.saved(1) and mission.target(mode)==null,"Complete the sweep after returning")
	check(mode.radio.speaker=="Lantern Six" and mode.radio.text.contains("Voss"),"Convoy survivors identify Voss")
	quiet_arrival(0)
	check(mode.radio.text.contains("12%"),"Docked survivor explains the perk")
	quiet_arrival(1)
	check(mission.returned(mode,run.record.gates.get_site("0"),true)=="","Duplicate clear never reopens rescue")

func rescue_workers():
	trip("1",true)
	check(logbook.active(2) and mission.target(mode)==Vector2.ZERO,"Reach the central rescue tug")
	quiet_arrival(2,mission.TUG)
	tick(45)
	var partial = mission.cut_time
	run.pos = mission.TUG+Vector2.RIGHT*(mission.COVER+20)
	tick(20)
	check(mission.cutting and mission.cut_time==partial,"A brief overshoot pauses the seal instead of restarting it")
	run.pos = mission.TUG
	panel.open("stash")
	tick(90)
	check(mission.cut_time==partial,"Menus pause rescue timing")
	panel.open("")
	var hp = run.hull
	tick(90)
	check(logbook.progress(2)==0 and run.hull==hp,"Missing a cutter beam only restarts the current seal")
	for index in 3:
		for frame in 60:
			if mission.cutting:
				break
			tick(1)
		var safe = mission.target(mode)
		check(mission.cutting and not mission.in_beam(safe) and safe.length()<mission.COVER,"Reachable refuge for each beam")
		move_to(safe)
		for frame in 140:
			if logbook.progress(2)>index:
				break
			tick(1)
		check(logbook.progress(2)==index+1,"Break seal "+str(index))
		if index==0:
			snapshot()
			quiet_arrival(0)
			quiet_arrival(2,mission.TUG)
	check(logbook.saved(2) and mode.radio.text.contains("forged"),"Workers witnessed the forgery")

func guide_to(index):
	for frame in 72:
		if logbook.progress(3)>=index:
			break
		move_to(mission.target(mode))
		tick(1)
	check(logbook.progress(3)==index,"Guide the medical shuttle to stretch "+str(index))

func evacuate_patients():
	trip("2",true)
	check(logbook.active(3),"Medical call after Neon Reach")
	for i in 121:
		check(run.map.passable(mission.shuttle(i/40.0),33),"Clear lane through the bulkhead")
	quiet_arrival(3,mission.LANE[0])
	tick(190)
	check(mission.linked and logbook.progress(3)==0,"A stationary ship cannot complete an escort")
	guide_to(1)
	move_to(Vector2(1080,0))
	var paused = mission.transit
	tick(125)
	check(not mission.linked and mission.transit==paused,"Shuttle waits if the pilot breaks away")
	snapshot()
	quiet_arrival(0)
	quiet_arrival(3,mission.LANE[1])
	check(mission.transit==1,"Return to the safe hatch")
	tick(1)
	guide_to(2)
	guide_to(3)
	check(logbook.saved(3) and mode.radio.text.contains("High Court"),"The patients agree to testify")
	run.hull -= 30
	run.wing_hp -= 20
	var hp = run.hull
	var wing = run.wing_hp
	run.recovery = 0
	run.enemies = [{"engaged":true}]
	mission.advance(mode,4)
	check(run.hull==hp and run.wing_hp==wing,"No medical regeneration in combat")
	run.enemies.clear()
	tick(184)
	check(run.hull>hp and run.wing_hp>wing,"Medics patch both surviving ships between fights")
	run.wing_guard = 0
	run.hurt_escort(game,1000)
	tick(240)
	check(run.record.lost(0) and run.wing_hp==0,"No resurrection for a fallen escort")

func testimony():
	check(run.record.witnesses()==0 and not run.record.unlocked(4),"Rescues never replace the case or witnesses")
	run.record.taken["2/witness"] = true
	quiet_arrival(5)
	check(logbook.count()==3 and mode.radio.text.contains("three crews"),"High Court hears all three crews")
	check(run.record.witnesses()==1,"Independent witness still present")
	snapshot()
	run.record.taken["5/boss"] = true
	check(run.record.next_case() and logbook.count()==3,"New warrant retains survivors")
	for area in logbook.AREAS:
		quiet_arrival(area)
		check(mission.target(mode)==null,"No replay farming on warrant two")
