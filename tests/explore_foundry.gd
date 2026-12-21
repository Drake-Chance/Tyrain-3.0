extends "res://tests/expedition.gd"

const Ash = preload("res://world/ash.gd")
const Foundry = preload("res://world/foundry_loot.gd")
var segment_count = 0
var frames = 0
var arcs = 0

func capture(_stage):
	pass

func plot(id):
	tap(KEY_TAB)
	var chart = panel.chart
	var i = chart.pins.find_custom(func(p):return p.id==id)
	if i<0:
		check(false,"Missing chart destination "+id)
		tap(KEY_ESCAPE)
		return false
	var pin = chart.pins[i]
	var p = pin.box.get_center() if pin.box.has_area() else pin.point
	chart.hover(p)
	await capture("chart-"+id.replace("/","-"))
	click(p)
	check(panel.panel=="" and (run.path or run.pos.distance_to(pin.world)<90),"Real chart click routes to "+id)
	return panel.panel==""

func fly_to(arrived,limit):
	for i in limit:
		if arrived.call():
			return true
		if panel.panel!="":
			break
		if run.map.area==Ash.ZONE and run.systems.Bellwire.ready(game,run)>=0:
			tap(KEY_SHIFT)
			var hits = run.sparks.filter(func(s):return s.kind=="bellwire").size()
			check(hits>0 and hits<=3,"Dash on the lit emitter hits one to three targets")
			arcs += hits
		if run.charge<=0 and run.nearest(run.pos,260):
			tap(KEY_Q)
		if run.record.enlisted() and run.wing_hp<70 and not run.guard:
			tap(KEY_C)
		tick(1)
		frames += 1
	return false

func cinder():
	for key in [KEY_ENTER,KEY_ENTER,KEY_1,KEY_ENTER,KEY_ESCAPE,KEY_4,KEY_ENTER,KEY_ESCAPE,KEY_5]:
		tap(key)
	check(panel.panel=="jumps" and panel.count()==5 and not mode.jump(Sector.ASH),"New pilots see no hidden waypoint")
	tap(KEY_ENTER)
	if not await plot("1/wreck/1") or not fly_to(func():return run.map.area==Sector.CINDER,500):
		return false
	check(not run.map.lift and not run.record.unlocked(Ash.ZONE),"Cinder starts with no lift")
	return true

func depart():
	if not await cinder():
		return false
	if not await plot(Ash.SAFE) or not fly_to(func():return run.record.taken.has(Ash.SAFE),880):
		return false
	check(run.map.seal and not run.record.evidence(0),"The detour works before the first key")
	check(run.map.lift and (mode.radio.freight_tag or mode.radio.text.contains("freight lift")),"The locker reveals the freight tag")
	var restored = Gear.new()
	check(restored.restore(path) and restored.arcade.unlocked(Ash.ZONE) and not restored.arcade.seen(Ash.ZONE),"Taking a clue saves discovery before going down")
	print("Officer's safe at %.2fs, hull %d, shield %d, wing %d"%[frames/60.0,run.hull,run.shield,run.wing_hp])
	await capture("lift-revealed")
	return true

func sol():
	if not await cinder() or not await plot(Ash.WITNESS):
		return false
	if not fly_to(func():return run.record.taken.has(run.map.jailer()) and not run.path,1000):
		return false
	if not run.record.taken.has(Ash.WITNESS):
		tap(KEY_E)
	if panel.panel!="witness":
		return false
	check(run.record.taken.has(Ash.WITNESS) and run.record.witnesses()==1,"Sol's statement survives the firefight")
	check(not run.record.taken.has(Ash.SAFE) and run.map.lift,"Sol can disclose the lift before opening the safe")
	await capture("sol")
	tap(KEY_ENTER)
	if not await plot(Ash.LIFT_ID) or not fly_to(func():return run.map.area==Sector.ASH,800):
		return false
	check(not run.record.taken.has(Ash.SAFE),"A rescue alone opens Black Foundry")
	# Also exercise the full jump board with both optional areas known.
	run.record.visited |= 1<<Sector.SALT
	tick(70)
	tap(KEY_T)
	if not fly_to(func():return run.map.area==0,110):
		return false
	tap(KEY_5)
	check(panel.destinations()==[1,2,3,4,5,6,7] and panel.selected==6,"Both Saltglass and the temporary beacon")
	await capture("both-beacons")
	tap(KEY_ENTER)
	tick(58)
	if not await plot("7/exit") or not fly_to(func():return run.map.area==Sector.CINDER,140):
		return false
	tick(61)
	if not await plot(Ash.SAFE) or not fly_to(func():return run.record.taken.has(Ash.SAFE),180):
		return false
	check(run.map.sites.filter(func(s):return s.id==Ash.LIFT_ID).size()==1 and not mode.radio.freight_tag,"Safe after Sol never repeats the discovery")
	return true

