extends "res://tests/explore_mastery.gd"

# Gate loot can stack with masteries. Exercise qualities and traits through the
# same trigger points and compare against the exact unmodified loadout.
const Signature = preload("res://world/trophies.gd")
const Strain = preload("res://world/strains.gd")

func affix(slot, kind):
	var item = gear.roll(slot, 2)
	item.affix = kind
	gear.equipped[slot] = item
	run.refresh()
	run.stats[2] = 0

func affixes():
	fresh()
	affix(2, Affix.LUNGE)
	affix(3, Affix.ANCHOR)
	affix(4, Affix.CULL)
	var target = run.enemies[0]
	var gun = shoot(0)[0]
	var missile = shoot(1)[0]
	var systems = run.systems
	check(systems.damage(run, gun, target) == gun.power, "No gun bonus outside Lunge range while moving")
	target.pos = Vector2.UP*255
	check(is_equal_approx(systems.damage(run, gun, target), gun.power*1.45), "Lunge applies at close range")
	run.systems.tick(run, .7)
	check(is_equal_approx(systems.damage(run, gun, target), gun.power*1.8), "Lunge and Anchor add their bonuses")
	target.hp = target.max*.35
	check(is_equal_approx(systems.damage(run, missile, target), missile.power*1.5), "Cull follows rack fire at 35 percent")
	var relic = run.fire(run.pos, Vector2.UP, 100, 90, "rocket")
	check(systems.damage(run, relic, target) == 90, "Cull never boosts an unrelated relic rocket")
	fresh()
	affix(3, Affix.SCAVENGER)
	run.cooldown[2] = .61
	run.cooldown[3] = .88
	run.loot(self, gear.roll(0, 0), run.pos)
	check(is_equal_approx(run.cooldown[2], .61*.8) and is_equal_approx(run.cooldown[3], .88*.8), "Scavenger recharges 20 percent of each wing's own cycle")
	affix(5, Affix.WILDFIRE)
	for i in 5:
		run.systems.kill(run, run.enemies[0])
	check(run.rounds.size() == 8 and flash("Wildfire"), "Wildfire spreads eight shards on kill five")
	run.rounds.clear()
	affix(1, Affix.SALVO)
	run.boost(self, Vector2.RIGHT)
	check(run.rounds.size() == 2 and run.rounds.all(func(b): return b.missile), "Salvo dash uses the rack's missile channel")
	fresh()
	affix(2, Affix.SLIPSTREAM)
	for i in 4:
		var b = run.fire(Vector2.RIGHT*47, Vector2.RIGHT, 490, 10, "bolt", true)
		run.collide(self, b)
		run.collide(self, b)
	check(run.systems.overdrive == 1.5, "Slipstream counts each shot only once")
	affix(6, Affix.REPRIEVE)
	run.hurt(self, 999)
	check(run.hull == 40, "Reprieve catches one fatal shot")
	run.invincible = 0
	run.refresh()
	run.hurt(self, 999)
	check(run.hull == 0, "Refitting never grants a second rescue")

func legendary():
	fresh()
	var gun = shoot(0).size()
	gear.equipped[0].tier = 3
	check(shoot(0).size() == gun+2 and run.rounds.all(func(b): return b.primary), "Legendary gun side shots retain weapon effects")
	var rack = shoot(1).size()
	gear.equipped[1].tier = 3
	check(shoot(1).size() == rack*2, "Legendary rack doubles the volley")
	gear.equipped[2].tier = 3
	run.stats[2] = 100
	check(run.fire(run.pos, run.face, 490, 10, "bolt").power == 30, "Legendary targeting triples crits")
	run.boost(self, Vector2.LEFT)
	var wait = run.dash
	run.dash = 0
	gear.equipped[6].tier = 3
	run.boost(self, Vector2.LEFT)
	check(is_equal_approx(run.dash, wait*.5), "Legendary thrusters halve dash cooldown")
	fresh()
	for slot in [3,5,7]:
		gear.equipped[slot].tier = 3
	var balance = gear.scrap
	run.hull = 30
	run.shield = 0
	# Remove the pickup chance from this comparison by using only the kill payout.
	run.defeat(self, run.enemies[0])
	check(run.hull == 32 and run.shield == 5 and gear.scrap == balance+10, "Legendary reactor, hull and collector stack on a kill")
	fresh()
	run.shield = 0
	run.tick(self, .1, Vector2.ZERO, Vector2.ZERO, false)
	var recharge = run.shield
	gear.equipped[4].tier = 3
	run.shield = 0
	run.tick(self, .1, Vector2.ZERO, Vector2.ZERO, false)
	check(recharge > 0 and is_equal_approx(run.shield, recharge*1.75), "Legendary free-flight shield regeneration")
	for i in 3:
		shoot(2+i)
		var delay = run.cooldown[2+i]
		gear.supports[i].tier = 3
		shoot(2+i)
		check(is_equal_approx(run.cooldown[2+i], delay*(.71 if i == 2 else .8)), "Legendary support at hardpoint %d" % i)

