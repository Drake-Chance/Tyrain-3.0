extends "res://tests/expedition.gd"

# A new pilot takes The Rift, lands on the coast and returns carrying both
# living rewards. Flight inputs use the actual map, mouse, Pulse and Dash.
const Tide = preload("res://world/tide.gd")
const Brine = preload("res://world/brine.gd")
var frames = 0
var threats = {}
var pulses = 0
var crossings = 0
var arrival = 0
var snaps = {}

func capture(_stage):
	pass

func once(stage):
	if not snaps.has(stage):
		snaps[stage] = true
		await capture(stage)

func plot(id):
	tap(KEY_TAB)
	var pins = panel.chart.pins.filter(func(p):return p.id==id)
	if not pins:
		check(false,"Map shows destination "+id)
		tap(KEY_ESCAPE)
		return false
	var pin = pins.front()
	var p = pin.box.get_center() if pin.box.has_area() else pin.point
	click(p)
	check(panel.panel=="" and (run.path or run.pos.distance_to(pin.world)<90),"Chart plots "+id)
	return panel.panel==""

func arrive_at(area,limit):
	for i in limit:
		if run.map.area==area:
			return true
		if panel.panel!="":
			break
		tick(1)
		frames += 1
	return false

func depart():
	for key in [KEY_ENTER,KEY_ENTER,KEY_1,KEY_ENTER,KEY_ESCAPE,KEY_4,KEY_ENTER,KEY_ESCAPE,KEY_5]:
		tap(key)
	check(panel.panel=="jumps" and panel.count()==5 and not mode.jump(Tide.ZONE),"No Saltglass shortcut before discovery")
	tap(KEY_ENTER)
	check(run.map.area==Sector.DRIFT and not run.map.descent,"First trip keeps the investigation clear")
	click(mode.offset()+run.record.gates.get_site("0").pos)
	tick(79)
	if panel.panel!="gate":
		return false
	tap(KEY_ENTER)
	fly()
	if not game.victory:
		return false
	tap(KEY_ENTER)
	tick(50)
	check(run.map.area==1 and run.map.descent and not run.record.seen(Tide.ZONE),"A stargate victory charts the descent without claiming the waypoint")
	check(run.map.sites.filter(func(s):return s.kind=="descent").size()==1,"One planet marker")
	if not plot("1/descent"):
		return false
	if not arrive_at(Tide.ZONE,410):
		return false
	arrival = game.gear.scrap
	check(run.record.enlisted() and run.record.gates.clear(game.gear,run.record.gates.get_site("0")),"Crew and victory arrive with the pilot")
	check(run.record.seen(Tide.ZONE) and run.map.bounds==Tide.BOUNDS and not run.map.inside(),"New coastal waypoint and overflight area")
	check(run.tide.sites[3].locked and not mode.brine.target(mode),"Dredge protected, nursery concealed")
	return true

func steer(v):
	var input = InputEventMouseMotion.new()
	input.position = mode.CENTER+v
	input.relative = input.position-mode.mouse
	input.button_mask = MOUSE_BUTTON_MASK_LEFT
	game._input(input)

func press_helm(v,down):
	var input = InputEventMouseButton.new()
	input.position = mode.CENTER+v
	input.button_index = MOUSE_BUTTON_LEFT
	input.pressed = down
	game._input(input)

func pilot(e):
	var f = run.tide
	var hud = panel.Coast
	if f.target and f.target.hp>0 and f.target.windup>0 and f.order in f.SIGNATURE:
		if run.charge<=0 and f.target.pos.distance_to(run.pos)<=360:
			check(hud.tactic(run,false).contains("[Q]") and hud.tactic(run,true).contains("[X]"),"In range interruption offers the correct button")
		else:
			check(not hud.tactic(run,false).contains("Pulse"),"No unavailable counter prompt")
	var delta = e.pos-run.pos
	var radial = delta.normalized()
	var side = radial.orthogonal()
	var aim = (side+radial*clampf((delta.length()-254)/83.0,-1.4,1.4)).normalized()*215
	if f.fields:
		var hazard = f.fields[0]
		if hazard.kind=="wave":
			var across = hazard.axis.orthogonal()
			var gap = (run.pos-hazard.pos).dot(across)-hazard.slot
			aim = -across*clampf(gap*2.4,-230,230)
			var forward = (run.pos-hazard.pos).dot(hazard.axis)
			if hazard.live and run.dash<=0 and absf(gap)>hazard.gap and forward>25 and forward<119:
				steer(-hazard.axis*174)
				tap(KEY_SHIFT)
				return
		elif run.charge<=0 and e.windup>0 and delta.length()<=344:
			tap(KEY_Q)
			pulses += 1
	if run.charge<=0 and run.shield<13 and e.windup<=0:
		tap(KEY_Q)
	steer(aim)

func battle(i):
	if not plot(Tide.id(i)):
		return false
	var start = frames
	var held = false
	var f = run.tide
	var counters = f.counters
	for tick_id in 60*100:
		if run.record.taken.has(Tide.id(i)) or panel.panel!="":
			break
		var e = f.sites[i]
		if e and e.pos.distance_to(run.pos)<385:
			if not held:
				held = true
				press_helm(Vector2(30,-172),true)
				steer(Vector2(150,80))
		if held and e and tick_id%6==0:
			pilot(e)
		if e and f.active and f.index==i:
			if f.fields:
				threats[f.order] = true
				if f.fields[0].timer<.84:
					await once(f.order)
			if f.exposed>0:
				await once("counter%d"%i)
			if i==3 and f.stage==2:
				await once("overdrive")
		tick(1)
		frames += 1
	if held:
		press_helm(mode.mouse-mode.CENTER,false)
	crossings += f.counters-counters
	print(Tide.name_of(i),"    %.1f s   %d hull   %d shield   %d counters"%[(frames-start)/60.,run.hull,run.shield,f.counters-counters])
	return run.map.area==Tide.ZONE and run.hull>0 and run.record.taken.has(Tide.id(i))

