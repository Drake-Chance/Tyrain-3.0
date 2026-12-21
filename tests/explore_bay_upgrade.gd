extends "res://tests/explore_bearing.gd"

const Relics = Gear.Relics
const Tune = Gear.Tune
const M = Gear.Mastery
var h
var kit
var upgrade
var craft

func tool(page,address,wing=-1):
	h.inspect(address,wing)
	if h.page==page:
		h.pane().enter(h)
	else:
		h.switch(page)

func selected_sample():
	return h.candidate[h.PORTS.find(h.pin)]

func press_button(rect):
	click(rect.get_center())

func trial(page):
	var original = kit
	var money = kit.scrap
	var slot = h.pin
	var part = selected_sample().duplicate(true)
	press_button(h.TEST)
	check(game.drill.active and game.flying and not h.visible,"Test fire from "+page)
	check(game.gear.at(slot)==part and not is_same(game.gear.at(slot),selected_sample()),"Range uses the proposed part on a clone")
	tap(KEY_1)
	check(game.drill.stage_id==0 and game.gear.at(slot)==original.at(slot) and not is_same(game.gear,original),"Compare the currently fitted ship in the range")
	tap(KEY_2)
	check(game.drill.stage_id==1 and game.gear.at(slot)==part and selected_sample()==part,"Switch back to the exact proposal without altering the original")
	tap(KEY_ESCAPE)
	check(h.visible and h.page==page and not game.drill.active,"Range returns to "+page)
	check(is_same(original,game.gear) and kit.scrap==money and h.confirmation=="","Testing cannot spend, fit or confirm")

func training():
	var gun = kit.equipped[0]
	gun.xp = 53
	panel.open("stash",32)
	press_button(h.tab(1))
	check(h.page=="upgrade" and is_same(upgrade.part,gun),"Selecting Upgrade retains the installed item")
	check(selected_sample().level==2 and selected_sample().xp==0 and gun.level==1 and gun.xp==53,"Projection preserves earned XP")
	var price = kit.upgrade_cost(gun)
	kit.scrap = price-1
	press_button(upgrade.LEVEL)
	check(not h.confirmation and gun.xp==53 and kit.scrap==price-1,"Training checks scrap before confirmation")
	kit.scrap = price
	pad(JOY_BUTTON_Y)
	check(h.confirmation and gun.level==1,"Controller requests a single paid level")
	pad(JOY_BUTTON_Y)
	check(not kit.scrap and gun.level==2 and gun.xp==0,"A paid level fills just the current XP bar")
	kit.scrap = 12000
	var funds = kit.scrap
	tap(KEY_Y)
	h.select_port(33)
	tap(KEY_Y)
	check(h.confirmation and kit.scrap==funds,"Switching mounts replaces the confirmation")
	h.select_port(32)
	tap(KEY_Y)
	var replacement = gun.duplicate(true)
	kit.equipped[0] = replacement
	tap(KEY_Y)
	check(is_same(upgrade.part,replacement) and replacement.level==2 and not h.confirmation and kit.scrap==funds,"An identical replacement cannot inherit a transaction")
	kit.equipped[0] = null
	h.select_port(32)
	press_button(upgrade.PARTS)
	check(h.page=="parts" and not h.fitted(),"An empty mount links directly to Parts")
	kit.equipped[0] = gun
	tool("upgrade",0)
	var spare = kit.cargo[0]
	press_button(upgrade.LEVEL)
	press_button(upgrade.LEVEL)
	check(spare.level==2 and gun.level==2 and h.source==0,"Leveling a spare leaves the mounted part unchanged")
	trial("upgrade")