func lift():
	if not await plot(Ash.LIFT_ID) or not fly_to(func():return run.map.area==Sector.ASH,160):
		return false
	var state = run.record
	check(state.seen(Sector.ASH) and mode.transit.lift and mode.transit.active(mode),"Descent marked from the first frame")
	check(run.pos==Ash.START and run.forge.plumes.size()==3 and run.forge.twins.size()==2,"Physical arrival under Cinder")
	tick(9)
	await capture("lift-down")
	tick(65)
	check(not mode.transit.active(mode),"Lift clears")
	await capture("west")
	tap(KEY_T)
	check(fly_to(func():return run.map.area==0,120),"Use recall below deck")
	tap(KEY_5)
	check(panel.panel=="jumps" and panel.destinations()==[1,2,3,4,5,7] and panel.selected==5,"Temporary beacon skips undiscovered Saltglass")
	await capture("beacon")
	tap(KEY_ENTER)
	check(run.map.area==Sector.ASH and mode.anchor.is_empty() and run.pos==Ash.START,"Return to the exact lower-deck beacon")
	tick(55)
	if not await plot("7/exit") or not fly_to(func():return run.map.area==Sector.CINDER,100):
		return false
	check(run.pos==Ash.LIFT+Vector2.DOWN*162 and run.map.lift and run.map.seal,"West lift emerges beside the same south hold")
	check(mode.transit.lift and not mode.transit.reverse,"Ascend through the shaft")
	tick(12)
	await capture("lift-up")
	tick(37)
	await capture("lift-return")
	if not await plot(Ash.LIFT_ID) or not fly_to(func():return run.map.area==Sector.ASH,140):
		return false
	check(run.record.taken.has(Ash.SAFE) and not run.record.taken.has(Ash.RECORDING),"Repeated visit preserves the clue without granting a reward")
	return true

func drag(v):
	var ev = InputEventMouseMotion.new()
	ev.position = mode.CENTER+v.limit_length(240)
	ev.relative = ev.position-mode.mouse
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT
	game._input(ev)

func helm(down):
	var ev = InputEventMouseButton.new()
	ev.position = mode.CENTER if down else mode.mouse
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = down
	game._input(ev)

# Cross the moving wire by hand using only a mouse drag and the dash key.
func fly_pair(f,time):
	if run.record.enlisted() and run.wing_hp<=70 and not run.guard:
		tap(KEY_C)
	if f.solo<0 and f.link and run.dash<=0:
		var a = f.twins[0].pos
		var b = f.twins[1].pos
		var near = Geometry2D.get_closest_point_to_segment(run.pos,a,b)
		var delta = near-run.pos
		if delta.length()<=162 and delta.length()>1:
			drag(delta.normalized()*170)
			tap(KEY_SHIFT)
			return
		drag(delta)
	else:
		var center = f.twins[f.solo].pos if f.solo>=0 else (f.twins[0].pos+f.twins[1].pos)*.5
		var radius = 245 if f.solo>=0 else 98
		var target = center+Vector2.from_angle(time*1.73)*radius
		drag(target.clamp(Vector2(622,-820),Vector2(1840,820))-run.pos)
	if run.charge<=0 and (f.stun>0 or f.solo>=0) and run.nearest(run.pos,384):
		tap(KEY_Q)

