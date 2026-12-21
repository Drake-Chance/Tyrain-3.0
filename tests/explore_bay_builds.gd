extends "res://tests/explore_bearing.gd"

const Fits = Gear.Loadouts
const Links = preload("res://world/reactions.gd")
const Powers = preload("res://world/set_powers.gd")
var bay
var gear
var chips
var builds

func test():
	seed(777)
	path = "user://ship-builds-%d.json"%Time.get_ticks_usec()
	boot()
	gear = game.gear
	gear.arcade.enter(gear)
	mode.start()
	bay = game.ship_ui
	chips = bay.chips
	builds = bay.builds
	bay.start("explore",32,-1,"chips")
	day_one()
	thresholds()
	compare_chips()
	saved_ships()
	frames_and_cores()
	sets()
	borrowed()
	capacity()
	game.stop_audio()
	game.free()
	for file in [path,path+".bak",path+".new"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	print("%d of %d ship chip and build checks passed"%[checks-failures,checks])
	quit(int(failures>0))

func day_one():
	var fitted = gear.at(32)
	var spare = gear.at(0)
	click(chips.card(2).get_center())
	check(bay.port==32 and not fitted.has("chip") and is_same(bay.candidate[0],fitted),"A locked socket never previews a fitted chip")
	click(chips.APPLY.get_center())
	check(bay.page=="upgrade" and is_same(bay.item(),fitted),"A locked socket leads to training on the exact fitted part")
	fitted.level = 4
	spare.level = 4
	spare.chip = 3
	bay.inspect(0)
	click(bay.tab(2).get_center())
	click(chips.card(0).get_center())
	check(bay.page=="chips" and not fitted.has("chip") and bay.candidate[0].chip==0,"The projected socket is a copy")
	tap(KEY_ENTER)
	check(fitted.chip==0 and spare.chip==3 and gear.builds.stock[0]==0,"A spare comparison never redirects an install")
	click(chips.RECOVER.get_center())
	check(not spare.has("chip") and gear.builds.stock[3]==2 and fitted.chip==0,"Recover just the selected spare's chip")
	gear.builds.stock[2] = 0
	gear.scrap = Fits.PRICE-1
	tap(KEY_3)
	click(chips.APPLY.get_center())
	check(gear.scrap==Fits.PRICE-1 and fitted.chip==0 and not bay.confirmation,"Insufficient scrap leaves both chips untouched")
	gear.scrap = Fits.PRICE
	tap(KEY_ENTER)
	check(gear.scrap==Fits.PRICE and fitted.chip==0 and bay.confirmation,"The first press quotes a price")
	tap(KEY_1)
	tap(KEY_3)
	tap(KEY_ENTER)
	check(gear.scrap==Fits.PRICE and gear.builds.stock[0]==0,"Changing the highlighted chip cancels the purchase")
	click(chips.APPLY.get_center())
	check(not gear.scrap and fitted.chip==2 and gear.builds.stock[0]==1,"One charge and a full return on replacement")
	pad(JOY_BUTTON_X)
	check(not fitted.has("chip") and gear.builds.stock[2]==1,"The controller returns a mounted chip for free")
	check(is_same(bay.candidate[0],fitted),"The model immediately shows the empty socket")
	pad(JOY_BUTTON_A)
	check(bay.candidate[0].chip==2 and gear.builds.stock[2]==1 and not fitted.has("chip"),"A new preview cannot silently reinstall the returned chip")
	var missile = gear.at(33)
	gear.put(33,null)
	pad(JOY_BUTTON_DPAD_DOWN)
	pad(JOY_BUTTON_A)
	check(bay.page=="parts" and bay.port==33,"An empty socket selects Parts for the same mount")
	gear.put(33,missile)
	tap(KEY_K)

func thresholds():
	gear.builds.stock = [8,8,8,8]
	for dock in Fits.MOUNTS:
		gear.at(dock).level = 4
	game.special.cooldown = 12
	for family in 4:
		for i in 6:
			bay.select_port(Fits.MOUNTS[i])
			tap(KEY_1+family)
			var trial = gear.stats_for(bay.candidate)
			check(Fits.counts(bay.candidate)[family]==i+1,"Preview counts the selected color once")
			click(chips.APPLY.get_center())
			check(gear.stats()==trial,"Preview and actual ship totals agree through the third and sixth sockets")
			check(game.special.kind==(family if i==5 else -1),"Special eligibility follows all six actual chips")
	check(game.special.cooldown==12,"Refitting does not grant another special")
	bay.select_port(72)
	tap(KEY_2)
	pad(JOY_BUTTON_A)
	check(gear.at(72).chip==1 and not gear.at(73).has("chip"),"Wing sockets stay independent")
	check(Links.matches(Links.read(gear.equipped+gear.supports),Links.pair(1,3)),"Weapon colors match the game link detector")

func compare_chips():
	var stock = gear.builds.stock.duplicate()
	var cost = gear.scrap
	bay.select_port(32)
	tap(KEY_3)
	var projected = gear.stats_for(bay.candidate)
	tap(KEY_F2)
	check(game.drill.active and game.drill.comparison_mode() and not game.drill.lab,"F2 compares actual equipment, without a training scenario")
	check(game.gear.at(32).chip==2 and game.stats==projected and game.special.kind==-1,"Replacing the sixth Vortex removes its special in the preview")
	tap(KEY_1)
	check(game.stats==gear.stats() and game.special.kind==3 and not is_same(game.gear.at(32),gear.at(32)),"Current uses an isolated copy with six matching chips")
	check(game.drill.special_ready(game),"A fitted special gets a range button")
	click(game.drill.SPECIAL.get_center())
	game.step(.1)
	check(game.special.active==3 and game.special.cooldown>0 and game.special.cooldown<game.special.COOLDOWN,"A normal comparison special runs and recharges")
	tap(KEY_2)
	check(game.stats==projected and game.special.kind==-1 and game.special.active==-1 and not game.drill.special_ready(game),"Proposed restores the preview and clears the other special")
	tap(KEY_ESCAPE)
	check(game.gear==gear and gear.at(32).chip==3 and gear.builds.stock==stock and gear.scrap==cost,"The range cannot spend or return real chips")
	check(bay.visible and bay.page=="chips" and bay.port==32 and bay.candidate[0].chip==2,"Return directly to the selected socket and preview")

func saved_ships():
	click(bay.tab(3).get_center())
	click(builds.slot(builds.SAVED,0).get_center())
	click(builds.APPLY.get_center())
	var profile = gear.builds
	var original = gear.at(32)
	check(profile.current(gear,0) and profile.holds(original),"Save protects actual part identities")
	gear.move_item(0,32)
	check(not profile.current(gear,0) and is_same(gear.at(0),original),"The saved part may move into cargo")
	bay.inspect(0)
	tap(KEY_1)
	check(is_same(bay.candidate[0],original) and not is_same(gear.at(32),original),"Inspect a saved ship without loading")
	gear.put(0,null)
	tap(KEY_ENTER)
	check(not bay.success and gear.locate(original)<0,"A stale saved address cannot create a replacement item")
	gear.put(0,original)
	pad(JOY_BUTTON_X)
	check(bay.confirmation and profile.holds(original),"The first overwrite is harmless")
	pad(JOY_BUTTON_DPAD_RIGHT)
	check(not bay.confirmation,"Switching slots cancels the overwrite")
	pad(JOY_BUTTON_A)
	check(profile.current(gear,1) and not profile.current(gear,0),"Save a second independent loadout")
	tap(KEY_1)
	pad(JOY_BUTTON_A)
	check(profile.current(gear,0) and bay.source<0,"Recall and retire the old cargo cursor")
	original.level = 7
	check(profile.slots[0][0].level==7,"Saved ships share later upgrades")
	tap(KEY_2)
	click(builds.ALT.get_center())
	click(builds.ALT.get_center())
	check(profile.current(gear,1),"Confirmed overwrite saves the fitted parts")
	tap(KEY_U)
	check(bay.page=="upgrade" and not bay.confirmation and profile.current(gear,1),"The Upgrade shortcut cannot arm a preset clear")
	tap(KEY_P)
	tap(KEY_DELETE)
	check(profile.current(gear,1),"Deleting a preset takes confirmation")
	pad(JOY_BUTTON_RIGHT_STICK)
	check(not profile.slots[1] and profile.current(gear,0) and profile.holds(original),"Clear one ship and preserve the other")

func frames_and_cores():
	click(bay.model.build_link(false).get_center())
	check(bay.page=="builds" and builds.group==builds.FRAME,"The hull shortcut focuses its row")
	click(builds.slot(builds.FRAME,1).get_center())
	check(bay.frame_id==1 and gear.airframe==0,"Inspect a locked airframe")
	tap(KEY_ENTER)
	check(gear.airframe==0,"Locked airframe stays locked")
	gear.records["school"] = {"wins":1,"score":100}
	tap(KEY_ESCAPE)
	mode.arrive(Sector.DRIFT,run.record.gates.get_site("0").pos)
	run.hull = 43
	run.shield = 15
	tap(KEY_I)
	click(bay.model.build_link(false).get_center())
	click(builds.slot(builds.FRAME,1).get_center())
	tap(KEY_ENTER)
	check(gear.airframe==1 and run.hull==43 and run.shield==15,"Swapping ships in Explore never heals the pilot")
	click(bay.model.build_link(true).get_center())
	check(builds.group==builds.CORE,"The core shortcut focuses the rivals")
	click(builds.slot(builds.CORE,3).get_center())
	tap(KEY_ENTER)
	check(gear.core==-1 and bay.core_id==3,"Previewing a rival never captures a core")
	gear.cores[3] = true
	pad(JOY_BUTTON_A)
	check(gear.core==3 and run.stats==gear.stats(),"An owned core changes real ship stats")
	tap(KEY_3)
	tap(KEY_ENTER)
	check(gear.builds.frames[2]==1 and gear.builds.cores[2]==3,"Saved ships include hull and computer")
	var restored = Gear.new()
	check(restored.restore(path) and restored.builds.current(restored,2),"The actual persisted build survives reloading")
	tap(KEY_ESCAPE)
	mode.interact(run.map.closest(run.pos))
	tap(KEY_ENTER)
	tap(KEY_E)
	var cooldown = game.special.cooldown
	check(game.flying and game.trip.active() and cooldown>0,"Launch the Rift and use a real six-chip special")
	game.hull = 56
	game.shield = 12
	tap(KEY_I)
	tap(KEY_P)
	check(bay.visible and bay.field() and game.dock,"Refit within a paused gate flight")
	tap(KEY_1)
	pad(JOY_BUTTON_A)
	check(gear.builds.current(gear,2),"A scrolling flight rejects incompatible saved frames or cores")
	for row in [builds.FRAME,builds.CORE]:
		click(builds.slot(row,0 if row==builds.FRAME else builds.REMOVAL).get_center())
		tap(KEY_ENTER)
		check(gear.airframe==1 and gear.core==3,"A scrolling flight keeps its frame and core")
	tap(KEY_TAB)
	click(bay.parts.cell(0).get_center())
	tap(KEY_ENTER)
	check(not gear.builds.current(gear,2),"Switch to a spare while paused")
	tap(KEY_P)
	tap(KEY_3)
	tap(KEY_ENTER)
	check(gear.builds.current(gear,2),"An in-flight change with matching frame and core can recall parts")
	tap(KEY_K)
	bay.select_port(32)
	for i in [1,3]:
		click(chips.card(i).get_center())
		tap(KEY_ENTER)
		check(game.special.kind==(-1 if i==1 else 3) and game.special.cooldown==cooldown and game.special.active==-1,"Chip changes affect the paused flight without a free special")
	check(game.hull==56 and game.shield==12,"A ship recall and chip swaps do not repair battle damage")
	tap(KEY_ESCAPE)
	game.finish(false)
	tap(KEY_I)
	tap(KEY_P)
	check(bay.visible and bay.origin=="debrief","The same build tools return after a gate flight")
	click(builds.slot(builds.CORE,builds.REMOVAL).get_center())
	tap(KEY_ENTER)
	check(gear.core==-1 and gear.cores[3],"Removing a core retains ownership")
	tap(KEY_ESCAPE)
	game.trip.resume()
	mode.arrive(Sector.PORT)
	tap(KEY_I)
	tap(KEY_P)

func sets():
	var before = gear.equipped+gear.supports
	for i in 6:
		var item = gear.roll(i+2,2,1)
		item.level = 7
		gear.reserve[i] = item
	bay.select_port(32)
	click(builds.slot(builds.SET,1).get_center())
	check(builds.plan.swaps==6 and Powers.full(bay.candidate)==1,"Consider both cargo bays when previewing a family")
	check(builds.plates.power_note(before,bay.candidate)=="Lose Recovery","A new set warns when it would disable a six-chip special")
	click(builds.ALT.get_center())
	check(bay.port==34 and not builds.plan.fixed,"Review the first changed module from an unaffected weapon")
	click(builds.ALT.get_center())
	check(builds.plan.swaps==5 and is_same(bay.candidate[2],before[2]),"Keep an individual installed part")
	var held = bay.candidate
	pad(JOY_BUTTON_X)
	check(builds.plan.swaps==6,"Release the held mount")
	check(builds.plates.power_note(held,bay.candidate)=="Gain Starfall","The last trained piece advertises its set power")
	var trial = bay.candidate.duplicate()
	tap(KEY_ENTER)
	check(bay.confirmation and gear.equipped+gear.supports==before,"Set fitting needs a separate confirmation")
	pad(JOY_BUTTON_A)
	check(gear.equipped+gear.supports==trial and game.set_power.kind==1,"Apply the proposed set and unlock its power")
	check(builds.review(bay)<0 and not builds.plan.fixed,"A finished set offers no redundant keep operation")
	check(is_same(gear.builds.slots[2][3],before[3]) and gear.locate(before[3])>=0,"A set fit cannot overwrite saved ships")
	gear.cargo[15] = gear.graft(8)
	click(builds.slot(builds.SET,3).get_center())
	check(not is_same(bay.candidate[8],bay.candidate[9]),"A single living wing cannot be projected twice")

func borrowed():
	var state = gear.builds.encode(gear)
	pad(JOY_BUTTON_Y)
	check(game.drill.active and game.set_power.kind==3 and game.gear!=gear,"Try a full set on loan")
	check(game.drill.lab and game.hull<game.stats[5],"Bloodroot trial can demonstrate hull repair")
	tap(KEY_SPACE)
	game.step(1./60)
	check(game.set_power.calls==1,"A loaned set starts with enough charge to use its power")
	game.drill.stop(game)
	check(bay.visible and bay.page=="builds" and game.gear==gear,"The range returns to the same tool and real gear")
	click(builds.slot(builds.CORE,1).get_center())
	click(builds.ALT.get_center())
	check(game.drill.active and game.drill.duel==1 and not gear.cores[1],"Rival training cannot award a core")
	game.drill.stop(game)
	click(bay.tab(2).get_center())
	click(chips.card(2).get_center())
	click(chips.offer(0).get_center())
	check(game.drill.active and game.special.kind==2,"Try six matching chips")
	click(chips.Lab.SKILL.get_center())
	game.step(1./60)
	check(game.special.volley==1 and game.special.cooldown>0,"The borrowed special can fire from the range button")
	game.drill.stop(game)
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	pad(JOY_BUTTON_BACK)
	var pair = Links.pair(2,0)
	check(game.drill.active and Links.matches(game.reactions.socket,pair),"Controller tests the selected two-color reaction")
	game.drill.stop(game)
	check(not game.drill.lab and gear.builds.encode(gear)==state and bay.page=="chips" and bay.visible,"Training leaves every saved address and chip intact")

func capacity():
	var slot = 1
	var wing = gear.at(72)
	gear.put(72,null)
	gear.builds.assign(gear,slot)
	gear.put(72,wing)
	for i in gear.END:
		if not gear.at(i):
			gear.put(i,gear.roll())
	tap(KEY_P)
	tap(KEY_2)
	tap(KEY_ENTER)
	check(is_same(gear.at(72),wing) and not bay.success,"A full hold rejects unsafe recall without displacing a wing")
	var free = gear.END-4
	gear.put(free,null)
	tap(KEY_ENTER)
	check(not gear.at(72) and gear.locate(wing)==free,"Free space allows exact empty-mount recall")