func tuning():
	var item = Gear.Foundry.reward(kit)
	kit.put(Gear.RESERVE,item)
	tool("upgrade",Gear.RESERVE,Gear.SUPPORT+1)
	check(kit.title(upgrade.part)=="Bellwire" and h.pin==Gear.SUPPORT+1,"A stash item retains the chosen wing")
	var original = item.duplicate(true)
	var left = kit.supports[0]
	var right = kit.supports[1]
	var funds = kit.scrap
	kit.spores = 8
	press_button(upgrade.grade_rect(2))
	check(upgrade.grade==0 and item==original,"Level six cannot buy grade three")
	press_button(upgrade.source_rect(1))
	press_button(upgrade.target_rect(3))
	check(upgrade.source==6 and upgrade.target!=3,"A second fire-rate bonus is unavailable")
	press_button(upgrade.target_rect(4))
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	var proposal = Tune.preview(item,6,4,1)
	var price = Tune.price(item,1)
	check(upgrade.grade==1 and selected_sample()==proposal and item==original,"Projected grade and modifiers match the game rules")
	check(h.pin==Gear.SUPPORT+1 and h.candidate[8]==left and h.candidate[9]==proposal,"Trial projects the spare on the correct side")
	trial("upgrade")
	kit.spores = 0
	press_button(upgrade.APPLY)
	check(not h.confirmation and kit.scrap==funds,"Insufficient spores cannot arm a purchase")
	kit.spores = 8
	press_button(upgrade.APPLY)
	check(h.confirmation and item==original,"Tuning previews before spending")
	press_button(upgrade.target_rect(5))
	check(not h.confirmation and kit.scrap==funds,"Changing the stat invalidates the price confirmation")
	press_button(upgrade.target_rect(4))
	pad(JOY_BUTTON_A)
	pad(JOY_BUTTON_A)
	check(item==proposal and item.locked and kit.scrap==funds-price[0] and kit.spores==8-price[1],"Install charges the previewed amount once")
	check(is_same(kit.supports[1],right) and is_same(kit.supports[0],left),"Neither wing swapped while tuning the spare")
	pad(JOY_BUTTON_X)
	check(upgrade.source==6,"Changing the modified slot requires restoration")
	kit.add_xp(item,kit.need(item))
	upgrade.enter(h)
	tap(KEY_3)
	var cost = Tune.price(item,2)
	check(cost[1]==2,"Higher grade subtracts spores already invested")
	tap(KEY_ENTER)
	tap(KEY_ENTER)
	check(item.tune.grade==2 and kit.spores==5,"Install the higher grade")
	var saved = Gear.new()
	check(saved.restore(path) and saved.reserve[0]==item,"Tuned unique item survives reload")
	funds = kit.scrap
	tap(KEY_RIGHT)
	check(selected_sample()!=item,"A different tune can be tried with a bonus already installed")
	press_button(upgrade.RESTORE)
	check(h.confirmation and item.has("tune") and not selected_sample().has("tune"),"Free reset first shows the original stat")
	press_button(upgrade.APPLY)
	check(not h.confirmation and selected_sample()==item and item.has("tune") and kit.scrap==funds,"Keep current tune cancels a reset without charging")
	press_button(upgrade.RESTORE)
	press_button(upgrade.RESTORE)
	check(not item.has("tune") and item.locked and item.chip==2 and kit.spores==5 and kit.scrap==funds,"Restoring never refunds, unpins or extracts the chip")
	var plain = kit.supports[0]
	tool("upgrade",Gear.SUPPORT)
	check(upgrade.sources==[-1],"A common part can fill a blank slot")
	tap(KEY_RIGHT)
	press_button(upgrade.APPLY)
	press_button(upgrade.APPLY)
	check(plain.tune.source==-1 and plain.locked,"Install a legal bonus in an empty slot")
	pad(JOY_BUTTON_RIGHT_STICK)
	pad(JOY_BUTTON_RIGHT_STICK)
	check(not plain.has("tune") and plain.mods.is_empty(),"Controller restores a blank roll")
	# The save reader accepts rolls with more than two bonuses. Their
	# controls cycle in one row so they never cover the mastery panel.
	plain.mods = {"2":4,"3":3,"5":6}
	upgrade.enter(h)
	press_button(upgrade.source_rect(0))
	press_button(upgrade.source_rect(0))
	check(upgrade.source==5 and upgrade.source_rect(2).end.x<upgrade.BRANCHES.position.x,"Long rolls cycle through every legal source")
	plain.mods = {}