func duel():
	var f = run.forge
	var state = run.record
	tick(63)
	if not await plot(Ash.id(0)):
		return false
	var thermals = 0
	for i in 610:
		if f.active or run.path.is_empty():
			break
		for h in f.plumes:
			var gap = h.pos.x-run.pos.x
			if gap>73 and gap<169 and h.live and run.dash<=0:
				tap(KEY_SHIFT)
				thermals += 1
		tick(1)
		frames += 1
		if i==76:
			await capture("crucible")
	if not f.active:
		return false
	var paid = game.gear.scrap
	var start = frames
	var cut = 0
	var raging = false
	var occlusion = [0,0,0,0]
	helm(true)
	for i in 3300:
		if f.won or run.map.area!=Sector.ASH or not f.active:
			break
		if i%4==0:
			fly_pair(f,i/60.0)
		tick(1)
		frames += 1
		if f.active:
			var delta = mode.offset()
			var boxes = [panel.LOCAL_MAP,Rect2(25,108,235,99),panel.loot.AREA,mode.radio.LINK]
			var hidden = [panel.flagship.hide_map>0,panel.flagship.lower_wing>0,
				not panel.loot.left or panel.loot.obscured>0,not mode.radio.left or mode.radio.obscured>0]
			for j in boxes.size():
				if panel.Foundry.danger(run,delta,boxes[j]):
					occlusion[j] += 1
					check(hidden[j],"HUD leaves a live wire visible in rectangle %d"%j)
		if i==40:
			await capture("waking")
		if f.link and not cut:
			await capture("wire")
			cut = -1
		if f.shorts>0 and cut<=0:
			cut = i+10
		if i==cut and i>0:
			await capture("shorted")
		if f.solo>=0 and not raging:
			raging = true
			check(run.map.objective().contains(Ash.PAIR[f.solo]),"Track the survivor by name")
			await capture("enraged")
		if f.reel and f.reel.live:
			await capture("reel")
	helm(false)
	print("Combat overlap frames    map, wing, loot, radio   ",occlusion)
	print("Casting bay   %.2fs   %d furnace dashes   %d shorts   %d attacks    %d hull   %d wing"%[(frames-start)/60.0,thermals,f.shorts,f.cue,run.hull,run.wing_hp])
	if not f.won or not f.salvage:
		return false
	check(f.shorts>0 and raging,"Short the shield and fight the remaining twin")
	check(game.gear.scrap>=paid+180 and state.taken.has(Ash.RECORDING),"Both the tape and the twin reward")
	check(Ash.won(state) and not state.evidence(0),"Optional tape never replaces mandatory logs")
	check(Foundry.fitted(f.salvage) and game.gear.locate(f.salvage)>=0,"Real Bellwire collected")
	tick(25)
	await capture("victory")
	tap(KEY_I)
	check(panel.panel=="stash" and is_same(game.gear.at(panel.address(panel.selected)),f.salvage),"Inspect the actual drop")
	check(panel.mounts.chip_note(game.gear,f.salvage,null).begins_with("Storm    0 → 1"),"Pinned items still disclose the fitted chip")
	await capture("bellwire")
	tap(KEY_ENTER)
	tap(KEY_ESCAPE)
	check(game.gear.supports.has(f.salvage),"Actual Bellwire fitted")
	var saved = Gear.new()
	check(saved.restore(path) and saved.arcade.taken.has(Ash.RECORDING) and saved.supports.any(Foundry.fitted),"Reward survives a reload")
	return true

func collect_gallery(key):
	var gear = game.gear
	var paid = gear.scrap
	if not await plot(key) or not fly_to(func():return run.record.taken.has(key),1020):
		return false
	var item = panel.loot.drop
	check(gear.scrap>=paid+21 and item==Ash.crate(gear,key),"Guaranteed locker and scrap")
	tap(KEY_I)
	check(panel.panel=="stash" and is_same(gear.at(panel.address(panel.selected)),item),"Inspect the selected locker item")
	var preview = panel.Fit.project(gear,item,panel.destination(item))
	var progress = panel.mounts.chip_note(gear,item,preview.old)
	check(progress.contains("1 → 2" if key==Ash.NORTH else "2 → 3") and progress.ends_with("+12% fire rate at 3"),"Show progress on both pieces")
	await capture("aegis" if key==Ash.NORTH else "emitter")
	tap(KEY_ENTER)
	check(gear.stats()==preview.after and run.stats==preview.after,"Projected total becomes the live ship")
	check(not panel.mounts.chip_note(gear,item,item).contains("→"),"Exchanging the same chip never claims progress")
	if key==Ash.SOUTH:
		check(panel.feedback.begins_with("Storm ×3"),"The third chip explains the bonus")
		await capture("storm")
	tap(KEY_ESCAPE)
	return true

