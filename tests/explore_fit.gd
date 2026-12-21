extends "res://tests/arcade.gd"

const Fit = preload("res://ui/fit_preview.gd")

func verify(gear,destination,part):
	var previous = gear.at(destination)
	var before = gear.stats()
	var preview = Fit.project(gear,part,destination)
	var context = gear.title(part)+" mount "+str(destination)
	check(gear.stats()==before and preview.before==before and is_same(previous,preview.old),"Pure preview "+context)
	check(is_same(gear.at(destination),previous),"No slot writes "+context)
	var spare = gear.free_slot()
	gear.put(spare,part)
	check(gear.move_item(spare,destination),"Mount part "+context)
	check(gear.stats()==preview.after,"Displayed stats equal real refit "+context)
	var expected = []
	if part.slot>=8:
		var power = gear.power(previous) if previous else 0
		if power!=gear.power(part):
			expected.append([part.slot,power,gear.power(part)])
	for i in before.size():
		if before[i]!=gear.stats()[i]:
			expected.append([i,before[i],gear.stats()[i]])
	check(preview.changes==expected,"One entry for each changed stat "+context)
	check(Fit.feature(preview) is String and Fit.breakpoint_note(preview) is String,"Detail "+context)
	check(gear.move_item(destination,spare),"Restore "+context)
	gear.put(spare,null)

func test():
	seed(727)
	path = "user://refit-%d.json"%Time.get_ticks_usec()
	boot()
	press(KEY_ENTER)
	press(KEY_ENTER)
	press(KEY_I)
	press(KEY_ENTER)
	press(KEY_ESCAPE)
	press(KEY_2)
	panel.choose(4)
	var gear = game.gear
	var stock = gear.arcade.stock(gear,4)
	var preview = Fit.project(gear,stock,panel.destination(stock))
	check(preview.before[4]==64 and preview.after[4]==41 and preview.before[3]==27 and preview.after[3]==49,
		"Halo accounts for its shield penalty and fire-rate tuning")
	check(gear.power(stock)>gear.power(preview.old),"Raw shield points alone would mislead")
	check(Fit.project(gear,stock,gear.SUPPORT).is_empty(),"Wrong mount has no preview")
	press(KEY_ENTER)
	var purchase = panel.last_item
	press(KEY_I)
	check(panel.panel=="stash" and panel.selected==1 and is_same(gear.at(panel.address(panel.selected)),purchase),"Review purchase selects the part received")
	press(KEY_ENTER)
	check(gear.stats()==preview.after and run.stats==gear.stats(),"Real equipment changes refresh the pilot")
	press(KEY_ESCAPE)
	gear.scrap = 2000
	for i in gear.CAPACITY:
		if not gear.cargo[i]:
			gear.cargo[i] = gear.roll()
	press(KEY_2)
	panel.choose(8)
	click(panel.EXTRA.get_center())
	check(panel.right_wing and panel.destination(gear.arcade.stock(gear,8))==gear.SUPPORT+1,"Preview right wing")
	click(panel.GO.get_center())
	click(panel.GO.get_center())
	purchase = panel.last_item
	check(gear.reserve[0]==purchase and not is_same(gear.reserve[0],purchase),"Identical rolls stay distinct")
	click(panel.OTHER.get_center())
	check(panel.selected==33 and is_same(gear.reserve[1],purchase),"Review most recent exact receipt in reserve")
	var left = gear.supports[0]
	click(game.ship_ui.parts.EQUIP.get_center())
	check(is_same(gear.supports[0],left) and is_same(gear.supports[1],purchase),"Right wing comparison carries into Equip")
	panel.open("gamble")
	panel.choose(6)
	press(KEY_ENTER)
	purchase = panel.last_item
	press(KEY_I)
	check(is_same(gear.at(panel.address(panel.selected)),purchase),"Blind roll can be inspected after payment")
	game.free()
	gear = Gear.new()
	gear.initial(false)
	for core in range(-1,6):
		gear.core = core
		for i in range(2,8):
			gear.equipped[i] = gear.roll(i,2,(i+core)%3 if core>=0 else 0)
		for i in 3:
			gear.equipped[i].chip = 1
		for destination in Gear.Loadouts.MOUNTS:
			var slot = gear.mount_type(destination)
			verify(gear,destination,gear.graft(slot))
			verify(gear,destination,gear.relic(gear.Relics.SLOTS.find(slot)))
			for model in gear.NAMES[slot].size():
				verify(gear,destination,gear.roll(slot,1,model))
	gear.supports[0] = null
	verify(gear,gear.SUPPORT,gear.roll(8,2))
	gear.equipped[7] = gear.roll(7,0,1)
	for i in range(2,7):
		gear.equipped[i] = gear.roll(i,1,0)
	check(Fit.breakpoint_note(Fit.project(gear,gear.roll(2,1,2),34))=="Lose Glacier 5","Warn when losing the 5-piece hull bonus")
	var plain = gear.roll(8,1)
	var wing = gear.graft(8)
	var jets = gear.graft(6)
	check(Fit.feature({"new":jets}).contains("Half dash") and Fit.feature({"new":wing}).contains("Pulse"),"Living effects name their Explore controls")
	gear.equipped[6] = jets
	var port = gear.SUPPORT
	for n in range(1,5):
		var fit = Fit.project(gear,wing,port)
		check(Fit.breakpoint_note(fit)==("Gain Brood "+str(n+1) if n in [1,3] else ""),"Activate Brood at two and four parts")
		gear.put(port,wing)
		var back = Fit.project(gear,plain,port)
		check(Fit.breakpoint_note(back)==("Lose Brood "+str(n+1) if n in [1,3] else ""),"Remove Brood at the same thresholds")
		gear.put(port,plain)
		gear.equipped[n] = gear.graft(n)
	for i in 6:
		gear.equipped[i] = gear.graft(i)
		gear.equipped[i].chip = 2
		gear.equipped[i].level = 7
	var old = gear.equipped[0]
	var swap = gear.roll(0,1)
	var warning = Fit.breakpoint_note(Fit.project(gear,swap,32))
	check(warning.contains("Lose Bloodroot") and warning.contains("Lose Thunderhead"),"Warn about losing a living set power and chip special")
	gear.equipped[0] = swap
	var gain = Fit.breakpoint_note(Fit.project(gear,old,32))
	check(gain.contains("Gain Bloodroot") and gain.contains("Gain Thunderhead"),"Show both abilities when restored")
	print("%d of %d gear comparison checks passed"%[checks-failures,checks])
	quit(1 if failures else 0)