func masteries():
	tool("upgrade",Gear.RESERVE,Gear.SUPPORT+1)
	var item = kit.reserve[0]
	var money = kit.scrap
	press_button(upgrade.branch_rect(1))
	press_button(upgrade.COMMIT)
	check(not item.has("mastery") and kit.scrap==money,"Lower-level items cannot specialize")
	while item.level<Gear.MAX_LEVEL:
		money -= kit.upgrade_cost(item)
		tap(KEY_Y)
		tap(KEY_Y)
	check(kit.scrap==money and item.xp==0 and upgrade.focus==upgrade.MASTER,"Level ten opens mastery in place")
	pad(JOY_BUTTON_Y)
	check(upgrade.branch==1 and selected_sample().mastery==1 and not item.has("mastery"),"Mastery preview is separate from the part")
	trial("upgrade")
	press_button(upgrade.COMMIT)
	press_button(upgrade.COMMIT)
	check(item.mastery==1 and item.locked and kit.scrap==money,"First choice is free and pins the exact item")
	kit.scrap = M.PRICE-1
	press_button(upgrade.branch_rect(0))
	tap(KEY_ENTER)
	check(not h.confirmation and item.mastery==1 and kit.scrap==M.PRICE-1,"Changing branches requires the full price")
	kit.scrap = money
	tap(KEY_ENTER)
	tap(KEY_ENTER)
	check(item.mastery==0 and kit.scrap==money-M.PRICE,"Paid mastery change costs exactly once")
	tap(KEY_ENTER)
	check(not h.confirmation and kit.scrap==money-M.PRICE,"An active branch cannot be bought twice")
	kit.builds.assign(kit,0)
	for port in h.PORTS:
		var part = kit.at(port)
		kit.add_xp(part,20000)
		h.select_port(port)
		press_button(upgrade.branch_rect(1))
		press_button(upgrade.COMMIT)
		press_button(upgrade.COMMIT)
		check(part.mastery==1 and is_same(part,kit.at(port)) and kit.builds.current(kit,0),"Mastery preserves loadout identity at mount %d"%port)
	var saved = Gear.new()
	check(saved.restore(path) and saved.builds.current(saved,0) and saved.reserve[0]==item,"Customized gear and saved build restore together")

func blueprints():
	tool("craft",Gear.SUPPORT+1)
	check(craft.group==1 and h.pin==Gear.SUPPORT+1,"Installed sidekick opens its recipe and side")
	pad(JOY_BUTTON_X)
	check(h.pin==Gear.SUPPORT,"Controller can preview the other wing")
	press_button(craft.WING)
	check(h.pin==Gear.SUPPORT+1,"Mouse switches back to the right wing")
	var funds = kit.scrap
	seed(771)
	var roll = randi()
	seed(771)
	for i in 15:
		craft.choose(h,0 if i<9 else 1,i%9)
		var spec = Gear.RECIPES[i]
		for quality in range(1,4):
			press_button(craft.tier(quality))
			var sample = selected_sample()
			check(sample.slot==spec[0] and sample.model==spec[1] and sample.tier==quality and sample.level==1 and not sample.mods,"Recipe %d rarity %d preview"%[i,quality])
	check(randi()==roll and kit.scrap==funds,"Inspecting blueprints spends neither RNG nor scrap")
	press_button(craft.category_rect(0))
	press_button(craft.entry(2))
	trial("craft")
	kit.scrap = Gear.COST[3]-1
	press_button(craft.BUILD)
	check(not h.confirmation,"Unaffordable legendary cannot be queued")
	kit.scrap = 50000
	press_button(craft.BUILD)
	press_button(craft.tier(1))
	check(not h.confirmation and kit.scrap==50000,"A rarity switch cancels purchase")
	var price = kit.scrap
	for i in 15:
		for quality in range(1,4):
			tool("craft",32)
			craft.choose(h,0 if i<9 else 1,i%9)
			press_button(craft.tier(quality))
			var spec = Gear.RECIPES[i]
			var address = kit.free_slot()
			var expected = h.pin
			press_button(craft.BUILD)
			check(h.confirmation and not kit.at(address) and kit.scrap==price,"Building needs an explicit second action")
			press_button(craft.BUILD)
			var delivered = kit.at(address)
			price -= Gear.COST[quality]
			check(h.page=="parts" and h.port==expected and h.source==address and is_same(h.item(),delivered),"Inspect the newly delivered item, including overflow into Stash")
			check(kit.scrap==price and delivered.model==spec[1] and delivered.slot==spec[0] and delivered.level==1 and delivered.tier==quality and delivered.mods.size()==mini(2,quality),"Recipe %d rarity %d delivery"%[i,quality])
	tool("craft",Gear.SUPPORT+1)
	pad(JOY_BUTTON_LEFT_SHOULDER)
	pad(JOY_BUTTON_DPAD_DOWN)
	pad(JOY_BUTTON_DPAD_RIGHT)
	check(craft.group==0 and craft.quality==1,"D-pad and shoulders select recipe and rarity")
	pad(JOY_BUTTON_A)
	pad(JOY_BUTTON_A)
	check(h.page=="parts" and h.item().tier==1,"Controller purchase returns to Parts")

