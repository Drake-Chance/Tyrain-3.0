extends SceneTree

const Gear = preload("res://gear.gd")
const Salvage = preload("res://world/salvage.gd")
const Battle = preload("res://world/rogue_battle.gd")
const Sector = preload("res://world/rogue_map.gd")

var gear
var difficulty = 1
var checks = 0
var failures = 0

func check(ok, message):
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func sfx(_key, _x = NAN, _ratio = 1.0):
	pass

func persist():
	pass

func starter():
	gear = Gear.new()
	gear.initial(false)
	gear.arcade.enter(gear)
	gear.move_item(0, gear.CAPACITY)

func rewards():
	starter()
	var first = gear.roll(0, 2)
	Salvage.prepare(gear, first, Salvage.OFFICER)
	check(first.level == 1, "New pilots keep early progression")
	gear.reward(240)
	check(Salvage.prepare(gear, gear.roll(1, 2)).level == 4, "A replacement rack keeps the first pattern")

	# Equivalent to the XP from a first Rift clear with the starter ship.
	gear.reward(924)
	for slot in Gear.SLOTS.size():
		var rare = gear.roll(slot, 1)
		check(Salvage.prepare(gear, rare).level == 1, "Ordinary drops keep their native level")
		check(Salvage.prepare(gear, rare, Salvage.LOCKER).level == 4, "A locker helps catch up")
		var reward = gear.roll(slot, 2)
		Salvage.prepare(gear, reward, Salvage.OFFICER)
		check(reward.level == (7 if slot < 2 else 5), "Officer reward for %s" % Gear.SLOTS[slot])
		var legendary = gear.roll(slot, 3)
		var before = legendary.duplicate(true)
		Salvage.prepare(gear, legendary, Salvage.BOSS)
		before.level = 7 if slot < 2 else 6
		check(legendary == before, "Preserve rolled model, rarity and modifiers")

	gear.supports[0] = null
	check(Salvage.prepare(gear, gear.roll(8, 2)).level == 5, "Either wing can set the reference level")
	gear.equipped[5] = null
	check(Salvage.prepare(gear, gear.roll(5, 3)).level == 1, "An empty mount grants no levels")
	var drive = Salvage.prepare(gear, gear.relic(0), Salvage.FLIGHT)
	check(drive.relic == 0 and drive.locked and drive.level == 6, "Crosswind arrives ready to fit")
	var hybrid = gear.hybrid(0)
	var copy = hybrid.duplicate(true)
	Salvage.prepare(gear, hybrid, Salvage.FLIGHT)
	check(hybrid == copy, "Authored challenge rank and XP survive")
	gear.reward(5000)
	var graft = Salvage.prepare(gear, gear.graft(0), Salvage.WITNESS)
	check(graft.living and graft.locked and graft.level == 7, "Witness reward leaves the final pattern to earn")
	drive.level = 9
	drive.xp = 320
	check(Salvage.prepare(gear, drive, Salvage.FLIGHT).level == 9 and drive.xp == 320, "Never demote rewards")

func economy():
	starter()
	gear.reward(1164)
	var gun = gear.equipped[0]
	gear.scrap = 1469
	check(gear.upgrade(gun) and gun.level == 8, "A full first flight can fund one advanced upgrade")
	var balance = gear.scrap
	check(not gear.upgrade(gun) and gear.scrap == balance and gun.level == 8, "No second skip or partial payment")
	gear.scrap = 2350
	check(gear.upgrade(gun) and gear.upgrade(gun) and gun.level == 10 and gear.scrap == 0, "Later upgrades reach the cap")
	check(not gear.upgrade(gun), "A capped part cannot buy levels")
	var spare = gear.cargo[0]
	gear.scrap = 10000
	while spare.level < 10:
		var before = gear.scrap + gear.price(spare)
		if not gear.upgrade(spare):
			check(false, "Upgrade ladder is affordable with the test balance")
			break
		check(gear.scrap + gear.price(spare) < before, "Upgrading for resale always costs scrap")

	var stock = gear.at(gear.arcade.purchase(gear, 0, false))
	var roll = gear.at(gear.arcade.purchase(gear, 0, true))
	check(stock.level == 1 and roll.level == 1, "Trading stays separate from combat rewards")
	Salvage.prepare(gear, stock, Salvage.BOSS)
	check(stock.level == 1, "Owned items cannot be reissued as fresh rewards")
	for cycle in [0, 7]:
		gear.arcade.cycle = cycle
		for slot in Gear.SLOTS.size():
			var part = gear.arcade.stock(gear, slot)
			check(gear.arcade.price(slot, false) > gear.price(part), "Shop resale costs scrap")
		var jackpot = gear.roll(0, 3)
		jackpot.level = gear.arcade.parts_level()
		check(gear.arcade.price(0, true) > gear.price(jackpot), "Even a legendary gamble cannot fund a repeat")
	while gear.free_slot() >= 0:
		gear.collect(gear.roll())
	var prize = gear.relic(0)
	gear.collect(prize)
	Salvage.prepare(gear, prize, Salvage.BOSS)
	check(prize.level == 1 and gear.pending_rewards.size() == 1, "Queued rewards cannot be rerolled")

func field_delivery():
	starter()
	gear.reward(1164)
	var run = Battle.new()
	run.arrive(self, Sector.PORT)
	run.arrive(self, Sector.CINDER)
	gear.auto_salvage = 2
	var cheap = gear.roll(6, 1)
	var balance = gear.scrap
	run.loot(self, cheap, run.pos, Salvage.LOCKER)
	check(cheap.level == 1 and gear.locate(cheap) == -1 and gear.scrap == balance + gear.price(cheap), "Respect salvage rules before scaling")
	gear.priority_slot = 0
	var target = gear.roll(0, 1)
	run.loot(self, target, run.pos, Salvage.LOCKER)
	check(gear.locate(target) >= 0 and target.level == 4, "Preferred mount bypasses salvage")
	for id in [run.map.officer(), run.map.boss()]:
		var address = gear.free_slot()
		for enemy in run.enemies:
			if enemy.id == id:
				run.defeat(self, enemy)
				break
		var item = gear.at(address)
		check(item and item.slot == 0 and item.level == 7, "Integrated bridge and key rewards retain weapon patterns")
	var path = "user://salvage-test-%d.json" % Time.get_ticks_usec()
	var restored = Gear.new()
	check(gear.save_game(path) and restored.restore(path) and restored.cargo == gear.cargo, "Reward levels survive save and load")
	DirAccess.remove_absolute(path)
	while gear.free_slot() >= 0:
		gear.collect(gear.roll())
	balance = gear.scrap
	var extra = gear.roll(4, 2)
	run.loot(self, extra, run.pos, Salvage.OFFICER)
	check(extra.level == 5 and gear.scrap == balance + gear.price(extra) and gear.locate(extra) == -1, "Overflow pays the promoted value once")
	balance = gear.scrap
	var preferred = gear.roll(0, 2)
	run.loot(self, preferred, run.pos, Salvage.OFFICER)
	check(preferred.level == 7 and gear.pending_rewards == [preferred] and gear.scrap == balance, "Priority weapons wait without paying scrap")
	check(gear.salvage(0) and gear.pending_rewards.is_empty() and is_same(gear.at(0), preferred), "Making space delivers the same weapon")

func _initialize():
	seed(727)
	rewards()
	economy()
	field_delivery()
	print("%d of %d Explore salvage checks passed" % [checks - failures, checks])
	quit(int(failures > 0))