func galleries():
	if not await collect_gallery(Ash.NORTH) or not await collect_gallery(Ash.SOUTH):
		return false
	var gear = game.gear
	var parts = (gear.equipped+gear.supports).duplicate(true)
	print("Bellwire    ",arcs," gallery hits")
	check(gear.Loadouts.counts(parts)[2]==3,"Both lockers and Bellwire form a set")
	parts[4].erase("chip")
	var two = gear.stats_for(parts)
	check(run.stats[2]==two[2]+2 and run.stats[3]==two[3]+12,"Three Storm chips add the advertised fire rate and critical chance")
	run.cooldown[0] = 0
	run.weapons(game,0,Vector2.RIGHT,true)
	check(is_equal_approx(run.cooldown[0],.295/(1+.01*run.stats[3])),"Live Arc emitter uses the Storm bonus")
	var pilot = Gear.new()
	check(pilot.restore(path) and pilot.stats()==gear.stats() and pilot.supports.any(Foundry.fitted),"Reload the complete set")
	print("Storm   %d crit   +%d rate   %.1f ms Arc cooldown"%[run.stats[2],run.stats[3],1000*run.cooldown[0]])
	if not await plot("7/exit") or not fly_to(func():return run.map.area==Sector.CINDER,740):
		return false
	tick(60)
	if not await plot(Ash.LIFT_ID) or not fly_to(func():return run.map.area==Sector.ASH,130):
		return false
	check(run.forge.won and not run.forge.salvage and run.map.sites.size()==1,"Neither locker nor press rewards repeat")
	return true

func route_valid(map,start,goal):
	var points = map.route(start,goal)
	if points.is_empty() or not points.back().is_equal_approx(goal):
		return false
	for p in points:
		if not map.clear_ray(start,p,21):
			return false
		start = p
		segment_count += 1
	return true

func briefings():
	var state = Record.new()
	var guide = panel.report
	check(guide.departure(state)==1,"First launch goes to Picket Drift")
	state.visited |= 1<<1
	for k in [2,3,5]:
		if k==5:
			check(guide.departure(state)==1 and guide.orders(state).contains("north gate"),"First Crown crossing is in Picket Drift")
			state.visited |= 1<<4
			check(guide.departure(state)==4 and guide.orders(state).contains("Pell"),"Aboard Crown Reach before Pell")
			state.taken["4/officer"] = true
			check(guide.departure(state)==4 and guide.orders(state).contains("High Court"),"High Court opens via Crown Reach")
		state.visited |= 1<<k
		check(guide.departure(state)==k,"Visited unfinished ship is the suggested destination")
		var area = str(k)
		var orders = guide.briefing(state,k)
		check(" ".join(orders).contains(Sector.OFFICERS[k]),"Sealed bridge still needs an officer")
		state.taken[area+"/officer"] = true
		check(guide.briefing(state,k)[1].contains(Sector.BOSSES[k]),"Officer defeated points pilot at the commander")
		state.taken[area+"/boss"] = true
		check(guide.briefing(state,k)[0].contains("witness"),"Outstanding rescue")
		state.taken[area+"/witness"] = true
		check(guide.briefing(state,k)[1].contains("stargates"),"Completed freighter leads to scrolling missions")
		match k:
			2: check(guide.briefing(state,1)[1].contains("Blue Mercy"),"Other freighter is next")
			3: check(guide.briefing(state,1)[1].contains("Crown Reach"),"Both logs point north")
			5: check(guide.briefing(state,1)[0].contains("broadcast"),"No repeat warrant orders")
		for zone in range(1,8):
			for line in guide.briefing(state,zone):
				check(panel.font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x<=550,"Fit destination brief "+line)
			check(panel.font.get_string_size(guide.path_hint(state,zone),HORIZONTAL_ALIGNMENT_LEFT,-1,18).x<788,"Fit waypoint approach")
	check(state.next_case() and guide.briefing(state,1)[0].begins_with("Gold"),"New warrant resets route advice")
	check(guide.departure(state)==1 and guide.orders(state).contains("Picket Drift"),"New warrant resets the launch suggestion")