func in_flight():
	tap(KEY_ESCAPE)
	mode.arrive(Sector.DRIFT,run.record.gates.get_site("0").pos)
	run.hull = 51
	run.shield = 13
	tap(KEY_I)
	check(h.visible and not h.home() and not h.field(),"Open Ship away from Breakwater")
	tool("craft",Gear.SUPPORT+1)
	craft.choose_tier(h,1)
	tap(KEY_F2)
	check(not game.drill.active and h.page=="craft","Firing range is unavailable in Explore")
	var money = kit.scrap
	var address = kit.free_slot()
	tap(KEY_ENTER)
	tap(KEY_ENTER)
	var part = kit.at(address)
	money -= Gear.COST[1]
	check(h.source==address and h.port==Gear.SUPPORT+1 and part.slot==8 and kit.scrap==money,"Field delivery follows the selected sidekick wing")
	check(run.hull==51 and run.shield==13,"Crafting in Explore cannot heal a damaged ship")
	tap(KEY_ESCAPE)
	mode.interact(run.map.closest(run.pos))
	tap(KEY_ENTER)
	check(game.flying and not game.dock and game.trip.active(),"Launch the Rift through Explore")
	game.hull = 56
	game.shield = 12
	tap(KEY_I)
	check(h.visible and h.field() and game.dock and not h.home(),"The same Ship pauses a gate flight")
	tool("upgrade",address,Gear.SUPPORT+1)
	money -= kit.upgrade_cost(part)
	pad(JOY_BUTTON_Y)
	pad(JOY_BUTTON_Y)
	check(part.level==2 and kit.scrap==money and is_same(h.item(),part),"A delivered spare can gain a level mid-flight")
	h.select_port(32)
	pad(JOY_BUTTON_Y)
	pad(JOY_BUTTON_A)
	pad(JOY_BUTTON_A)
	money -= M.PRICE
	check(game.mastery.branch[0]==0 and kit.scrap==money and game.stats==kit.stats(),"Mid-flight mastery change refreshes the active ship")
	check(game.hull==56 and game.shield==12,"In-flight changes never repair current damage")
	tap(KEY_G)
	tap(KEY_ENTER)
	check(h.confirmation and h.field() and h.page=="craft","Confirmations also apply in flight")
	tap(KEY_ESCAPE)
	check(game.flying and not game.dock and not h.visible and kit.scrap==money,"One Back resumes the paused flight and cancels the purchase")
	game.finish(false)
	tap(KEY_I)
	tap(KEY_G)
	tap(KEY_F2)
	check(h.visible and h.origin=="debrief" and not game.drill.active and not h.confirmation,"Post-flight Ship has no leaked purchase or firing range")
	tap(KEY_ESCAPE)
	check(not h.visible and not game.dock and game.trip.active(),"One Back returns to the debrief")
	game.trip.resume()
	mode.arrive(Sector.PORT)
	panel.open("stash",32)
	check(h.home() and game.mastery.branch[0]==0 and kit.at(address)==part,"Return to port with upgraded items and mastery intact")

