extends "res://tests/expedition.gd"

# Drive the one shared Ship node, covering identity across purchases, previews,
# storage sorting, mounting and gate pauses with real input events.
var kit
var bay

func choose(rect):
	var event = InputEventMouseButton.new()
	event.position = rect.get_center()
	event.button_index = MOUSE_BUTTON_LEFT
	for down in [true,false]:
		event.pressed = down
		game._input(event)

func hover(p):
	var event = InputEventMouseMotion.new()
	event.position = p
	event.relative = Vector2(20,5)
	game._input(event)

func axis(id,value):
	var event = InputEventJoypadMotion.new()
	event.axis = id
	event.axis_value = value
	event.device = 0
	game._input(event)

func other_editors():
	return game.browsing_gear() or game.comparison.visible or game.picker.listed or game.yard.visible or game.loadout.visible or game.workshop.visible or game.tuning.visible or game.master_panel.visible or game.storage.visible

func expect_part(item,target,context):
	check(bay.visible and not other_editors() and is_same(bay.item(),item),context+" inspects the exact copy in Ship")
	var mount = bay.PORTS.find(target)
	check(bay.port==target and kit.mount_type(target)==item.slot,context+" targets the correct mount")
	if bay.page=="parts":
		var projected = kit.equipped+kit.supports
		projected[mount] = item
		check(is_same(bay.candidate[mount],item),context+" projects the specific copy")
		check(kit.stats_for(bay.candidate)==kit.stats_for(projected),context+" projected stats match the real slots")

func starter():
	var old = kit.equipped[0]
	var spare = kit.cargo[0]
	choose(panel.BAG)
	expect_part(spare,32,"First look")
	hover(bay.model.tile(4).get_center())
	expect_part(spare,32,"Moving over the shield")
	choose(bay.model.tile(0))
	hover(bay.parts.cell(0).get_center())
	expect_part(old,32,"Moving over a matching spare")
	choose(bay.parts.cell(0))
	tap(KEY_DELETE)
	check(bay.confirmation.begins_with("sell"),"Salvage waits for a second action")
	choose(bay.BACK)
	check(not bay.visible and panel.panel=="" and is_same(kit.cargo[0],spare),"Back cancels without a second exit")
	tap(KEY_I)
	choose(bay.parts.cell(0))
	tap(KEY_V)
	tap(KEY_V)
	check(bay.model.viewer.active() and bay.model.viewer.index==0,"Switch to the middle inspection angle")
	tap(KEY_X)
	check(not bay.confirmation.is_empty(),"Arm a sale before testing")
	choose(bay.TEST)
	check(not bay.visible and game.drill.active and game.drill.comparison_mode(),"One click starts a proposed trial")
	check(not is_same(game.gear,kit) and game.gear.equipped[0]==spare and not is_same(game.gear.equipped[0],spare),"Trial uses a deep clone")
	tick(12)
	choose(game.drill.comparison(0))
	check(game.gear.equipped[0]==old and game.drill.stage_id==0,"Compare with original")
	tap(KEY_2)
	check(game.gear.equipped[0]==spare and game.drill.stage_id==1,"Compare with candidate")
	game.gear.equipped[0].level += 1
	game.persist()
	choose(game.drill.RETURN)
	var saved = Gear.new()
	check(saved.restore(path) and saved.equipped[0]==old and saved.cargo[0]==spare,"Saving during a trial cannot install or level a part")
	expect_part(spare,32,"After test fire")
	check(bay.model.viewer.active() and bay.model.viewer.index==0 and bay.confirmation.is_empty(),"Restore inspection angle and discard pending sale")
	choose(bay.model.viewer.BACK)
	check(not game.drill.comparison_mode() and not bay.previewing,"Trial state cleared")
	choose(bay.parts.EQUIP)
	expect_part(spare,32,"Equip")
	check(is_same(kit.cargo[0],old),"Only the displaced weapon goes to cargo")
	choose(bay.parts.cell(0))
	expect_part(old,32,"New selection during installation")
	tap(KEY_ENTER)
	check(bay.visible and is_same(kit.equipped[0],old),"Enter applies without leaving Ship")
	tap(KEY_ESCAPE)
	tap(KEY_O)
	expect_part(old,32,"Port shortcut")
	tap(KEY_O)
	check(not bay.visible and mode.visible and panel.panel=="","Alias closes directly to Explore")

