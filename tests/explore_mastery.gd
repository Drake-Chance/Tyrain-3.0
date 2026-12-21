extends SceneTree

# Drive the real Explore weapon, damage, inventory and pickup paths. Disable
# random crits in the comparison cases so only the chosen power varies.
const Battle = preload("res://world/rogue_battle.gd")
const Sector = preload("res://world/rogue_map.gd")
const Gear = preload("res://gear.gd")
const Affix = preload("res://world/affixes.gd")
var gear
var run
var difficulty = 1
var options = {"values":{"damage_numbers":false}}
var checks = 0
var failures = 0
var sounds = []

func check(ok, message):
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func persist():
	pass

func sfx(key, _x = NAN, _ratio = 1.0):
	sounds.append(key)

func launch():
	run = Battle.new()
	run.arrive(self, Sector.PORT)
	run.arrive(self, Sector.DRIFT)
	run.safe_entry = false
	run.invincible = 0
	run.pos = Vector2.ZERO
	run.enemies.clear()
	run.spawn("drone", Vector2.UP*310, 3)
	run.stats[2] = 0
	sounds.clear()

func fresh():
	seed(727)
	gear = Gear.new()
	gear.initial(false)
	gear.arcade.enter(gear)
	launch()

func fit(index, branch, model = 0, tier = 2):
	var part = gear.roll(9 if index == 10 else mini(index, 8), tier, model)
	part.level = 10
	if branch >= 0:
		part.mastery = branch
	gear.put(gear.SUPPORT + index - 8 if index >= 8 else gear.CAPACITY + index, part)
	run.refresh()
	run.stats[2] = 0
	return part

func shoot(timer):
	run.rounds.clear()
	run.cooldown.fill(2.0)
	run.cooldown[timer] = 0
	run.weapons(self, 0.0, Vector2.ZERO, true)
	return run.rounds

func charge_burst():
	return shoot(0).filter(func(b): return b.has("charged"))

func flash(name):
	return run.sparks.any(func(s): return s.words.begins_with(name))

func gun():
	fresh()
	fit(0, -1)
	run.systems.tick(run, 10)
	check(charge_burst().is_empty(), "Ordinary guns do not fire unearned charges")
	var reload = run.cooldown[0]
	gear.equipped[0].mastery = 0
	run.refresh()
	shoot(0)
	check(is_equal_approx(run.cooldown[0], reload*.8) and flash("Rapid fire"), "Rapid fire accelerates the same gun")
	for model in 6:
		fresh()
		fit(0, 1, model)
		run.systems.tick(run, 5.72)
		check(charge_burst().is_empty(), "Wait for the last cell")
		run.systems.tick(run, .01)
		var shots = charge_burst()
		check(shots.size() == [1,2,17,1,7,8][model], "Charged shape for %s" % gear.PATTERNS[model])
		check(shots.all(func(b): return b.charged == model and b.primary), "Charged shot retains its source")
		check(flash("Heavy charge") and charge_burst().is_empty(), "One release per full bank")
	fresh()
	fit(0, 1)
	fit(3, 0)
	var systems = run.systems
	systems.tick(run, 5.73/1.4)
	run.enemies.clear()
	run.target = null
	shoot(0)
	check(systems.mastery.charged.reserve == 3, "Fast charge waits for an actual target")
	run.spawn("lock", Vector2.UP*310, 3)
	var full = charge_burst()
	check(full.size() == 1 and is_equal_approx(full[0].power, run.stats[0]*9.5*1.14*1.5), "Heavy charge multiplies the full spear by 1.5")
	gear.equipped[0].erase("mastery")
	run.refresh()
	run.stats[2] = 0
	systems.tick(run, 5.73/1.4)
	var standard = charge_burst()
	check(standard.size() == 1 and is_equal_approx(standard[0].power*1.5, full[0].power), "The same reactive charge is weaker without Heavy charge")

func cells():
	fresh()
	fit(3, 1)
	fit(4, 0)
	fit(7, 1)
	run.pulse(self)
	var bank = run.systems.mastery.charged
	check(bank.reserve == 2 and flash("Reserve"), "Pulse banks two cells")
	run.loot(self, gear.roll(1, 1), run.pos)
	check(bank.reserve == 3, "Fuel cell adds one on pickup")
	run.invincible = 0
	run.hurt(self, 1)
	check(bank.reserve == 2, "Getting hit costs a full cell")
	run.loot(self, gear.roll(5, 1), run.pos)
	run.shield = 0
	check(charge_burst().size() == 1 and run.shield == 24, "A full Rebound restores 24 shield")
	check(gear.move_item(gear.CAPACITY, gear.free_slot()), "Remove gun")
	run.refresh()
	run.charge = 0
	run.pulse(self)
	run.systems.tick(run, 20)
	run.loot(self, gear.roll(5, 1), run.pos)
	check(bank.reserve == 0 and charge_burst().is_empty(), "No charge banking on the backup weapon")

