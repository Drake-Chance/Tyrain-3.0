extends "res://tests/explore_bay_builds.gd"

# Use actual Ship clicks and controller events. Only XP and additional loot
# are supplied here. The starter chips, socket prices and links are live.
func test():
	seed(778)
	path = "user://ship-links-%d.json"%Time.get_ticks_usec()
	boot()
	tap(KEY_ENTER)
	tap(KEY_ENTER)
	gear = game.gear
	bay = game.ship_ui
	chips = bay.chips
	first_pair()
	all_colors()
	spare_and_duplicate()
	paid_socket()
	powers()
	flight()
	all_combinations()
	game.stop_audio()
	game.free()
	for file in [path,path+".bak",path+".new"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	print("%d of %d Ship weapon link checks passed"%[checks-failures,checks])
	quit(int(failures>0))

func first_pair():
	tap(KEY_I)
	click(bay.tab(2).get_center())
	click(bay.model.tile(0).get_center())
	var credits = gear.scrap
	check(bay.visible and bay.page=="chips" and gear.builds.stock==[1,1,1,1],"Starter stock is available in Ship")
	check(not chips.suggestion(bay) and chips.hint(bay).contains("two level 4 weapons"),"Explain why two eligible weapons are needed")
	click(chips.APPLY.get_center())
	check(bay.page=="upgrade" and bay.port==32,"A locked gun links directly to its training")
	gear.reward(240)
	tap(KEY_K)
	click(chips.APPLY.get_center())
	check(gear.at(32).chip==0 and not run.links.enabled,"The first weapon takes one color")
	var target = chips.suggestion(bay)
	check(target.mount==1 and target.chip==1 and target.pair==Links.BREACH,"Offer free Bastion on the fitted launcher")
	click(bay.model.tile(1).get_center())
	check(chips.pairing(bay).contains("Bastion") and chips.pairing(bay).contains("Breach"),"Manual weapon selection points to the free color too")
	click(bay.model.tile(0).get_center())
	click(chips.NEXT.get_center())
	check(bay.port==33 and bay.source==-1 and bay.candidate[1].chip==1,"Next weapon previews the second socket")
	check(not gear.at(33).has("chip") and gear.builds.stock[1]==1 and not run.links.enabled,"A suggestion cannot spend or fit anything")
	check(chips.pairing(bay).contains("Main gun + Missiles") and bay.hint().contains("Gain Breach"),"Preview names both weapons and the new link")
	click(chips.APPLY.get_center())
	check(gear.scrap==credits and gear.builds.stock==[0,0,1,1],"The first link is free")
	check(run.links.enabled and run.links.socket==[0,1,-1,-1,-1] and bay.status.contains("Breach"),"Live Explore weapons are linked")

func all_colors():
	tap(KEY_L)
	check(bay.port==72 and chips.chip==2 and not gear.at(72).has("chip"),"Keyboard points to the left wing with an unused color")
	check(bay.hint().contains("Arc flash") and bay.hint().contains("Induction"),"A single chip can unlock multiple links")
	pad(JOY_BUTTON_A)
	pad(JOY_BUTTON_LEFT_STICK)
	check(bay.port==73 and chips.chip==3 and not gear.at(73).has("chip"),"Stick click suggests the right wing independently")
	pad(JOY_BUTTON_A)
	check(chips.link_total(run.links.socket)==6 and not chips.suggestion(bay),"Four distinct weapon chips unlock all six links without another prompt")
	check(bay.hint().contains("1.4 s cooldown") and bay.hint().contains("main gun"),"Explain the shared rearm time when multiple links are possible")
	check(chips.return_effect(bay,Fits.counts(bay.candidate)).contains("3 links"),"Removing the only Vortex warns about three broken links")
	tap(KEY_2)
	check(bay.hint().contains("Lose Flare, Stasis, Surge"),"Report losses outside the selected pair list too")
	var before = gear.scrap
	tap(KEY_ENTER)
	check(bay.confirmation and bay.status.contains("Lose Flare") and gear.scrap==before,"The cost confirmation preserves the loss warning")
	tap(KEY_4)
	check(not bay.confirmation and chips.link_total(run.links.socket)==6,"Backing out leaves all six links intact")

func spare_and_duplicate():
	var spare = gear.at(0)
	spare.level = 4
	spare.chip = 1
	click(bay.tab(0).get_center())
	click(bay.parts.cell(0).get_center())
	check(bay.hint().contains("Lose Breach, Arc flash, Flare"),"Parts warns about the same losses as Chips")
	tap(KEY_K)
	check(not chips.suggestion(bay),"Keep spare chip recovery unambiguous")
	click(chips.RECOVER.get_center())
	check(not spare.has("chip") and gear.at(32).chip==0 and gear.builds.stock[1]==1,"Only the spare's chip returned")
	click(bay.model.tile(10).get_center())
	tap(KEY_2)
	tap(KEY_ENTER)
	check(chips.link_total(run.links.socket)==6,"Duplicated color adds no extra pair")
	click(bay.model.tile(1).get_center())
	pad(JOY_BUTTON_X)
	check(not bay.status.contains("Lose") and chips.link_total(run.links.socket)==6,"The aft gun sustains the launcher's links")
	tap(KEY_2)
	tap(KEY_ENTER)
	check(chips.link_total(run.links.socket)==6,"Reinstall a returned chip without spending")

func paid_socket():
	click(bay.model.tile(0).get_center())
	tap(KEY_R)
	check(bay.status.contains("Lose Breach") and chips.link_total(run.links.socket)==3,"Remove the last weapon with this color")
	click(bay.model.tile(2).get_center())
	tap(KEY_1)
	tap(KEY_ENTER)
	check(gear.at(34).chip==0 and not gear.builds.stock[0] and chips.link_total(run.links.socket)==3,"A targeting socket is not a weapon")
	var credits = gear.scrap
	tap(KEY_L)
	check(bay.port==32 and chips.chip==0 and gear.scrap==credits and not gear.at(32).has("chip"),"An out-of-stock suggestion is also just a preview")
	tap(KEY_ENTER)
	check(bay.confirmation and gear.scrap==credits,"Confirm before paying for an additional chip")
	tap(KEY_ENTER)
	check(gear.scrap==credits-Fits.PRICE and chips.link_total(run.links.socket)==6,"Charge once and restore all six links")
	var restored = Gear.new()
	check(restored.restore(path) and Links.read(restored.equipped+restored.supports)==run.links.socket,"The pilot file restores all five weapon colors")

func powers():
	game.keys.codes[10] = KEY_H
	bay.pad = false
	check(chips.controls(bay).contains("Explore [R]") and chips.controls(bay).contains("tests [H]"),"Test fire and gates use the pilot's binding")
	bay.pad = true
	check(chips.controls(bay).contains("Explore [LT]") and chips.controls(bay).contains("tests [Y]"),"Both controller bindings are visible")
	game.keys.codes[10] = KEY_E
	var parts = gear.equipped+gear.supports
	check(chips.effect(Links.SURGE,parts).contains("auto-fires"),"Surge explains the automatic shot")
	parts[0] = null
	check(chips.effect(Links.SURGE,parts).contains("Fit a main gun"),"Explain the gun requirement for Surge")
	gear.scrap = Fits.PRICE*5
	for i in range(3,8):
		click(bay.model.tile(i).get_center())
		tap(KEY_4)
		tap(KEY_ENTER)
		tap(KEY_ENTER)
	check(run.special.kind==3 and game.special.kind==3 and gear.scrap==0,"One wing and five utility sockets grant Recovery for both flight types")
	check(chips.link_total(run.links.socket)==6,"A special need not displace any links")
	click(bay.model.tile(9).get_center())
	var warning = chips.return_effect(bay,Fits.counts(bay.candidate))
	check(warning.contains("Recovery") and warning.contains("3 links"),"Warn when a single return would lose both power types")

func flight():
	tap(KEY_ESCAPE)
	mode.arrive(Sector.DRIFT,run.record.gates.get_site("0").pos)
	mode.interact(run.map.closest(run.pos))
	tap(KEY_ENTER)
	check(game.flying and game.special.kind==3 and chips.link_total(game.reactions.socket)==6,"Carry the actual ship through the stargate")
	tap(KEY_I)
	tap(KEY_K)
	click(bay.model.tile(9).get_center())
	click(chips.RETURNS.get_center())
	check(bay.field() and game.special.kind<0 and chips.link_total(game.reactions.socket)==3,"Link and special losses affect the paused gate flight")
	click(bay.model.tile(0).get_center())
	click(chips.NEXT.get_center())
	check(bay.port==73 and chips.chip==3,"Find the empty wing socket during a gate flight")
	tap(KEY_ENTER)
	check(game.special.kind==3 and chips.link_total(game.reactions.socket)==6,"The free return recovers both powers")
	tap(KEY_ESCAPE)
	check(game.flying and not game.dock,"Return directly to flight")

func all_combinations():
	var valid = true
	for state in 3125:
		var n = state
		var colors = []
		for slot in Links.MOUNTS.size():
			colors.append(n%5-1)
			n /= 5
		var count = 0
		for c in 4:
			count += int(c in colors)
		valid = valid and chips.link_total(colors)==count*(count-1)/2
	check(valid,"All 3,125 combinations of empty and occupied weapon sockets count distinct pairs")
