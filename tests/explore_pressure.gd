extends "res://tests/explore_bridge.gd"

# Repeat a real post-Rift loadout without shipping any saved pilot files.
# The default run is a fast smoke test. Pass -- study for all three seeds,
# both flight paths and three difficulties. Each case starts at full hull.
const BASES = [11,18,10,21,46,39,69,99,12,12,15]
const MODS = [{"3":6,"5":9},{},{"0":3},{"5":17,"7":28},{"0":3},{},{"7":42},{},{},{},{}]
const SEEDS = [727,1799,7795]
enum {EMPTY, BONUS, LINK, CAST}

func kit(loadout):
	gear = Gear.new()
	gear.initial(false)
	gear.move_item(0,32)
	gear.arcade.enter(gear)
	gear.arcade.hire(gear,0)
	gear.arcade.service.xp[0] = 12
	gear.arcade.service.flights[0] = 1
	gear.scrap = 1399
	gear.builds.stock = [2,2,2,1]
	var parts = gear.equipped+gear.supports
	for i in parts.size():
		parts[i].level = 7
		parts[i].xp = 241
		parts[i].mods = MODS[i].duplicate()
		parts[i].base = BASES[i]
	if loadout!=EMPTY:
		# Move Ember from targeting to the main gun. The same bonuses
		# can now trigger Arc flash when the missile connects as well.
		var ember = 2 if loadout==BONUS else 0
		for i in 7:
			check(gear.builds.install(gear,32+i,0 if i==ember else 2),"Installed without a loaner")
		check(gear.scrap==959,"One common cost for all socketed builds")

func battle(area,loadout,moving,number,react=false):
	kit(loadout)
	seed(number)
	gear.arcade.taken["%d/officer"%area] = true
	run = Battle.new()
	run.arrive(self,0)
	run.arrive(self,area,CENTER+Vector2.LEFT*320)
	run.enemies = run.enemies.filter(func(e):return e.boss)
	run.scenery.clear()
	run.invincible = 0
	fight = run.bridge
	check(run.stats[5]==200 and run.stats[4]==94,"Same hull and shield")
	check(run.links.enabled==(loadout>=LINK),"Only the weapon pair triggers a link")
	var elapsed = 0
	var lap = 0
	var low = run.shield
	var low_hull = run.hull
	var contacts = 0
	var damage = 0.0
	var second = false
	for frame in 3600:
		if run.hull<=0 or fight.won:
			break
		if moving and run.blink<=0 and run.path.is_empty():
			run.path = run.map.route(run.pos,CENTER+ORBIT[lap%4])
			lap += 1
		if run.charge<=0 and run.nearest(run.pos,300):
			run.pulse(self)
		if fight.active:
			if loadout==CAST and elapsed==14:
				check(run.special.activate(run,self),"Cast Thunderhead")
			elapsed += 1
		var mine = fight.mine
		if react and mine.live() and run.dash<=0 and run.pos.distance_to(mine.pos)<=140:
			var dr = run.pos.direction_to(mine.pos)
			run.boost(self,dr)
		var before = run.shield+run.hull
		tick(1,Vector2.ZERO,true)
		low = minf(low,run.shield)
		low_hull = minf(low_hull,run.hull)
		var loss = before-(run.shield+run.hull)
		if loss>0:
			contacts += 1
			damage += loss
		second = second or fight.stage==2
	check(elapsed>0 and (fight.won or run.hull<=0),"An encounter reaches a conclusion")
	check(not fight.won or second,"Victory includes the second phase")
	check((run.links.counts[1]>0)==(loadout>=LINK),"Arc flash requires different weapon colors")
	check(run.special.trigger==int(loadout==CAST),"Only the active trial uses Thunderhead")
	print("CASE ",area," ",difficulty," ",loadout," ",int(moving)," ",contacts," ",roundi(damage)," ",roundi(low)," ",roundi(low_hull)," ",roundi(run.wing_hp)," ",int(fight.won)," ",elapsed," ",number," ",fight.cue," ",fight.mine.laid," ",fight.mine.hits," ",fight.mine.broken)
	saves.clear()

func _initialize():
	var react = "dash" in OS.get_cmdline_user_args()
	var study = react or "study" in OS.get_cmdline_user_args()
	print("CASE deck difficulty fit orbit hits damage low_shield low_hull wing won frames seed orders laid hits returned")
	for area in [2,3,5]:
		for grade in [1,2,3] if study else [1]:
			difficulty = grade
			for move in [false,true] if study and not react else [true]:
				for loadout in range(4) if move and grade==1 and not react else [EMPTY,CAST]:
					for n in SEEDS if study else [SEEDS[0]]:
						battle(area,loadout,move,n,react)
	print("%d of %d bridge loadout checks passed"%[checks-failures,checks])
	quit(int(failures>0))