func trophies():
	tool("craft",36)
	check(craft.group==craft.DESIGNS and craft.mount==36,"Defensive mounts open their fixed designs")
	press_button(craft.category_rect(2))
	check(craft.group==2 and craft.row==9,"The Relics category opens the matching relic")
	var balance = kit.scrap
	press_button(craft.REBUILD)
	check(not h.confirmation and kit.scrap==balance,"A locked blueprint cannot be bought")
	trial("craft")
	var ids = ["0","story-1","2","frontier-0","frontier-1","frontier-2","frontier-3","secret-0","secret-1","secret-2"]
	for i in 10:
		kit.records[Relics.Challenge.record(ids[i],i%4)] = {"score":1000,"wins":1}
	for i in 10:
		tool("craft",36)
		press_button(craft.category_rect(2))
		press_button(craft.entry(i))
		var preview = selected_sample()
		check(preview.relic==i and preview.tier==3 and Relics.valid(preview) and craft.earned[i],"Relic %d unlocks on a real route record"%i)
		var address = kit.free_slot()
		tap(KEY_ENTER)
		tap(KEY_ENTER)
		balance -= Relics.PRICE
		var item = kit.at(address)
		check(item.relic==i and item.locked and item.level==1 and item.mods.size()==2 and kit.scrap==balance,"Relic %d rebuild price and ownership"%i)
		check(h.source==address and is_same(h.item(),item),"Delivered relic %d selected"%i)
		h.switch("craft")
		press_button(craft.FIND)
		check(h.page=="parts" and h.source==address and kit.scrap==balance,"Locate the existing relic without buying a second copy")
		if i==5:
			h.inspect(address,Gear.SUPPORT+1)
			h.equip()
			check(h.fitted()==item and not h.picked(),"A newly won Firefly fits on the chosen side")
			h.switch("craft")
			pad(JOY_BUTTON_X)
			check(h.page=="parts" and h.port==Gear.SUPPORT+1 and h.fitted()==item and not h.picked(),"Locate on a fitted wing returns to the equipped item")
	while kit.free_slot()>=0:
		kit.collect(kit.roll())
	h.switch("craft")
	tap(KEY_ENTER)
	check(not h.confirmation and kit.scrap==balance and not kit.pending_rewards,"No copy or charge when both bays are full")
	var pending = kit.relic(0)
	kit.collect(pending)
	h.craft.review(h)
	press_button(craft.entry(0))
	press_button(craft.REBUILD)
	check(craft.waiting[0] and is_same(kit.pending_rewards.front(),pending) and kit.scrap==balance,"Full storage keeps an earned reward ahead of any purchase")
	press_button(craft.category_rect(0))
	tap(KEY_ENTER)
	check(not h.confirmation and kit.scrap==balance,"Normal crafting also needs delivery space")

func test():
	seed(7701)
	path = "user://upgrade-%d.json"%Time.get_ticks_usec()
	boot()
	kit = game.gear
	kit.arcade.enter(kit)
	mode.start()
	h = game.ship_ui
	upgrade = h.upgrade
	craft = h.craft
	training()
	tuning()
	masteries()
	blueprints()
	in_flight()
	trophies()
	tap(KEY_ESCAPE)
	check(not h.visible and panel.panel=="" and mode.visible,"One Back closes the entire ship workspace")
	game.free()
	DirAccess.remove_absolute(path)
	print("%d of %d inline equipment checks passed"%[checks-failures,checks])
	quit(int(failures>0))
