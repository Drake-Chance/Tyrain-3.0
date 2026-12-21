extends "res://tests/explore_bearing.gd"

const Ash = preload("res://world/ash.gd")
const Fit = preload("res://ui/fit_preview.gd")
const Loot = preload("res://world/foundry_loot.gd")
const Wire = preload("res://world/bellwire.gd")

func reward():
	var gear = Gear.new()
	gear.initial(false)
	var before = gear.stats()
	seed(7601)
	var roll = randi()
	seed(7601)
	var item = Loot.reward(gear)
	var copy = Loot.reward(gear)
	check(item==copy and randi()==roll and gear.stats()==before and gear.locate(item)<0,"Chart preview spends no roll or inventory slot")
	copy.mods["3"] = 99
	check(item.mods==Loot.BONUSES and Loot.reward(gear)==item,"Every receipt owns independent modifiers")
	check(gear.title(item)=="Bellwire" and item.slot==8 and item.model==2 and item.tier==3,"Named legendary fits a sidekick mount")
	check(item.locked and item.level==6 and item.chip==2 and not gear.can_recycle(item),"Pinned level six drop comes with Storm")
	check(Loot.reach(gear,item)==332 and Loot.damage(gear,item,0)==48,"First discharge and reach match the inspection card")
	check(not Loot.fitted(gear.roll(8,3,2)) and Loot.source(gear)<0,"Ordinary Prism has no wire")
	gear.supports[1].level = 9
	check(Loot.reward(gear).level==7,"Loot floor sees the other wing")

func inventory():
	var gear = Gear.new()
	gear.initial(false)
	gear.scrap = 5000
	gear.spores = 6
	var item = Loot.reward(gear)
	gear.supports[0] = item
	var balance = gear.builds.stock[2]
	check(gear.builds.install(gear,Gear.SUPPORT,-1) and not item.has("chip") and gear.builds.stock[2]==balance+1,"Storm chip comes out without destroying Bellwire")
	check(gear.builds.install(gear,Gear.SUPPORT,0) and Loot.source(gear)==0,"Replacing the socket preserves the dash attack")
	check(Gear.Tune.install(gear,item,3,2,1) and gear.bonuses(item)[3]==0,"Tuning uses ordinary bonus slots")
	var reach = Loot.reach(gear,item)
	var damage = Loot.damage(gear,item,0)
	gear.add_xp(item,20000)
	item.mastery = 1
	check(item.level==10 and Loot.damage(gear,item,0)>damage and Loot.reach(gear,item)>reach,"Training improves damage and reach")
	gear.builds.assign(gear,1)
	var copy = Gear.new()
	check(gear.save_game(path) and copy.restore(path) and copy.builds.current(copy,1),"Mastered loadout restored by address")
	var restored = copy.supports[0]
	check(restored==item and restored.chip==0 and Loot.source(copy)==0 and copy.stats()==gear.stats(),"Modified specimen survives save and reload")
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	var original = data.supports[0]
	for change in [{"bellwire":false},{"bellwire":1},{"level":5},{"level":11},{"xp":1},{"slot":9},{"model":0},{"tier":1},
		{"base":18},{"base":17.5},{"mods":{"3":5.5,"6":18}},{"mods":{"6":18}},{"chip":4},{"mastery":5},{"tune":{}},
		{"locked":1},{"bounty":1},{"freight":1},{"relic":0},{"razor":true},{"affix":0},{"living":true},{"vault":1}]:
		data.supports[0] = original.merged(change,true)
		var file = FileAccess.open(path,FileAccess.WRITE)
		file.store_string(JSON.stringify(data))
		file.close()
		check(not copy.restore(path) and is_same(restored,copy.supports[0]),"Reject mixed or malformed item atomically %s"%[change])
	DirAccess.remove_absolute(path)

func overflow():
	var gear = Gear.new()
	gear.initial(false)
	while gear.free_slot()>=0:
		gear.collect(gear.roll())
	gear.auto_salvage = 2
	var item = Loot.reward(gear)
	check(gear.collect(item) and gear.pending_rewards.size()==1,"A full ship queues the unique reward")
	var copy = Gear.new()
	check(gear.save_game(path) and copy.restore(path) and copy.pending_rewards==[item],"Delivery survives a full-bay reload")
	copy.put(0,null)
	copy.deliver_rewards()
	check(copy.pending_rewards.is_empty() and copy.cargo[0]==item,"Opening space delivers correctly")
	DirAccess.remove_absolute(path)

