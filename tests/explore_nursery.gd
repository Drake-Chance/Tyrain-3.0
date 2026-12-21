extends "res://tests/expedition.gd"

# This fixture resumes a deserted coastline. The complete, uninterrupted
# campaign pilot in explore_saltglass covers the route to the nursery.
const Tide = preload("res://world/tide.gd")
const Brine = preload("res://world/brine.gd")

func reload_coast():
	game.stop_audio()
	game.free()
	boot()
	tap(KEY_ENTER)
	check(run.map.area==Sector.PORT and panel.panel=="","Resume in a safe harbor")
	tap(KEY_5)
	check(panel.count()==6,"The sixth warp survives reload")
	tap(KEY_6)
	tap(KEY_ENTER)
	check(run.map.area==Sector.SALT,"Fly directly to Saltglass")
	check(run.tide.sites.all(func(e):return e==null),"The cleared installations stay offline")
	check(not mode.brine.carried and not mode.brine.part,"No effects from a previous flight")

func radio_checks():
	var f = run.tide
	var radio = mode.radio
	f.active = true
	f.index = 1
	run.charge = 3.9
	radio.shore(mode)
	check(not radio.surfaced,"No unavailable interruption reminder")
	f.counters = 1
	f.exposed = 1.2
	radio.shore(mode)
	check(radio.surfaced and radio.text.contains("exposed") and not radio.text.contains("[Q]"),"React to a successful counter")
	radio.surfaced = false
	run.charge = 0
	f.counters = 0
	f.exposed = 0
	mode.controller = true
	radio.shore(mode)
	check(radio.text.contains("[X]"),"Controller hint available when Pulse is ready")
	mode.controller = false
	f.active = false

func checkpoints():
	for i in 4:
		run.record.taken[Tide.id(i)] = true
	mode.arrive(Sector.SALT)
	radio_checks()
	while game.gear.free_slot()>=0:
		game.gear.collect(game.gear.roll(1,1))
	game.persist()
	for i in 3:
		reload_coast()
		check(Brine.count(run.record)==i and Brine.target(mode)==Brine.LIGHTS[i],"Resume from the correct light")
		run.pos = Brine.LIGHTS[i]+Vector2.RIGHT*(Brine.RADIUS+1)
		mode.brine.advance(mode,.1)
		check(Brine.count(run.record)==i,"Near miss leaves the light alone")
		run.pos = Brine.LIGHTS[i]
		run.hull = 0
		mode.brine.advance(mode,.1)
		check(Brine.count(run.record)==i,"Defeat cannot bank a light")
		run.hull = 5
		run.shield = 1
		run.charge = 7
		run.dash = 2
		mode.brine.advance(mode,.1)
		check(Brine.count(run.record)==i+1 and mode.brine.carried==i+1,"Mark one light")
		if i==0:
			check(run.shield==run.stats[4] and run.charge>0,"First light restores only shield")
		if i==1:
			check(run.shield==1 and run.charge==0 and run.dash==0,"Second light readies both defenses")
		if i==2:
			check(panel.loot.queued and game.gear.pending_rewards.size()==1,"Full bays queue Molt jets")
		mode.brine.advance(mode,.1)
		check(Brine.count(run.record)==i+1,"Standing still cannot repeat the checkpoint")
	reload_coast()
	check(Brine.count(run.record)==3 and Brine.target(mode)==null,"Nest stays silent after reload")
	run.pos = Tide.NEST
	mode.brine.advance(mode,.1)
	var gear = game.gear
	check(gear.pending_rewards.size()==1,"One delivery across a cold restart")
	var slot = gear.cargo.find_custom(gear.can_recycle)
	check(slot>=0 and gear.salvage(slot),"Free one space")
	var item = gear.at(slot)
	check(item and item.slot==6 and item.living and item.locked and item.level>=6,"Recover the same protected jet model")
	check(not gear.salvage(slot) and gear.pending_rewards.is_empty(),"New arrival is protected")
	run.record.taken["5/boss"] = true
	check(run.record.next_case() and Brine.count(run.record)==0 and not run.record.seen(Sector.SALT),"Warrant resets the nursery and waypoint")
	check(is_same(gear.at(slot),item),"New warrant keeps the reward")
	var known = 1 | (1<<Sector.CINDER) | (1<<Sector.SALT) | (1<<Sector.ASH)
	var restored = Record.decode({"visited":known})
	check(restored and restored.seen(Sector.SALT) and restored.seen(Sector.ASH),"Both optional areas retain their discovery bits")
	check(not Record.decode({"visited":known | (1<<Sector.NAMES.size())}),"Reject out-of-range discovery bits")

func test():
	seed(742)
	path = "user://nursery-%d.json"%Time.get_ticks_usec()
	boot()
	tap(KEY_ENTER)
	tap(KEY_ENTER)
	checkpoints()
	game.stop_audio()
	game.free()
	for p in [path,path+".new",path+".bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	print("%d of %d nursery checks passed"%[checks-failures,checks])
	quit(int(failures>0))