func signatures():
	fresh()
	gear.supports[1] = Signature.weapon(gear, 0, 5)
	gear.equipped[1] = Signature.weapon(gear, 1, 5)
	gear.equipped[0] = Signature.weapon(gear, 2, 5)
	run.refresh()
	check(shoot(0).size() == 3, "Ordinary Stormglass volley with legendary side shots")
	shoot(0)
	var fork = shoot(0).filter(func(b): return b.fx == "arc")
	check(fork.size() == 3 and fork[1].jumps == 4, "Stormglass forks into three arcs every third volley")
	check(shoot(1).all(func(b): return b.fx == "rocket"), "Backdraft begins with normal warheads")
	check(shoot(1).all(func(b): return b.fx == "bomb" and b.radius == 198 and b.missile), "Backdraft converts a whole second salvo")
	check(shoot(1).all(func(b): return b.fx == "rocket"), "Backdraft alternates")
	run.pulse(self)
	var bullet = run.fire(Vector2.RIGHT*88, Vector2.LEFT, 550, 10, "bolt", true)
	check(run.collide(self, bullet) and flash("Sentry"), "Pulse raises a Sentry screen")
	run.systems.tick(run, 3.01)
	check(not run.collide(self, bullet), "The screen only covers three seconds")
	run.charge = 0
	run.pulse(self)
	gear.supports[1] = null
	run.refresh()
	check(not run.collide(self, bullet), "Unmounting Sentry removes its protection immediately")

func mutations():
	fresh()
	for slot in [2,4,5]:
		var part = gear.graft(slot)
		Strain.change(part, Strain.FERAL)
		gear.equipped[slot] = part
	run.refresh()
	run.safe_entry = true
	run.boost(self, Vector2.UP)
	check(not run.safe_entry and run.rounds.size() == 7 and run.rounds.all(func(b): return b.feral and b.guided), "A full Feral set launches seven guided larvae")
	for slot in [2,4,5]:
		Strain.change(gear.equipped[slot], Strain.TIDAL)
	run.refresh()
	run.blink = 0
	run.systems.tick(run, 10)
	check(charge_burst().size() == 1, "Tidal activates charged fire without a mastery")
	var blocks = 0
	for i in 4:
		var shot = run.fire(Vector2.RIGHT*55, Vector2.LEFT, 350, 1, "bolt", true)
		blocks += int(run.collide(self, shot))
	check(blocks == 3, "Three full shells intercept three incoming rounds")
	run.systems.tick(run, 10)
	charge_burst()
	Strain.change(gear.equipped[2], Strain.NATIVE)
	run.refresh()
	check(run.systems.mastery.traits.strains.shells.is_empty(), "Breaking the Tidal set removes remaining shells")
	fresh()
	var fang = gear.graft(2)
	fang.level = 7
	fang.razor = true
	gear.equipped[2] = fang
	run.refresh()
	run.boost(self, Vector2.LEFT)
	for i in 4:
		run.fire(Vector2.RIGHT*90, Vector2.LEFT, 10, 1, "bolt", true)
	run.projectiles(self, 1.0/60)
	check(run.rounds.size() == 4 and run.rounds.filter(func(b): return b.get("razor", false) and b.guided).size() == 3, "Razor converts three rounds without skipping the fourth")
	run.blink = 0
	run.systems.tick(run, .1)
	check(not run.collide(self, run.fire(Vector2.RIGHT*90, Vector2.LEFT, 10, 1, "bolt", true)), "Razor ends with the dash")

func suit(family):
	for slot in range(2, 8):
		var part = gear.graft(slot) if family == 3 else gear.roll(slot, 1, family)
		part.level = 7
		gear.equipped[slot] = part
	run.refresh()
	run.stats[2] = 0
	run.systems.tick(run, 10, self)
	check(charge_burst().is_empty(), "Six matched parts earn the set effect alone")
	var sets = run.systems.mastery.sets
	check(sets.kind == family and sets.running and sets.calls == 1, "Full charge releases %s" % sets.NAMES[family])
	return sets

func sets():
	fresh()
	var ice = suit(0)
	var bad = run.fire(Vector2.UP*100, Vector2.DOWN, 300, 10, "bolt", true)
	var good = run.fire(Vector2.UP*100, Vector2.DOWN, 300, 10, "bolt")
	run.systems.tick(run, .16, self)
	check(ice.stops == 1 and bad.age > 4 and good.age == 0, "Ice wall sweeps hostile rounds only")
	gear.equipped[4].level = 6
	run.refresh()
	check(not ice.running and ice.kind == -1, "Removing a qualifying part ends the sweep")
	fresh()
	var enemy = run.enemies[0]
	enemy.hp = 999
	var turret = Battle.Deck.build(Sector.MERCY, {}).filter(func(s): return s.kind == "sentry")[0]
	turret.pos = enemy.pos + Vector2.RIGHT*75
	run.scenery = [turret]
	var stars = suit(1)
	for step in [.54, .43, .43]:
		run.systems.tick(run, step, self)
	check(stars.fired == 3 and enemy.hp == 999-3*roundf(stars.power*3.8), "Starfall detonates three times")
	check(turret.hp < turret.max, "Starfall also damages deck sentries")
	fresh()
	var pair = suit(2)
	run.rounds.clear()
	run.systems.tick(run, .17, self)
	check(run.rounds.size() == 2 and run.rounds.all(func(b): return b.fx == "drone"), "Both interceptors fire")
	run.arrive(self, Sector.CINDER)
	run.systems.tick(run, .4, self)
	check(not pair.running and run.rounds.is_empty(), "An effect cannot follow targets into another area")
	fresh()
	for i in 3:
		run.spawn("extra%d"%i, Vector2.UP*(350+i*65), 3)
	var root_power = suit(3)
	run.hull = 20
	run.systems.tick(run, .23, self)
	check(run.hull == 26 and root_power.healed == 6, "Bloodroot drains three nearby ships")
	check(run.enemies[3].hp == run.enemies[3].max, "Bloodroot spares the fourth ship")

func _initialize():
	affixes()
	legendary()
	signatures()
	mutations()
	sets()
	print("%d of %d Explore perk checks passed" % [checks-failures, checks])
	quit(int(failures > 0))