func controller():
	axis(JOY_AXIS_TRIGGER_RIGHT,.96)
	axis(JOY_AXIS_LEFT_X,.85)
	pad(JOY_BUTTON_RIGHT_STICK)
	axis(JOY_AXIS_TRIGGER_RIGHT,.95)
	axis(JOY_AXIS_LEFT_X,.94)
	check(bay.visible and bay.page=="parts" and bay.port==32,"Held steering and fire cannot move focus")
	axis(JOY_AXIS_TRIGGER_RIGHT,0)
	axis(JOY_AXIS_LEFT_X,0)
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	var spare = kit.at(0)
	expect_part(spare,32,"RB previews a matching spare")
	for i in range(1,6):
		axis(JOY_AXIS_TRIGGER_RIGHT,.96)
		axis(JOY_AXIS_TRIGGER_RIGHT,.81)
		axis(JOY_AXIS_TRIGGER_RIGHT,0)
		check(bay.page==bay.PAGES[i] and bay.pad,"One trigger press moves one tool")
		expect_part(spare,32,"Inline "+bay.page)
		if bay.page=="chips":
			var wallet = kit.scrap
			var locked = kit.protected_item(spare)
			tap(KEY_DELETE)
			tap(KEY_DELETE)
			tap(KEY_L)
			check(is_same(kit.at(0),spare) and kit.scrap==wallet and kit.protected_item(spare)==locked,"Hidden spare cannot be sold or pinned from another tool")
	for i in range(5):
		axis(JOY_AXIS_TRIGGER_LEFT,.97)
		axis(JOY_AXIS_TRIGGER_LEFT,0)
	expect_part(spare,32,"Cycling back")
	for i in range(1,12):
		axis(JOY_AXIS_LEFT_X,.9)
		axis(JOY_AXIS_LEFT_X,.77)
		axis(JOY_AXIS_LEFT_X,0)
		check(bay.port==bay.PORTS[i%11],"Controller reaches mount "+str(i))
	for i in 6:
		var gate_site = kit.arcade.gates.get_site(str(i/2))
		var hint = game.loadout.rival_gate(kit,i)
		check(hint.contains(Sector.NAMES[gate_site.area]) and hint.contains(gate_site.title) and hint.ends_with("2" if i%2==0 else "5"),"Rival %d names the right gate and wave"%i)
	pad(JOY_BUTTON_START)
	check(game.drill.active,"Start tests a candidate in port")
	pad(JOY_BUTTON_DPAD_UP)
	check(game.drill.stage_id==0,"D-pad selects fitted sample")
	pad(JOY_BUTTON_DPAD_DOWN)
	check(game.drill.stage_id==1,"D-pad selects proposed sample")
	pad(JOY_BUTTON_START)
	expect_part(spare,32,"Back from controller test")
	pad(JOY_BUTTON_B)
	check(mode.visible and panel.panel=="","B returns directly to Explore")

func wings():
	kit.put(4,kit.supports[0])
	kit.supports[0] = null
	run.refresh()
	var right = kit.supports[1]
	tap(KEY_I)
	choose(bay.model.tile(9))
	tap(KEY_R)
	check(not bay.confirmation.is_empty() and is_same(kit.supports[1],right),"Removing a fitted part requires confirmation")
	tap(KEY_R)
	check(not kit.supports[0] and not kit.supports[1] and bay.port==73 and not bay.picked(),"Both sockets can be emptied")
	choose(bay.parts.cell(bay.index_of(kit.locate(right))))
	expect_part(right,73,"Refitting with two empty wings")
	tap(KEY_T)
	check(bay.source>=Gear.RESERVE,"Move switches to reserve")
	expect_part(right,73,"After moving a right sidekick")
	choose(bay.tab(5))
	tap(KEY_S)
	tap(KEY_E)
	expect_part(right,73,"After sorting")
	tap(KEY_E)
	check(is_same(kit.supports[1],right) and not kit.supports[0],"The right wing stays on the right")
	tap(KEY_ESCAPE)
	kit.supports[0] = kit.at(4)
	var left = kit.supports[0]
	var clone = kit.roll(8,2,2)
	for i in 64:
		kit.put(bay.address(i),clone.duplicate(true))
	run.refresh()
	tap(KEY_I)
	choose(bay.model.tile(9))
	choose(bay.parts.cell(38))
	var choice = kit.at(46)
	expect_part(choice,73,"Ship with 64 lookalikes")
	pad(JOY_BUTTON_X)
	expect_part(choice,72,"Preview on the other wing")
	pad(JOY_BUTTON_X)
	for i in 64:
		check(bay.port==73 and is_same(bay.candidate[8],left) and is_same(bay.candidate[9],kit.at(bay.source)),"Shoulder browsing keeps opposite wing intact on copy "+str(i))
		pad(JOY_BUTTON_RIGHT_SHOULDER)
	expect_part(choice,73,"Wrapping the list")
	hover(bay.model.tile(8).get_center())
	expect_part(choice,73,"Hovering over the opposite wing")
	pad(JOY_BUTTON_A)
	check(is_same(kit.supports[1],choice) and is_same(kit.supports[0],left) and is_same(kit.at(46),right),"Fit the exact right-side copy in full bays")
	tap(KEY_R)
	tap(KEY_R)
	check(is_same(kit.supports[1],choice) and is_same(kit.at(46),right),"No room for an unequip never discards a part")
	pad(JOY_BUTTON_B)
	check(mode.visible and panel.panel=="","No intervening cargo screen")