func targeting():
	fresh()
	fit(1, -1)
	var count = shoot(1).size()
	gear.equipped[1].mastery = 0
	run.refresh()
	run.stats[2] = 0
	var shots = shoot(1)
	check(shots.size() == count+3 and shots.all(func(b): return b.missile), "Cluster adds exactly three rack missiles")
	check(shots.slice(count).all(func(b): return is_equal_approx(b.power, run.stats[1]*.48)), "Cluster warheads carry 48 percent power")
	var missile = shots[0]
	var bolt = shoot(0)[0]
	var wing = shoot(2)[0]
	var other = run.fire(run.pos, run.face, 200, 40, "drone")
	var victim = run.enemies[0]
	var sys = run.systems
	gear.equipped[1].mastery = 1
	run.refresh()
	check(sys.damage(run, missile, victim) == missile.power, "Siege does not boost a regular target")
	victim.elite = true
	check(is_equal_approx(sys.damage(run, missile, victim), missile.power*1.45), "Siege targets officers and bosses")
	var fixture = {"hp":180, "max":180, "kind":"sentry"}
	check(is_equal_approx(sys.damage(run, missile, fixture), missile.power*1.45), "Siege recognizes stationary defenses")
	fixture.kind = "med"
	check(sys.damage(run, missile, fixture) == missile.power, "Supply caches gain no Siege multiplier")
	fit(2, 0)
	victim.max = 100.0
	victim.hp = 71
	for b in [wing, bolt]:
		check(is_equal_approx(sys.damage(run, b, victim), b.power*1.25), "First strike includes gun and support fire")
	check(is_equal_approx(sys.damage(run, missile, victim), missile.power*1.45*1.25), "First strike and Siege stack on the same missile")
	check(sys.damage(run, other, victim) == other.power, "Crew and passive shots retain their own stats")
	victim.hp = 70
	check(sys.damage(run, bolt, victim) == bolt.power, "First strike excludes exactly 70 percent")
	fit(2, 1)
	victim.hp = 35
	check(sys.damage(run, bolt, victim) == bolt.power, "Execution excludes exactly 35 percent")
	victim.hp = 34
	check(is_equal_approx(sys.damage(run, bolt, victim), bolt.power*1.35), "Execution applies below 35 percent")

func defense():
	fresh()
	fit(5, 0)
	run.hull = 100
	run.shield = 15
	run.hurt(self, 10)
	check(run.shield == 5 and run.hull == 100, "Plating leaves shield absorption alone")
	run.invincible = 0
	run.hurt(self, 30)
	check(run.hull == 80 and flash("Plating"), "Only the 25 hull damage is reduced")
	gear.equipped[5].mastery = 1
	run.refresh()
	run.systems.tick(run, 4.9)
	check(run.hull == 80, "Regrowth waits for five safe seconds")
	run.systems.tick(run, .2)
	var before = run.hull
	run.systems.tick(run, 1)
	check(is_equal_approx(run.hull, before+4) and flash("Regrowth"), "Regrowth repairs four hull per second")
	run.shield = 10
	run.invincible = 0
	run.hurt(self, 1)
	run.systems.tick(run, 1)
	check(is_equal_approx(run.hull, before+4), "A shield hit restarts the safe timer")
	run.hull = 0
	run.systems.tick(run, 10)
	check(run.hull == 0, "Regrowth cannot revive a dead pilot")
	fresh()
	fit(4, 1)
	run.shield = 5
	var safe = run.fire(Vector2.RIGHT*250, Vector2.UP, 0, 10, "bolt", true)
	var friendly = run.fire(Vector2.RIGHT*50, Vector2.UP, 0, 10, "bolt")
	run.fire(Vector2.RIGHT*120, Vector2.UP, 0, 10, "bolt", true)
	run.fire(run.pos, Vector2.UP, 0, 5, "bolt", true)
	run.projectiles(self, 1.0/60)
	check(run.rounds == [safe, friendly] and flash("Shockwave"), "Shield break clears nearby hostile fire during collision resolution")
	fresh()
	fit(6, 0)
	run.safe_entry = true
	run.boost(self, Vector2.RIGHT)
	check(run.safe_entry and run.systems.overdrive == .8 and run.rounds.is_empty(), "Afterburn leaves the quiet approach intact")
	run.dash = 0
	run.systems.overdrive = 2
	run.boost(self, Vector2.RIGHT)
	check(run.systems.overdrive == 2, "Afterburn cannot shorten stronger overdrive")
	fit(6, 1)
	run.dash = 0
	run.invincible = 0
	run.boost(self, Vector2.RIGHT)
	check(run.invincible == .65, "Phase extends dash protection")