func nursery():
	if not plot("6/nest"):
		return false
	for i in 3:
		var point = mode.brine.target(mode)
		check(point==Brine.LIGHTS[i],"The next light follows the current")
		check(run.path and run.path.back()==Tide.NEST,"One course reaches the heart of the nursery")
		for j in 780:
			if mode.brine.count(run.record)>i or panel.panel!="":
				break
			if run.pos.distance_to(point)<345:
				await once("nursery%d"%i)
			tick(1)
			frames += 1
		if mode.brine.count(run.record)!=i+1:
			return false
		var saved = Gear.new()
		check(saved.restore(path) and Brine.count(saved.arcade)==i+1,"Each light is its own checkpoint")
	check(mode.brine.target(mode)==null,"No duplicate collection")
	var reward = mode.brine.part
	check(reward and reward.slot==6 and reward.living and reward.level>=6 and reward.locked,"Molt jets are guaranteed and protected")
	if not reward:
		return false
	tap(KEY_I)
	check(is_same(game.gear.at(panel.address(panel.selected)),reward),"Inventory selects the exact thrusters")
	tap(KEY_ENTER)
	tap(KEY_ESCAPE)
	check(is_same(game.gear.equipped[6],reward),"Fit the living jets")
	tap(KEY_SHIFT)
	check(is_equal_approx(run.dash,run.Hull.DASH[game.gear.airframe]*.5),"Molt jets keep legendary dash recharge")
	check(run.rounds.any(func(b):return b.fx=="spore"),"Dash leaves live spores")
	tick(7)
	await once("dash")
	return true

func loop():
	if not depart():
		check(false,"Fly from a fresh pilot to Saltglass through the Rift")
		return
	tick(53)
	await once("shore")
	for i in 3:
		if not await battle(i):
			check(false,"Pilot can disable "+Tide.name_of(i))
			return
		check(run.tide.sites[3].locked==(i==0),"The second pump drops the shield")
		check((mode.brine.target(mode)!=null)==(i==2),"Only the third pump reveals a nest")
	check(run.tide.power==-1,"No remaining pump can fire for Dredge Nine")
	if not await nursery():
		check(false,"The entire nursery is chartable")
		return
	if not await battle(3):
		check(false,"A moving pilot can sink Dredge Nine")
		return
	var wing = run.tide.salvage
	check(wing and wing.living and wing.locked and wing.slot==8 and wing.level>=6,"The dredge returns a Hatchling")
	check(game.gear.scrap>=arrival+315 and not run.record.evidence(0),"Shoreline pays without solving the case")
	tick(21)
	await once("victory")
	check(panel.panel=="" and not game.trip.active(),"A coastal victory stays in free flight")
	tap(KEY_I)
	check(is_same(game.gear.at(panel.address(panel.selected)),wing),"Open the awarded wing")
	tap(KEY_ENTER)
	tap(KEY_ESCAPE)
	check(game.gear.supports.any(func(part):return is_same(part,wing)),"Hatchling stays on the chosen wing")
	check(run.systems.brood>=2,"Both coastal parts activate the Brood set")
	for i in 810:
		if mode.radio.bonded:
			break
		tick(1)
	check(mode.radio.bonded and mode.radio.text.contains("eighth kill"),"Chief explains the active set")
	check(plot(run.map.sites[0].id) and arrive_at(Sector.DRIFT,1950),"Exit west into Picket Drift")
	check(run.pos.distance_to(Tide.DESCENT)<170,"Arrive beside the planet")
	tap(KEY_T)
	for i in 4:
		tick(90)
		if run.map.area==Sector.PORT:
			break
		if run.charge<=0:
			tap(KEY_Q)
		tap(KEY_T)
	check(run.map.area==Sector.PORT,"Recall to Breakwater")
	tap(KEY_5)
	check(panel.count()==6 and not panel.row(5).intersects(panel.GO),"A sixth warp is offered only after landing")
	pad(JOY_BUTTON_DPAD_UP)
	tap(KEY_6)
	await once("board")
	tap(KEY_ENTER)
	check(run.map.area==Tide.ZONE and run.tide.sites.all(func(e):return e==null),"No resurrected installation")
	var saved = Gear.new()
	check(saved.restore(path) and saved.arcade.seen(Tide.ZONE) and Tide.won(saved.arcade),"Seventh discovery bit and boss are persisted")
	check(saved.equipped[6].living and saved.supports.any(func(p):return p and p.living),"Both living upgrades survive a reload")
	print("Pilot   %.1f s   %d interrupts   %d counters   %s"%[frames/60.,pulses,crossings,str(threats.keys())])

func test():
	seed(727)
	path = "user://saltglass-%d.json"%Time.get_ticks_usec()
	boot()
	await loop()
	game.stop_audio()
	game.free()
	for file in [path,path+".new",path+".bak"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	print("%d of %d Saltglass journey checks passed"%[checks-failures,checks])
	quit(int(failures>0))
