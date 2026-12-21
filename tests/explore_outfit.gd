extends "res://tests/expedition.gd"

# Exercise the same selection used by the hangar renderer through real mouse,
# keyboard and controller routes. Repeated rolls are deliberately distinct.
var kit

func choose(rect):
	var event = InputEventMouseButton.new()
	event.position = rect.get_center()
	event.button_index = MOUSE_BUTTON_LEFT
	for down in [true,false]:
		event.pressed = down
		game._input(event)

func hover(address):
	var event = InputEventMouseMotion.new()
	event.position = game.slot_rect(address).get_center()
	event.relative = Vector2(20,5)
	game._input(event)

func axis(id,value):
	var event = InputEventJoypadMotion.new()
	event.axis = id
	event.axis_value = value
	event.device = 0
	game._input(event)

func expect_part(item,target,context):
	var view = game.Outfit.selection(game)
	check(game.browsing_gear() and is_same(view.item,item),context+" inspects the exact copy")
	check(view.port==target and Gear.Loadouts.MOUNTS[view.focus]==target,context+" targets the correct mount")
	if not view.fitted:
		check(game.fitting_port(item)==target,context+" the action agrees with the preview")
	if not view.removing:
		check(is_same(view.parts[view.focus],item),context+" the model shows the chosen part")
	check(view.stats==kit.stats_for(view.parts),context+" the stats describe the model")

func starter():
	var old = kit.equipped[0]
	var spare = kit.cargo[0]
	choose(panel.BAG)
	choose(panel.Outfit)
	expect_part(spare,32,"First look")
	hover(36)
	expect_part(spare,32,"Moving over the shield")
	choose(game.slot_rect(32))
	hover(0)
	expect_part(old,32,"Moving over a matching spare")
	choose(game.picker.LIST)
	check(game.picker.listed,"List shows a real alternative")
	expect_part(spare,32,"List")
	choose(game.comparison.OPEN)
	check(game.comparison.visible and is_same(game.comparison.proposed[0],spare),"Compare sees the same spare")
	choose(game.comparison.BACK)
	tap(KEY_ESCAPE)
	check(not game.picker.listed,"Escape closes the list before leaving Outfit")
	expect_part(spare,32,"Closing comparison and list")
	choose(game.picker.LIST)
	choose(game.MENU)
	check(game.browsing_gear() and not game.picker.listed,"Close list returns to this spare in the grid")
	tap(KEY_DELETE)
	check(game.confirm,"Salvage waits for a second action")
	choose(game.MENU)
	check(game.browsing_gear() and not game.confirm and is_same(kit.cargo[0],spare),"Cancel disarms salvage without leaving Outfit")
	choose(game.Outfit.EQUIP)
	expect_part(spare,32,"Equip")
	check(is_same(kit.cargo[0],old),"Only the displaced weapon goes to cargo")
	choose(game.slot_rect(0))
	expect_part(old,32,"New selection during installation")
	check(not game.Outfit.selection(game).changed,"The previous installation no longer owns the preview")
	tap(KEY_F3)
	check(game.front.visible and game.front.page==game.Frontend.Page.OPTIONS,"Outfit settings shortcut")
	tap(KEY_ESCAPE)
	expect_part(old,32,"Leaving settings")
	tap(KEY_ENTER)
	check(mode.visible and panel.panel=="stash" and not game.trip.active(),"Enter returns to cargo")
	tap(KEY_ESCAPE)
	tap(KEY_O)
	expect_part(old,32,"Port shortcut")
	tap(KEY_ENTER)
	check(mode.visible and panel.panel=="","Outfit opened in port returns to Explore")

func controller():
	pad(JOY_BUTTON_RIGHT_STICK)
	var spare = kit.at(game.selected)
	expect_part(spare,32,"Stick click in port")
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	check(game.loadout.visible and game.loadout.page==0,"RB opens chip sockets")
	pad(JOY_BUTTON_START)
	check(game.front.visible and game.front.page==game.Frontend.Page.OPTIONS,"RB then Start opens settings")
	pad(JOY_BUTTON_B)
	expect_part(spare,32,"Back from pad settings")
	for button in [JOY_BUTTON_LEFT_STICK,JOY_BUTTON_LEFT_SHOULDER]:
		pad(JOY_BUTTON_RIGHT_SHOULDER)
		pad(button)
		if button==JOY_BUTTON_LEFT_STICK:
			check(game.comparison.visible and is_same(game.comparison.proposed[0],spare),"RB then LS compares this spare")
		else:
			check(game.yard.visible and game.yard.mount==0 and game.yard.sources[game.yard.mode]==game.selected,"RB then LB inspects this spare")
		pad(JOY_BUTTON_B)
		expect_part(spare,32,"Returning from the ship tools")
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	for i in 3:
		pad(JOY_BUTTON_Y)
		check(game.loadout.visible and game.loadout.page==i+1,"Cycle to Builds tab "+str(i+1))
	for i in 6:
		var gate = kit.arcade.gates.get_site(str(i/2))
		var hint = game.loadout.rival_gate(kit,i)
		check(hint.contains(Sector.NAMES[gate.area]) and hint.contains(gate.title) and hint.ends_with("2" if i%2==0 else "5"),"Rival %d names the right gate and wave"%i)
	pad(JOY_BUTTON_B)
	pad(JOY_BUTTON_LEFT_SHOULDER)
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	check(game.tuning.visible and is_same(game.tuning.item,spare),"LB then RB tunes the selected item")
	pad(JOY_BUTTON_B)
	expect_part(spare,32,"Leaving tuning")
	pad(JOY_BUTTON_START)
	check(mode.visible and panel.panel=="","Start returns directly to Explore")