func support():
	fresh()
	fit(8, 0)
	fit(9, 0)
	run.pulse(self)
	check(run.rounds.size() == 8 and run.rounds.all(func(b): return b.support and b.guided), "Pulse commands both Echo wings")
	fresh()
	fit(9, 1)
	run.cooldown[2] = .61
	run.pulse(self)
	check(is_equal_approx(run.cooldown[2], .61*.6), "Relay restores 40 percent of a partner reload")
	run.cooldown[2] = 0
	run.charge = 0
	run.pulse(self)
	shoot(2)
	check(is_equal_approx(run.cooldown[2], .61*.6), "An idle partner can claim Relay on its next volley")
	shoot(2)
	check(is_equal_approx(run.cooldown[2], .61), "No duplicate Relay credit")
	for model in 3:
		fresh()
		fit(10, 0, model)
		var shots = shoot(4)
		var n = [2,3,1][model]
		check(shots.size() == n*2 and shots[0].v.dot(shots[n].v)<0, "Crossfire opposes the rear weapon")
		check(is_equal_approx(shots[n].power, shots[0].power*.6) and shots[n].support, "Crossfire uses 60 percent power")
	fresh()
	fit(10, 1)
	run.heading = Vector2.RIGHT
	var front = run.fire(Vector2.RIGHT*95, Vector2.LEFT, 150, 1, "bolt", true)
	var aft = run.fire(Vector2.LEFT*95, Vector2.RIGHT, 150, 1, "bolt", true)
	check(not run.collide(self, front), "Tail guard leaves frontal attacks alone")
	check(run.collide(self, aft) and sounds.has("ping"), "Tail guard follows the ship facing")
	run.refresh()
	check(not run.collide(self, aft), "Refit cannot clear the guard cooldown")
	run.systems.tick(run, 2)
	check(run.collide(self, aft), "Tail guard returns after two seconds")

func pickup():
	fresh()
	fit(7, 0)
	var balance = gear.scrap
	run.loot(self, gear.roll(2, 2), run.pos)
	check(gear.scrap == balance+20 and flash("Salvager"), "Salvager pays for a collected part")
	gear.auto_salvage = 1
	var cheap = gear.roll(2, 0)
	run.loot(self, cheap, run.pos)
	check(gear.scrap == balance+40+gear.price(cheap), "Filtered parts pay once")
	while gear.free_slot() >= 0:
		gear.collect(gear.roll())
	var overflow = gear.roll(2, 1)
	balance = gear.scrap
	run.loot(self, overflow, run.pos)
	check(gear.scrap == balance+20+gear.price(overflow), "Overflow pays once")
	balance = gear.scrap
	run.loot(self, gear.roll(2, 3), run.pos)
	var resale = gear.price(gear.at(0))
	gear.salvage(0)
	run.refresh()
	check(gear.scrap == balance+20+resale and gear.pending_rewards.is_empty(), "Delivery never pays Salvager a second time")

func persistence():
	fresh()
	for i in 11:
		fit(i, i%2)
	var branches = run.systems.mastery.branch.duplicate()
	var path = "user://explore-mastery-%d.json" % Time.get_ticks_usec()
	var restored = Gear.new()
	check(gear.save_game(path) and restored.restore(path), "Mastery loadout saves and reloads")
	DirAccess.remove_absolute(path)
	gear = restored
	launch()
	check(branches == run.systems.mastery.branch, "All physical mastery choices restored")
	run.pulse(self)
	check(run.systems.mastery.charged.reserve == 2, "Restored Reserve works in Explore")
	for i in 11:
		var from = gear.CAPACITY+i if i<8 else gear.SUPPORT+i-8
		var to = gear.free_slot()
		check(gear.move_item(from, to), "Move mastered part to cargo")
		run.refresh()
		check(run.systems.mastery.branch[i] == -1, "A cargo part has no active branch")
		check(gear.move_item(to, from), "Refit the same physical part")
		run.refresh()
		check(run.systems.mastery.branch[i] == branches[i], "Re-fitting restores the branch")
	run.arrive(self, Sector.PORT)
	check(run.systems.mastery.charged.reserve == 0 and run.systems.mastery.branch == branches, "Docking clears transient counters only")

func _initialize():
	gun()
	cells()
	targeting()
	defense()
	support()
	pickup()
	persistence()
	print("%d of %d Explore mastery checks passed" % [checks-failures, checks])
	quit(int(failures > 0))