func gate():
	mode.jump(1)
	var marker = run.record.gates.get_site("0")
	run.pos = marker.pos
	tap(KEY_E)
	check(panel.panel=="gate","Rift briefing")
	tap(KEY_RIGHT)
	tap(KEY_O)
	check(bay.visible and not bay.home() and game.away_from_port(),"Ship during briefing")
	var level = game.difficulty
	var credits = kit.scrap
	tap(KEY_H)
	tap(KEY_DELETE)
	tap(KEY_DELETE)
	check(bay.confirmation.is_empty() and kit.scrap==credits and level==game.difficulty,"Port-only actions stay blocked at the gate")
	pad(JOY_BUTTON_B)
	check(mode.visible and panel.panel=="gate" and game.trip.rank==1,"Back restores the same gate selection")
	tap(KEY_F2)
	check(game.school.active and not bay.visible,"Briefing lends a training ship")
	game.school.stop(game,true)
	tap(KEY_ENTER)
	check(bay.visible and not bay.home() and bay.origin=="school" and not other_editors(),"School report opens the same Ship at the gate")
	tap(KEY_ESCAPE)
	check(panel.panel=="gate" and mode.visible and game.trip.rank==1,"Leaving the report restores gate configuration")
	tap(KEY_LEFT)
	tap(KEY_ENTER)
	tick(4)
	check(game.flying and not game.dock,"Gate launch")
	tap(KEY_I)
	check(game.flying and bay.visible and bay.field() and not other_editors(),"Pause into Ship")
	choose(bay.tab(1))
	var active_port = bay.port
	tap(KEY_V)
	check(bay.model.viewer.active(),"Inspect ship in 3D in flight")
	for y in [1,-1]:
		axis(JOY_AXIS_RIGHT_Y,.91*y)
		axis(JOY_AXIS_RIGHT_Y,0)
		check(not bay.visible and (game.flight_log.visible if y>0 else game.front.visible),"Flick right stick vertically to view log or settings")
		pad(JOY_BUTTON_B)
		check(bay.visible and bay.model.viewer.active() and bay.page=="upgrade" and bay.port==active_port,"Recover exact inspection context from report or settings")
	for dialog in [bay.PREFS,bay.END]:
		choose(dialog)
		check(game.front.visible and not bay.visible and not other_editors(),"No old hangar behind settings or withdraw")
		pad(JOY_BUTTON_B)
		check(bay.visible and bay.page=="upgrade" and bay.port==active_port,"Cancel returns to original mount and tool")
	pad(JOY_BUTTON_B)
	check(game.flying and not game.dock,"Back resumes flight")
	tap(KEY_I)
	tap(KEY_END)
	tap(KEY_RIGHT)
	tap(KEY_ENTER)
	pad(JOY_BUTTON_X)
	check(bay.visible and bay.origin=="debrief" and not bay.home(),"X inspects rewards after withdrawing")
	pad(JOY_BUTTON_B)
	tap(KEY_ENTER)
	check(mode.visible and not game.flying and not game.trip.active(),"Ending a sortie returns to Explore")

func test():
	seed(1197)
	path = "user://explore-outfit-%d.json"%Time.get_ticks_usec()
	boot()
	kit = game.gear
	bay = game.ship_ui
	tap(KEY_ENTER)
	tap(KEY_ENTER)
	starter()
	controller()
	wings()
	gate()
	game.free()
	DirAccess.remove_absolute(path)
	print("%d of %d shared Ship checks passed"%[checks-failures,checks])
	quit(int(failures>0))