func wings():
	kit.put(4,kit.supports[0])
	kit.supports[0] = null
	run.refresh()
	var right = kit.supports[1]
	tap(KEY_O)
	choose(game.slot_rect(73))
	tap(KEY_E)
	check(not kit.supports[0] and not kit.supports[1] and game.Outfit.selection(game).removing,"Both sockets clear while the part leaves")
	expect_part(right,73,"Removing the last sidekick")
	game.refit.tick(game,3)
	expect_part(right,73,"Refitting with two empty wings")
	tap(KEY_T)
	check(game.bay==1,"Move switches to Reserve")
	expect_part(right,73,"After moving a right sidekick")
	choose(game.picker.CLEAR)
	tap(KEY_HOME)
	expect_part(right,73,"Sorting an unfiltered right sidekick")
	tap(KEY_E)
	check(is_same(kit.supports[1],right) and not kit.supports[0],"The right wing stays on the right")
	tap(KEY_ENTER)
	kit.supports[0] = kit.at(4)
	var left = kit.supports[0]
	var clone = kit.roll(8,2,2)
	for i in 64:
		kit.put(panel.address(i),clone.duplicate(true))
	run.refresh()
	tap(KEY_I)
	choose(panel.mounts.tile(9))
	choose(panel.row(38))
	var choice = kit.at(46)
	choose(panel.Outfit)
	expect_part(choice,73,"Cargo to Outfit with 64 lookalikes")
	pad(JOY_BUTTON_X)
	axis(JOY_AXIS_RIGHT_Y,.9)
	axis(JOY_AXIS_RIGHT_Y,0)
	check(game.picker.listed and game.picker.page(kit.alternatives(73),game.selected)==7,"Open the page containing the exact copy")
	for i in 64:
		var current = kit.at(game.selected)
		var view = game.Outfit.selection(game)
		check(view.focus==9 and is_same(view.parts[8],left) and is_same(view.parts[9],current),"Right stick keeps the opposite wing intact on copy "+str(i))
		axis(JOY_AXIS_RIGHT_X,.9)
		axis(JOY_AXIS_RIGHT_X,0)
	expect_part(choice,73,"Wrapping the list")
	axis(JOY_AXIS_RIGHT_Y,-.96)
	axis(JOY_AXIS_RIGHT_Y,0)
	check(not game.picker.listed,"Flick up returns to grid")
	hover(72)
	expect_part(choice,73,"Hovering over the opposite wing")
	pad(JOY_BUTTON_A)
	check(is_same(kit.supports[1],choice) and is_same(kit.supports[0],left) and is_same(kit.at(46),right),"Fit the exact right-side copy in full bays")
	pad(JOY_BUTTON_A)
	check(is_same(kit.supports[1],choice) and is_same(kit.at(46),right),"No room for an unequip never discards a part")
	pad(JOY_BUTTON_START)
	check(mode.visible and panel.panel=="stash" and panel.right_wing and panel.selected==38,"Back to the displaced copy in cargo")
	tap(KEY_ESCAPE)

func gate():
	mode.jump(1)
	var marker = run.record.gates.get_site("0")
	run.pos = marker.pos
	tap(KEY_E)
	check(panel.panel=="gate","Rift briefing")
	tap(KEY_RIGHT)
	tap(KEY_O)
	check(game.browsing_gear() and game.away_from_port(),"Outfit during briefing")
	var level = game.difficulty
	var credits = kit.scrap
	tap(KEY_H)
	tap(KEY_DELETE)
	tap(KEY_DELETE)
	check(not game.confirm and kit.scrap==credits and level==game.difficulty,"Port-only actions stay blocked at the gate")
	pad(JOY_BUTTON_START)
	check(mode.visible and panel.panel=="gate" and game.trip.rank==1,"Start restores the same gate selection")
	tap(KEY_LEFT)
	tap(KEY_ENTER)
	tick(4)
	check(game.flying and not game.dock,"Gate launch")
	tap(KEY_I)
	check(game.flying and game.browsing_gear(),"Pause into Outfit")
	pad(JOY_BUTTON_START)
	check(game.flying and not game.dock,"Start resumes flight")
	tap(KEY_I)
	tap(KEY_END)
	tap(KEY_RIGHT)
	tap(KEY_ENTER)
	tap(KEY_ENTER)
	check(mode.visible and not game.flying and not game.trip.active(),"Ending a sortie returns to Explore")

func test():
	seed(1197)
	path = "user://explore-outfit-%d.json"%Time.get_ticks_usec()
	boot()
	kit = game.gear
	tap(KEY_ENTER)
	tap(KEY_ENTER)
	starter()
	controller()
	wings()
	gate()
	game.free()
	DirAccess.remove_absolute(path)
	print("%d of %d Outfit checks passed"%[checks-failures,checks])
	quit(int(failures>0))