func chips():
	var gear = Gear.new()
	gear.initial(false)
	var parts = gear.equipped+gear.supports
	var ordinary = parts[8]
	for kind in Gear.Loadouts.NAMES.size():
		var item = Loot.reward(gear)
		item.chip = kind
		for i in 2:
			gear.equipped[i].chip = kind
			gear.equipped[i].level = 4
		var preview = Fit.project(gear,item,Gear.SUPPORT)
		var name = Gear.Loadouts.NAMES[kind]+" 3"
		var stat = Gear.Loadouts.BOOST[kind]
		var bonus = "%d%s %s"%[Gear.Loadouts.EXTRA[kind],Gear.UNITS[stat],Gear.STATS[stat].to_lower()]
		var note = Fit.breakpoint_note(preview)
		check(note.begins_with("Gain "+name) and note.ends_with("+"+bonus),"Explain "+name+" activation")
		check(panel.bold.get_string_size(note,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x<=363,"Single activation fits field comparison")
		var proposed = gear.equipped+gear.supports
		proposed[8] = item
		var report = game.refit.set_changes(gear.equipped+gear.supports,proposed)
		check(report.size()==1 and report[0]==[kind,true,bonus,name],"Outfit reports "+name)
		gear.supports[0] = item
		note = Fit.breakpoint_note(Fit.project(gear,ordinary,Gear.SUPPORT))
		check(note.begins_with("Lose "+name) and note.ends_with("−"+bonus),"Explain "+name+" loss")
		gear.supports[0] = ordinary
	# Lose a full power and a special while gaining a three-chip bonus.
	for i in 6:
		gear.equipped[i] = gear.graft(i)
		gear.equipped[i].level = 7
		gear.equipped[i].chip = 1
	for i in range(6,8):
		gear.equipped[i].level = 4
		gear.equipped[i].chip = 2
	var combined = Fit.breakpoint_note(Fit.project(gear,Ash.crate(gear,Ash.SOUTH),32))
	check(combined.contains("−Bloodroot") and combined.contains("−Mirror") and combined.contains("+Storm 3"),"Combined notice preserves full sets and six-chip changes")
	check(panel.bold.get_string_size(combined,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x<=363,"Combined notice fits field comparison")

func acquire():
	var gear = game.gear
	gear.arcade.enter(gear)
	mode.start()
	gear.equipped[0] = Ash.crate(gear,Ash.SOUTH)
	gear.equipped[4] = Ash.crate(gear,Ash.NORTH)
	mode.arrive(Ash.ZONE,Ash.CENTER)
	tick(3)
	run.hit(run.forge.twins[0],99999)
	tick(2)
	check(not run.forge.salvage and not run.record.taken.has(Ash.RECORDING),"First press drops no duplicate reward")
	run.hit(run.forge.twins[1],99999)
	tick(30)
	var item = run.forge.salvage
	check(run.record.taken.has(Ash.RECORDING) and gear.locate(item)>=0 and Loot.fitted(item),"Defeating both awards Bellwire with the recorder")
	check(is_same(panel.loot.drop,item) and panel.loot.detail(gear)==Loot.EFFECT,"Actual receipt shows how to use it")
	tap(KEY_I)
	check(panel.panel=="stash" and is_same(gear.at(panel.address(panel.selected)),item),"Inspect opens the exact item")
	var preview = Fit.project(gear,item,Gear.SUPPORT)
	check(preview.after[3]-preview.before[3]==17 and Fit.breakpoint_note(preview).contains("+12% fire rate"),"Two gallery parts and Bellwire give 12% Storm on top of the weapon's 5%")
	var bay = game.ship_ui
	check(bay.visible and is_same(item,bay.candidate[8]),"Compare uses the exact selected weapon")
	tap(KEY_F2)
	check(not game.drill.active and not bay.home(),"No safe training range inside the Foundry")
	tap(KEY_ESCAPE)
	mode.arrive(0)
	tap(KEY_I)
	click(bay.parts.cell(bay.index_of(gear.locate(item))).get_center())
	tap(KEY_F2)
	check(game.drill.comparison_mode() and Loot.source(game.gear)==0 and not is_same(game.gear,gear),"The firing range clones Bellwire")
	game.steer(1.0/60,Vector2.UP,true)
	check(game.bellwire.links.size()==3 and game.drill.damage==116,"Trial dash arcs between three range targets")
	tap(KEY_1)
	game.steer(1.0/60,Vector2.UP,true)
	check(not game.bellwire.links and game.drill.damage==0,"Comparing the original loadout clears the chain")
	tap(KEY_ESCAPE)
	check(bay.visible and is_same(game.gear,gear) and Loot.source(gear)<0,"Firing range cannot fit a part permanently")
	tap(KEY_E)
	check(is_same(gear.supports[0],item) and gear.stats()==preview.after,"Ship swaps the real weapon with the predicted stats")
	tap(KEY_ESCAPE)
	check(mode.visible and not panel.panel,"Equipping returns to flight")
	mode.arrive(Ash.ZONE,Ash.CENTER)
	tick(2)
	check(run.forge.won and not run.forge.salvage and run.forge.twins==[null,null],"Recorder and weapon cannot be farmed on reentry")

func arena(area=Sector.DRIFT,pos=Vector2.ZERO):
	mode.arrive(area,pos)
	run.enemies.clear()
	run.sparks.clear()
	run.dash = 0

func drone(pos):
	var e = run.spawn("sample/%d"%run.enemies.size(),pos,3)
	e.hp = 500
	e.max = 500
	return e

func links():
	return run.sparks.filter(func(s):return s.kind=="bellwire")

func emitters():
	var gear = run.gear
	var original = gear.supports[1]
	gear.supports[1] = Loot.reward(gear)
	arena()
	drone(Vector2(0,-205))
	for bearing in [Vector2.UP,Vector2.RIGHT,Vector2(-1,1).normalized()]:
		run.heading = bearing
		run.rounds.clear()
		run.cooldown.fill(10)
		run.cooldown[2] = 0
		run.cooldown[3] = 0
		run.weapons(game,.016,Vector2.UP,true)
		var shots = run.rounds.filter(func(b):return b.get("support") and b.fx=="arc")
		check(shots.size()==2,"Both fitted copies can fire ordinary Prism shots")
		for i in 2:
			var p = run.pos+Wire.mount(run,i).rotated(Vector2.UP.angle_to(bearing))
			check(shots[i].pos==p,"Wing %d fires at its displayed position"%i)
	gear.supports[1] = original
	run.cooldown.fill(0)

func combat():
	arena()
	var gear = run.gear
	var item = gear.supports[0]
	var sleeping = drone(Vector2(42,0))
	sleeping.dormant = true
	var locked = drone(Vector2(74,0))
	locked.locked = true
	var covered = drone(Vector2(97,0))
	covered.freight = true
	var targets = []
	for x in [165,371,578,680]:
		targets.append(drone(Vector2(x,0)))
	var origin = run.pos+Wire.mount(run,0).rotated(Vector2.UP.angle_to(run.heading))
	check(Wire.ready(game,run)==0 and not links(),"Ready prongs forecast a legal shot without spending it")
	run.boost(game,Vector2.RIGHT)
	var arcs = links()
	check(Wire.ready(game,run)<0,"Prongs immediately dim on cooldown")
	check(arcs.size()==3 and arcs[0].pos==origin,"Free flight arcs start at the visible emitter")
	for i in 3:
		check(arcs[i].end==targets[i].pos and targets[i].hp==500-Loot.damage(gear,item,i),"Exact damage and order for jump %d"%i)
	check(targets[3].hp==500 and sleeping.hp==500 and locked.hp==500 and covered.hp==500,"No fourth target or incidental dormant, locked or armored hit")
	run.boost(game,Vector2.LEFT)
	check(links().size()==3 and targets[0].hp==500-Loot.damage(gear,item,0),"A dash on cooldown cannot arc a second time")
	arena()
	var second = Loot.reward(gear)
	gear.add_xp(second,20000)
	gear.supports[1] = second
	var solo = drone(Vector2(360,0))
	check(Wire.ready(game,run)==1,"Only the stronger emitter signals its longer reach")
	run.boost(game,Vector2.RIGHT)
	check(Loot.source(gear)==1 and links().size()==1 and solo.hp==500-Loot.damage(gear,second,0),"Strongest duplicate powers one single-target hit")
	gear.supports[1] = gear.roll(8,3,2)
	arena()
	var far = drone(Vector2(340,0))
	var radius = Loot.reach(gear,item)
	far.pos.x = radius
	check(Wire.ready(game,run)==0,"The exact displayed range lights the prongs")
	far.pos.x += .25
	check(Wire.ready(game,run)<0,"Leaving range dims the prongs on the same frame")
	run.boost(game,Vector2.RIGHT)
	check(not links() and far.hp==500,"Out-of-range dash does not spend a phantom hit")
	arena()
	drone(Vector2(0,-270))
	var blind = drone(Vector2(0,-485))
	run.boost(game,Vector2.UP)
	check(links().size()==1 and blind.hp==500,"Chain cannot wake a ship off the screen")
	arena()
	run.safe_entry = true
	drone(Vector2(0,-100))
	run.boost(game,Vector2.UP)
	check(not links(),"Quiet arrival is preserved")
	gear.supports[0] = null
	arena()
	drone(Vector2(0,-100))
	run.boost(game,Vector2.UP)
	check(not links(),"An ordinary Prism alone cannot cast")
	gear.supports[0] = item
	arena()
	drone(Vector2(0,-155))
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	check(links().size()==1,"Controller dash fires the same weapon")
	arena()
	drone(Vector2(0,-155))
	tap(KEY_SHIFT)
	check(links().size()==1,"Keyboard dash fires the same weapon")

func bulkheads():
	arena(Ash.ZONE,Vector2(-1300,0))
	var a = drone(Vector2(-1255,200))
	var b = drone(Vector2(-1095,170))
	var c = drone(Vector2(-1095,280))
	check(run.map.clear_ray(run.pos,b.pos,6) and not run.map.clear_ray(a.pos,b.pos,9) and not run.map.clear_ray(run.pos,c.pos,6),"Fixture straddles an open door and a solid wall")
	a.dormant = true
	b.locked = true
	check(Wire.ready(game,run)<0,"Sleeping, locked and hidden enemies cannot light the prongs")
	a.dormant = false
	b.locked = false
	run.boost(game,Vector2.RIGHT)
	check(links().size()==1 and a.hp<500 and b.hp==500 and c.hp==500,"A jump cannot cut the corner or cross a wall")
	run.pos = Vector2(-1252,203)
	run.heading = Vector2.UP
	var mount = Wire.mount(run,1)
	check(mount.length()<60 and run.map.passable(run.pos+mount,14),"Sidekick retracts when a wall blocks its mount")

func heavy(p,kind="heavy"):
	var e = game.spawn_enemy(kind,p.x)
	e.pos = p
	e.hp = 500
	e.max = 500
	return e

func gate():
	mode.arrive(Sector.DRIFT,run.record.gates.get_site("0").pos)
	mode.interact(run.map.closest(run.pos))
	tap(KEY_ENTER)
	check(game.flying and game.trip.active(),"The fitted weapon travels into a real Rift flight")
	game.missile_timer = 60
	var sealed = heavy(Vector2(718,601))
	var armor = heavy(Vector2(725,649),"engine")
	game.vault.core = sealed
	game.vault.seals.append(armor)
	check(Wire.ready(game)<0,"Seals and armor alone cannot trigger the gate cue")
	var targets = [heavy(Vector2(560,532)),heavy(Vector2(703,379)),heavy(Vector2(832,240))]
	var origin = game.support.position[0]
	check(Wire.ready(game)==0 and not game.bellwire.links,"Gate cue follows the equipped wing")
	game.point_ship(Vector2(1000,650))
	game.controls.dash_requested = true
	tick(1)
	var arcs = game.bellwire.links
	check(Wire.ready(game)<0,"A gate discharge extinguishes the cue")
	check(arcs.size()==3 and arcs[0][0]==origin,"Pointer dash triggers the three gate arcs at the fitted wing")
	check(sealed.hp==500 and armor.hp==500,"Seals and frontal train armor reject the arc")
	var dealt = 0
	for i in 3:
		var damage = Loot.damage(game.gear,game.gear.supports[0],i)
		dealt += damage
		check(targets[i].hp==500-damage,"Gate damage step %d"%i)
	check(game.recorder.session.damage[game.Logbook.LEFT]==dealt,"Damage log assigns wire hits to the fitted wing")
	game.update_effects(.38)
	check(not arcs,"Gate effect expires cleanly")
	game.enemies.clear()
	game.vault.seals.clear()
	game.dash = 0
	game.pilot = Vector2(700,222)
	var hidden = heavy(Vector2(700,72))
	game.steer(1.0/60,Vector2.RIGHT,true)
	check(not arcs and hidden.hp==500,"No gate arc above the visible field")
	game.finish(false)
	game.trip.resume()
	check(mode.visible and Loot.source(run.gear)==0,"Gate failure returns equipment intact")

func test():
	seed(7601)
	path = "user://bellwire-%d.json"%Time.get_ticks_usec()
	reward()
	inventory()
	overflow()
	boot()
	game.options.values.difficulty = 1
	game.options.values.mouse = true
	game.options.values.auto_fire = false
	chips()
	acquire()
	emitters()
	combat()
	bulkheads()
	gate()
	game.free()
	DirAccess.remove_absolute(path)
	print("%d of %d Bellwire checks passed"%[checks-failures,checks])
	quit(int(failures>0))