func geometry():
	var state = Record.new()
	var map = Sector.new()
	check(not state.unlocked(Sector.ASH),"No lift before a shipping clue")
	map.build(Sector.REACH,state)
	check(map.sites.any(func(s):return s.id=="4/cache/3" and s.pos==Vector2(-260,710)),"Existing patrol lockers keep their IDs")
	map.build(Sector.CINDER,state)
	check(not map.lift and map.sites.size()==5,"No extra objectives before discovery")
	check(map.sites.any(func(s):return s.title=="Officer's safe" and s.id==Ash.SAFE),"Original shipping locker identifier")
	state.taken[Ash.SAFE] = true
	check(map.check_lift() and not map.check_lift(),"Opening the safe reveals the lift once in the live map")
	state.taken.clear()
	for cycle in 128:
		state.cycle = cycle
		state.taken.clear()
		state.taken[Ash.WITNESS if cycle%2 else Ash.SAFE] = true
		map.build(Sector.CINDER,state)
		check(map.lift and map.sites.filter(func(s):return s.kind=="lift" and s.id==Ash.LIFT_ID).size()==1,"One marked lift for either clue")
		check(map.passable(Ash.LIFT,125) and map.passable(Ash.LIFT+Vector2.DOWN*162,25),"Lift and return point clear the deck")
		check(map.seal and route_valid(map,Sector.START[2],Ash.LIFT),"Reach the lift before Locke on warrant %d"%cycle)
		check(route_valid(map,Ash.LIFT,Sector.CELLS[2]),"Reach Sol after unsealing the safe")
		check(route_valid(map,Ash.LIFT+Vector2.DOWN*162,Sector.LOCKS[2]),"Resume main investigation")
		var restored = state.decode(state.encode())
		check(restored.unlocked(Ash.ZONE) and not restored.seen(Ash.ZONE),"Clue persists without awarding a visit")
	map.build(Sector.ASH,state)
	check(map.sites.size()==3 and map.sites[0].id=="7/exit" and map.sites[0].to==2,"Lift, two gallery lockers")
	check(map.route(Ash.START,Ash.CENTER)==[Ash.CENTER],"Direct hot crossing")
	check(not map.inside() and not map.seal and not map.check_lift(),"No extra bridge seal, duplicate exit or witnesses")
	for i in 15:
		var src = map.paths.get_point_position(i)
		check(map.passable(src,85),"Free passage at room center %d"%i)
		for j in 15:
			check(route_valid(map,src,map.paths.get_point_position(j)),"Deck room %d to %d"%[i,j])
		for site in map.sites:
			check(route_valid(map,src,site.pos),"Point approach to "+site.title)
	for k in 2:
		var sign_y = -1 if not k else 1
		check(not map.clear_ray(Vector2.ZERO,Ash.CACHE[k]),"Solid gallery ceiling")
		check(map.clear_ray(Vector2(-1600,640*sign_y),Vector2(1600,640*sign_y),100),"Clear passage through gallery")
		check(route_valid(map,Ash.CACHE[k],Ash.EXIT),"Return path from gallery")
		# A plotted detour via a locker must stay out of the live crossing.
		for leg in [[Ash.START,Ash.CACHE[k]],[Ash.CACHE[k],Ash.CENTER]]:
			var start = leg[0]
			for stop in map.route(start,leg[1]):
				check(not Geometry2D.segment_intersects_segment(start,stop,Vector2(-990,0),Vector2(260,0)),"A detour avoids the plumes")
				start = stop
	check(map.clear_ray(Vector2(590,-788),Vector2(1710,782),85),"Open east chamber")
	state.visited |= 1<<Sector.ASH
	state.taken[Ash.id(1)] = true
	var save = state.encode()
	var snapshot = Record.decode(save)
	check(snapshot.seen(Sector.ASH) and not Ash.won(snapshot),"Surviving twin preserved")
	snapshot.taken[Ash.id(0)] = true
	check(Ash.won(snapshot),"Both kills required")
	snapshot.taken["5/boss"] = true
	check(snapshot.next_case() and not snapshot.unlocked(Sector.ASH) and not snapshot.seen(Sector.ASH),"A new warrant hides the lift again")
	save.visited = 256
	check(not Record.decode(save),"Reject unknown destinations")
	print("Foundry navigation   ",segment_count," flight segments")

func test():
	geometry()
	seed(727)
	path = "user://foundry-%d.json"%Time.get_ticks_usec()
	boot()
	briefings()
	if await depart():
		if await lift():
			if await duel():
				check(await galleries(),"Fit the Storm set and revisit the Foundry")
			else:
				check(false,"Defeat the two ships with a new pilot")
		else:
			check(false,"Fly down, recall, return and descend again")
	else:
		check(false,"Reach Black Foundry by opening a safe in a new game")
	game.stop_audio()
	game.free()
	seed(727)
	frames = 0
	path = "user://sol-%d.json"%Time.get_ticks_usec()
	boot()
	check(await sol(),"Rescue Dockhand Sol and descend before opening the safe")
	game.stop_audio()
	game.free()
	print("%d of %d lower deck checks passed"%[checks-failures,checks])
	quit(1 if failures else 0)
