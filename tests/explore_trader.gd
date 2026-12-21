extends "res://tests/expedition.gd"

var kit
var market
var seeds = {}

func offer():
	return market.offer(panel)

func odds():
	# Cover every face of the actual 1..100 roll, including both sides of
	# each threshold. This verifies the displayed odds without sampling error.
	for i in 10000:
		seed(916+i)
		seeds[randi_range(1,100)] = 916+i
		if seeds.size()==100:
			break
	check(seeds.size()==100,"All roll values are represented")
	var gear = Gear.new()
	gear.initial(false)
	gear.scrap = 100000
	for cycle in [0,9]:
		gear.arcade.cycle = cycle
		var totals = [0,0,0,0]
		for n in seeds:
			var slot = n%10
			var cost = gear.arcade.price(slot,true)
			var before = gear.scrap
			seed(seeds[n])
			var at = gear.arcade.purchase(gear,slot,true)
			var item = gear.at(at)
			totals[item.tier] += 1
			check(before-gear.scrap==cost and item.level==gear.arcade.parts_level() and item.slot==slot,"Exact blind contract at cycle %d, roll %d"%[cycle,n])
			gear.put(at,null)
		check(totals==market.ODDS,"Every displayed probability matches the live loot table")

func selection():
	tap(KEY_2)
	check(panel.panel=="shop","Outfitter at Breakwater")
	check(offer().copies==[0] and kit.cargo[0].tier>offer().item.tier,"The first offer identifies the Epic model already in cargo")
	var money = kit.scrap
	var before = kit.stats()
	var focused = []
	for slot in 10:
		tap(KEY_1+slot if slot<9 else KEY_0)
		var view = offer()
		var item = kit.arcade.stock(kit,slot)
		check(panel.selected==slot and view.item==item and not view.revealed,"Number key selects the exact offer for slot %d"%slot)
		check(view.price==kit.arcade.price(slot,false) and view.left==kit.scrap-view.price,"Visible price and projected balance")
		check(is_same(view.preview.old,kit.at(view.target)) and view.preview.before==before,"Installed copy and totals are accurate")
		check(view.mount==game.yard.mount_title(Gear.Loadouts.MOUNTS.find(view.target)),"Mount label agrees with Outfit")
		var rect = panel.row(slot)
		check(panel.FULL.encloses(rect) and not market.CARD.intersects(rect),"Item and preview do not overlap")
		for other in focused:
			check(not other.intersects(rect),"Exactly one mouse target for each offer")
		focused.append(rect)
	choose_wing(false)
	tap(KEY_ESCAPE)
	tap(KEY_3)
	seed(150)
	var next = randi()
	seed(150)
	for slot in 10:
		click(panel.row(slot).get_center())
		var view = offer()
		check(view.gamble and not view.item and not view.preview and view.price==kit.arcade.price(slot,true),"Unopened lot only promises its slot and level")
	check(randi()==next,"Browsing never samples a roll")
	check(kit.stats()==before and kit.scrap==money,"Inspection does not change equipment or charge a fee")
	tap(KEY_ESCAPE)

func choose_wing(right):
	click(panel.row(8).get_center())
	if right!=panel.right_wing:
		click(panel.EXTRA.get_center())
	check(offer().target==Gear.SUPPORT+int(right),"The displayed wing reflects the switch")

func ship_totals():
	tap(KEY_2)
	kit.scrap = 2000
	# Replacing a shield can raise raw power and still reduce the ship total.
	click(panel.row(4).get_center())
	var view = offer()
	var prior = kit.scrap
	click(panel.GO.get_center())
	var actual = offer()
	check(actual.revealed and actual.item==view.item and is_same(actual.item,kit.at(view.next)),"Outfitter delivers exactly the pictured item")
	check(actual.preview==view.preview and kit.scrap==prior-view.price,"Receipt shows the same projected refit and charged price")
	click(panel.OTHER.get_center())
	check(panel.panel=="stash" and is_same(kit.at(panel.address(panel.selected)),actual.item),"Review opens the delivered part")
	click(game.ship_ui.parts.EQUIP.get_center())
	check(kit.stats()==view.preview.after and run.stats==kit.stats(),"Actual equip reproduces ship totals")
	tap(KEY_ESCAPE)
	var test_kit = Gear.new()
	test_kit.initial(false)
	for i in [0,4]:
		test_kit.equipped[i] = test_kit.graft(i)
	var stock = test_kit.arcade.stock(test_kit,0)
	var two = panel.Fit.project(test_kit,stock,32)
	check(market.breakpoints(two,test_kit).contains("Lose Brood 2"),"Warn when the second organic mount is lost")
	test_kit.equipped[6] = test_kit.graft(6)
	check(not market.breakpoints(panel.Fit.project(test_kit,stock,32),test_kit).contains("Brood"),"Brood does not activate at three pieces")
	for i in range(2,8):
		test_kit.equipped[i] = test_kit.roll(i,1,0)
		test_kit.equipped[i].chip = 0
		test_kit.equipped[i].level = 7
	var shield = panel.Fit.project(test_kit,test_kit.arcade.stock(test_kit,4),36)
	var note = market.breakpoints(shield,test_kit)
	check(note.contains("Lose Ice wall") and note.contains("Lose Firestorm"),"Full-set and six-chip losses are both visible")

