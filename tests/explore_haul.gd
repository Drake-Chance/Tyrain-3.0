extends "res://tests/explore_detour.gd"

# A single pilot can walk away from the first Rift and reach the convoy
# by following their investigation. No granted flight victories or loot.
const Freight = preload("res://world/freight.gd")
const Hardware = preload("res://world/hardware.gd")

func checkpoint(_stage):
	pass

func play():
	for key in [KEY_ENTER,KEY_ENTER,KEY_1,KEY_ENTER,KEY_ESCAPE,KEY_4,KEY_ENTER,KEY_ESCAPE,KEY_5,KEY_ENTER]:
		tap(key)
	var gear = game.gear
	check(run.map.area==1 and not run.convoy.hauler,"Fresh pilot has a clear launch site")
	check(not panel.freight_signal(1) and not panel.freight_signal(4),"Do not tease locked or unreached targets")
	check(transit(2),"Reach the Maru")
	check(drive(Sector.LOCKS[2],run.map.officer()),"Take the bridge key")
	check(drive(Vector2(1600,0),run.map.boss()) and panel.panel=="evidence","Read the forged order")
	tap(KEY_T)
	check(panel.panel=="jumps" and panel.freight_signal(1),"The port chart now advertises a convoy")
	await checkpoint("signal")
	tap(KEY_1)
	tap(KEY_ENTER)
	var c = run.convoy
	check(run.map.area==1 and c.hauler and not run.record.lantern.called(1),"First log unlocks the freight route without a scrolling mission")
	if not c.hauler:
		return
	tap(KEY_TAB)
	var target = panel.chart.pins.filter(func(p):return p.id==c.hauler.id).front()
	aim_at_contact(target)
	check(panel.chart.freight_target()==c.hauler,"Select the moving freighter on the map")
	var quote = Freight.preview(gear,1)
	await checkpoint("map")
	tap(KEY_ENTER)
	check(c.tracked and run.path,"Intercept the moving target")
	var stages = {}
	var in_cone = 0
	var started = -1
	var seen = false
	for frame in 2200:
		if c.claimed or panel.panel!="":
			break
		if c.active:
			seen = seen or mode.radio.cargo_seen
			if started<0:
				started = frame
			if not stages.has("chase") and c.exposed and frame-started>21:
				await checkpoint("chase")
				stages.chase = true
			if not stages.has("drive") and c.disabled==1 and c.exposed:
				await checkpoint("drive")
				stages.drive = true
			if not stages.has("board") and c.progress>.5:
				await checkpoint("board")
				stages.board = true
			if c.exposed:
				in_cone += 1
		if run.charge<=0 and run.shield<24:
			tap(KEY_Q)
		tick(1)
	check(c.claimed and c.progress==1 and c.disabled==2 and in_cone>30,"Both drives can be disabled and the cargo transferred")
	check(seen and stages.size()==3,"The crew and three visible transitions tell the story")
	if not c.claimed:
		print("Ended at ",run.pos," area ",run.map.area," panel ",panel.panel," hull ",run.hull)
		return
	check(run.map.sites.any(func(site):return site.kind=="descent"),"The descent is charted on the same tick as the cargo transfer")
	tick(25)
	check(not panel.freight_signal(1),"Claimed convoys are no longer advertised")
	await checkpoint("secured")
	var part = c.salvage
	check(part and part.locked and part.freight==1 and part.level==quote.level and gear.title(part)=="Wake coil","First legendary part is pinned at the charted level")
	check(is_same(panel.loot.drop,part),"Receipt keeps the exact roll")
	tap(KEY_I)
	check(panel.panel=="stash" and is_same(gear.at(panel.address(panel.selected)),part),"Open the correct legendary part in Cargo")
	await checkpoint("reward")
	tap(KEY_ENTER)
	check(is_same(gear.at(38),part) and run.stats==gear.stats(),"Install on the active ship")
	check(game.ship_ui.visible and is_same(game.ship_ui.fitted(),part),"Equipping keeps the new thruster in view")
	await checkpoint("outfit")
	tap(KEY_ESCAPE)
	check(panel.panel=="" and gear.legendary(6),"Ship goes back to the chase area")
	tap(KEY_SHIFT)
	check(is_equal_approx(run.dash,run.Hull.DASH[gear.airframe]*.5),"The Wake coil halves dash cooldown")
	tick(5)
	await checkpoint("dash")
	mode.g.persist()
	var save = Gear.new()
	check(save.restore(path) and save.arcade.taken.has("1/convoy") and save.equipped[6].freight==1 and save.equipped[6].locked,"Freight, pin and claim persist together")
	print("First haul   %d ticks behind the engines   %.0f hull   %d scrap    Lv %d"%[in_cone,run.hull,gear.scrap,part.level])

func storage():
	var gear = game.gear
	for zone in [1,4]:
		var sample = Freight.item(zone)
		var slot = sample.slot
		check(Freight.valid(sample) and gear.PERKS[slot]==Freight.effect(zone),"Preview matches the legendary effect")
		for key in ["relic","signature","bounty","living","crown","affix","vault","model","slot","tier","level","freight"]:
			var bad = sample.duplicate(true)
			bad[key] = 0
			check(not Freight.valid(bad),"Invalid "+key+" cannot impersonate a convoy reward")
		gear.equipped[slot].level = 10
		check(Freight.preview(gear,zone).level==7,"Veteran cargo preview accounts for fitted equipment")
	check(Hardware.exhaust(Freight.item(1),0)!=Hardware.exhaust(gear.roll(6,3,2),0),"Recovered drive has its own trail")
	mode.arrive(4)
	var c = run.convoy
	while gear.free_slot()>=0:
		gear.collect(gear.roll(0,0))
	var prior = gear.scrap
	c.stage = c.BOARD
	c.claim(run,game)
	c.claim(run,game)
	check(gear.scrap-prior==175 and gear.pending_rewards.size()==1,"Overflow queues a single reward")
	check(is_same(c.salvage,gear.pending_rewards[0]) and c.salvage.freight==4 and c.salvage.level==7,"Resonance core pays the projected level")
	var loaded = Gear.new()
	check(loaded.restore(path) and loaded.pending_rewards.size()==1 and loaded.arcade.taken.has("4/convoy"),"Full bays keep their prize on reload")
	check(loaded.salvage(loaded.RESERVE) and loaded.reserve[0].freight==4 and loaded.pending_rewards.is_empty(),"Freeing a slot delivers the actual prize")
	mode.arrive(4)
	check(not run.convoy.hauler,"A cleared route cannot repay")
	run.record.taken["5/boss"] = true
	check(run.record.next_case(),"The next warrant refreshes opportunities")
	mode.arrive(4)
	prior = gear.scrap
	run.convoy.stage = run.convoy.BOARD
	run.convoy.claim(run,game)
	check(gear.scrap-prior==175 and not run.convoy.salvage.locked,"Repeat copies leave room for player salvage choices")

func test():
	seed(727)
	path = "user://intercept-%d.json"%Time.get_ticks_usec()
	boot()
	await play()
	if not failures:
		storage()
	game.stop_audio()
	game.free()
	for file in [path,path+".new"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	print("%d of %d recovery flight checks passed"%[checks-failures,checks])
	quit(int(failures>0))