func immediate():
	for n in [1,46,81,97]:
		tap(KEY_3)
		pad(JOY_BUTTON_DPAD_LEFT)
		pad(JOY_BUTTON_DPAD_DOWN)
		check(panel.selected==6 and mode.controller,"D-pad moves through both columns")
		var view = offer()
		var price = view.price
		var before = kit.scrap
		var time = mode.clock
		game.options.values.reduced_motion = n<80
		game.options.values.low_flash = n>80
		seed(seeds[n])
		pad(JOY_BUTTON_A)
		var actual = offer()
		var result = actual.item
		check(mode.clock==time and actual.revealed and actual.receipt==view.next,"Paid result is available on the same frame")
		check(result.tier==[1,46,81,97].find(n) and result.slot==6 and result.level==view.level,"Correct rarity, level and type for "+str(n))
		check(kit.scrap==before-price and is_same(result,kit.at(actual.receipt)),"An exact delivery and a single deduction")
		pad(JOY_BUTTON_Y)
		check(panel.panel=="stash" and is_same(kit.at(panel.address(panel.selected)),result),"Y immediately inspects the real delivered copy")
		pad(JOY_BUTTON_A)
		check(kit.stats()==actual.preview.after and is_same(kit.at(actual.target),result),"Fit the pictured roll")
		pad(JOY_BUTTON_B)

func duplicates():
	for i in Gear.CAPACITY:
		kit.put(i,kit.roll(0,0))
	kit.scrap = 10000
	tap(KEY_2)
	choose_wing(true)
	var left = kit.supports[0]
	pad(JOY_BUTTON_A)
	var first = offer()
	pad(JOY_BUTTON_A)
	var second = offer()
	check(first.receipt==40 and second.receipt==41 and first.item==second.item and not is_same(first.item,second.item),"Repeat purchases can be identical, never the same object")
	check(is_same(kit.recent[0],second.item) and is_same(kit.recent[1],first.item),"Identical deliveries each appear once, newest first")
	var size = kit.recent.size()
	var balance = kit.scrap
	panel.selected = 10
	panel.buy()
	panel.selected = 8
	check(kit.recent.size()==size and kit.scrap==balance and is_same(kit.recent[0],second.item),"An invalid order cannot create a new find")
	check(market.location(first.receipt)=="Stash 01" and market.location(second.receipt)=="Stash 02","Addresses use physical reserve slots")
	pad(JOY_BUTTON_DPAD_UP)
	pad(JOY_BUTTON_X)
	check(offer().item.slot==7 and not offer().revealed and panel.right_wing,"Inspecting a different row never previews the last purchase or changes its side")
	pad(JOY_BUTTON_Y)
	check(panel.selected==33 and panel.right_wing and is_same(kit.at(panel.address(panel.selected)),second.item),"Review follows the latest receipt after browsing")
	pad(JOY_BUTTON_A)
	check(is_same(kit.supports[1],second.item) and is_same(kit.supports[0],left),"Correct right wing, correct duplicate")
	check(is_same(kit.recent.front(),first.item),"Fitting one copy leaves the other marked as new")
	pad(JOY_BUTTON_B)
	tap(KEY_I)
	check(panel.selected==32 and is_same(panel.finds[32],first.item),"The uninspected copy is still a find after leaving the counter")
	tap(KEY_ESCAPE)
	tap(KEY_3)
	check(offer().receipt<0 and not market.part,"Leaving the counter closes its transaction")

func blocked():
	kit.scrap = 0
	var before = kit.free_slot()
	pad(JOY_BUTTON_A)
	check(not panel.success and not offer().revealed and not kit.at(before) and kit.scrap==0,"No free random parts")
	kit.scrap = offer().price
	pad(JOY_BUTTON_A)
	var receipt = offer()
	var finds = kit.recent.size()
	pad(JOY_BUTTON_A)
	check(kit.scrap==0 and not panel.success and is_same(offer().item,receipt.item),"An unsuccessful reroll cannot discard a paid item")
	check(kit.recent.size()==finds and is_same(kit.recent[0],receipt.item),"No new find for a failed repeat wager")
	kit.put(receipt.receipt,receipt.item.duplicate(true))
	check(market.latest(kit)<0 and not offer().revealed,"An identical replacement cannot inherit a stale receipt")
	tap(KEY_ESCAPE)
	for i in range(32,63):
		kit.put(panel.address(i),kit.roll(2,0))
	kit.scrap = 400
	tap(KEY_2)
	check(offer().next==71,"Only the last stash slot remains")
	pad(JOY_BUTTON_A)
	receipt = offer()
	var queued = kit.relic(0)
	kit.collect(queued)
	finds = kit.recent.size()
	var balance = kit.scrap
	check(receipt.receipt==71 and receipt.next<0 and kit.pending_rewards.size()==1,"Last delivery remains inspectable with a full queue")
	click(panel.GO.get_center())
	check(kit.scrap==balance and is_same(offer().item,receipt.item) and not panel.success,"Full bays prevent charging for a second order")
	check(kit.recent.size()==finds and is_same(kit.recent[0],receipt.item),"A rejected order cannot displace a paid find")
	pad(JOY_BUTTON_Y)
	check(panel.selected==63 and is_same(kit.at(panel.address(63)),receipt.item),"Last physical slot remains reviewable")
	tap(KEY_ESCAPE)
	tap(KEY_3)
	seed(833)
	var next = randi()
	seed(833)
	tap(KEY_ENTER)
	check(kit.scrap==balance and not panel.success and offer().next<0 and not offer().revealed,"The broker also declines full bays")
	check(is_same(queued,kit.pending_rewards.front()),"The merchant never displaces pending loot")
	check(randi()==next,"Declining a full-bay wager does not roll the dice")

func test():
	path = "user://trader-%d.json"%Time.get_ticks_usec()
	seed(3712)
	boot()
	kit = game.gear
	market = panel.trader
	tap(KEY_ENTER)
	tap(KEY_ENTER)
	odds()
	selection()
	ship_totals()
	immediate()
	duplicates()
	blocked()
	game.free()
	DirAccess.remove_absolute(path)
	print("%d of %d trader checks passed"%[checks-failures,checks])
	quit(int(failures>0))
