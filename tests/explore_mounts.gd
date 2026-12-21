extends "res://tests/expedition.gd"

var picker
var kit

func trigger(value):
	var ev = InputEventJoypadMotion.new()
	ev.device = 0
	ev.axis = JOY_AXIS_TRIGGER_RIGHT
	ev.axis_value = value
	game._input(ev)

func slot():
	return panel.address(panel.selected)

func item():
	return kit.at(slot())

func mount(index):
	click(picker.tile(index).get_center())

func layout():
	var occupied = [panel.SELL,panel.NEW,panel.GO,panel.Outfit,panel.MANAGE,panel.CLOSE,panel.OTHER,panel.EXTRA]
	var controls = [picker.TOGGLE,picker.PREV,picker.NEXT]
	for i in picker.PORTS.size():
		controls.append(picker.tile(i))
	for i in 64:
		controls.append(panel.row(i).grow(2))
		check(picker.index_of(panel.address(i))==i,"Display and storage resolve to the same slot %d"%i)
	for rect in controls:
		var free = panel.FULL.encloses(rect)
		for used in occupied:
			free = free and not rect.intersects(used)
		check(free,"Unobstructed target at "+str(rect.position))
		occupied.append(rect)

func starter():
	tap(KEY_I)
	check(panel.panel=="stash" and picker.port<0,"All items are visible on entry")
	layout()
	var spare = item()
	var installed = kit.equipped[0]
	var scrap = kit.scrap
	var autofire = game.options.values.auto_fire
	mount(0)
	check(picker.port==32 and is_same(item(),spare) and kit.title(item())=="Twin lance","Starter gun comparison selects the exact spare")
	tap(KEY_F)
	check(picker.port<0 and game.options.values.auto_fire==autofire,"Cargo shortcut leaves flight preferences alone")
	tap(KEY_X)
	check(panel.selling,"Arm a sale before selecting another mount")
	mount(9)
	check(picker.empty(panel) and panel.selected==-1 and item()==null and not panel.selling,"No match clears the prior item and sale")
	for key in [KEY_ENTER,KEY_X,KEY_X,KEY_T]:
		tap(key)
	check(kit.scrap==scrap and is_same(kit.at(0),spare) and is_same(kit.equipped[0],installed),"No stale sale, transfer or equip on an empty match")
	click(picker.TOGGLE.get_center())
	check(picker.port<0 and is_same(item(),spare),"All parts returns to the last real selection")
	tap(KEY_F)
	tap(KEY_A)
	check(picker.port==kit.SUPPORT+2 and picker.empty(panel),"Mount navigation wraps to the rear gun")
	tap(KEY_D)
	check(picker.port==32 and is_same(item(),spare),"Mount navigation wraps back to the main gun")
	tap(KEY_RIGHT)
	tap(KEY_L)
	check(game.storage.visible and game.selected==0,"Manage opens a valid slot from an empty mount")
	tap(KEY_ESCAPE)
	check(panel.panel=="stash" and is_same(item(),spare),"Manage restores the previous item")
	mount(5)
	tap(KEY_O)
	check(game.trip.active() and game.selected==kit.CAPACITY+5,"Outfit opens the fitted hull from a mount without spares")
	tap(KEY_ESCAPE)
	check(panel.panel=="stash" and picker.empty(panel) and picker.port==kit.CAPACITY+5,"Outfit restores the empty mount")
	tap(KEY_F)
	check(panel.panel=="stash" and is_same(item(),spare),"Outfit restores the previous item")
	tap(KEY_ESCAPE)

func duplicates():
	var wings = [1,7,15,25,32,40,47,51,59,63]
	var original = kit.roll(8,1,2)
	for i in 64:
		var kind = 9 if i%9==8 else i%9
		kit.put(panel.address(i),original.duplicate(true) if i in wings else kit.roll(kind,1))
	tap(KEY_I)
	mount(9)
	check(picker.port==kit.SUPPORT+1 and panel.right_wing and panel.selected==wings[0],"A full pair of bays focuses the first available wing")
	check(kit.alternatives(picker.port).size()==wings.size(),"All spare sidekicks, excluding fitted copies")
	for i in wings.size():
		check(panel.selected==wings[i] and is_same(item(),kit.at(panel.address(wings[i]))),"Identical wing roll at physical address "+str(wings[i]))
		if i%3==0:
			click(picker.NEXT.get_center())
		elif i%3==1:
			mount(9)
		else:
			tap(KEY_S)
	check(panel.selected==wings.front(),"Cycle wraps through both bays")
	click(picker.PREV.get_center())
	check(panel.selected==63 and picker.location(panel.selected)=="STASH   32","Reverse cycle reaches the last stash slot")
	pad(JOY_BUTTON_DPAD_DOWN)
	check(panel.selected==1 and picker.location(panel.selected)=="CARGO   02","Pad returns to the first matching cargo slot")
	pad(JOY_BUTTON_DPAD_UP)
	var chosen = item()
	tap(KEY_Q)
	check(is_same(item(),chosen) and not panel.right_wing and picker.port==kit.SUPPORT,"Keyboard wing switch preserves the chosen copy")
	pad(JOY_BUTTON_X)
	check(is_same(item(),chosen) and panel.right_wing and picker.port==kit.SUPPORT+1,"Pad wing switch preserves the chosen copy")
	var left = kit.supports[0]
	var right = kit.supports[1]
	var proposed = panel.Fit.project(kit,item(),panel.destination(item()))
	check(proposed.mount==9 and is_same(proposed.old,right),"The preview compares the chosen wing")
	pad(JOY_BUTTON_A)
	check(is_same(kit.supports[1],chosen) and is_same(kit.supports[0],left),"Equip targets the right wing only")
	check(is_same(item(),right) and panel.selected==63 and run.stats==proposed.after,"The old part returns to the same slot and the preview matches flight")
	pad(JOY_BUTTON_DPAD_LEFT)
	check(picker.port==kit.SUPPORT and not panel.right_wing and is_same(item(),right),"Adjacent wing retains the candidate")
	pad(JOY_BUTTON_DPAD_RIGHT)
	check(picker.port==kit.SUPPORT+1 and panel.right_wing,"Pad right switches to the correct side")
	click(panel.row(40).get_center())
	check(panel.selected==40 and picker.port==kit.SUPPORT+1,"Direct click on another match stays focused")
	tap(KEY_X)
	click(panel.row(0).get_center())
	check(panel.selected==0 and picker.port<0 and not panel.selling,"Direct selection of a different type releases focus and cancels selling")
	mount(8)
	var moving = item()
	tap(KEY_T)
	check(panel.selected==1 and is_same(item(),moving),"Full stash cannot lose a candidate")
	kit.put(kit.RESERVE+2,null)
	pad(JOY_BUTTON_LEFT_SHOULDER)
	check(panel.selected==34 and is_same(item(),moving) and picker.port==kit.SUPPORT,"Transfer follows the selected copy across bays")
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	check(panel.selected==40 and item().slot==8 and not panel.selling,"Selling advances to the next actual match")
	tap(KEY_ESCAPE)

func handoff():
	for focus in [false,true]:
		for side in [0,1]:
			var wing = kit.roll(8,1,2)
			var other = kit.supports[1-side]
			var outgoing = kit.supports[side]
			var dest = kit.SUPPORT+side
			kit.put(kit.RESERVE+5,wing.duplicate(true))
			kit.put(kit.RESERVE+6,wing)
			tap(KEY_I)
			if focus:
				mount(8+side)
			elif panel.right_wing!=bool(side):
				tap(KEY_Q)
			click(panel.row(38).get_center())
			check(is_same(item(),wing) and panel.destination(item())==dest,"Physical wing and exact reserve copy selected")
			click(panel.Outfit.get_center())
			check(game.browsing_gear() and game.selected==kit.RESERVE+6 and game.fitting_port(wing)==dest,"Outfit uses the chosen wing")
			click(game.comparison.OPEN.get_center())
			check(game.comparison.visible and game.comparison.mount==8+side,"Compare targets the same socket")
			click(game.comparison.BACK.get_center())
			click(Rect2(870,706,155,48).get_center())
			check(is_same(kit.at(dest),wing) and is_same(kit.supports[1-side],other),"Fit only the chosen wing")
			click(game.MENU.get_center())
			check(panel.panel=="stash" and panel.right_wing==bool(side) and is_same(item(),outgoing),"Return to the displaced sidekick")
			check(picker.port==(dest if focus else -1),"Restore original mount filter")
			tap(KEY_ESCAPE)

func deliveries():
	for i in 64:
		kit.put(panel.address(i),kit.roll(4,0))
	var last = kit.roll(6,0)
	kit.put(0,last)
	var incoming = kit.relic(1)
	check(kit.collect(incoming) and kit.pending_rewards.size()==1,"A different legendary part is waiting")
	tap(KEY_I)
	mount(6)
	check(is_same(item(),last),"Only the matching thrusters are selected")
	tap(KEY_X)
	tap(KEY_X)
	check(picker.empty(panel) and is_same(kit.at(0),incoming) and panel.finds.has(0),"Incompatible queued delivery never takes the sold item's focus")
	tap(KEY_N)
	check(picker.port<0 and is_same(item(),incoming),"New find jumps out of the empty filter")
	tap(KEY_ESCAPE)
	var same_type = kit.relic(0)
	kit.put(0,last)
	kit.collect(same_type)
	tap(KEY_I)
	mount(6)
	tap(KEY_X)
	tap(KEY_X)
	check(picker.port==38 and is_same(item(),same_type) and panel.finds.has(0) and not panel.selling,"A compatible delivery keeps focus, gets a new badge and never inherits the sale")
	tap(KEY_ESCAPE)
	for i in 64:
		kit.put(panel.address(i),kit.roll(8,1,0))
	tap(KEY_I)
	mount(8)
	for i in 64:
		check(panel.selected==i and slot()==panel.address(i),"All 64 identical copies remain independently addressable "+str(i))
		tap(KEY_DOWN)
	check(panel.selected==0,"Full-bay wrap")
	tap(KEY_ESCAPE)

func held_fire():
	mode.jump(1)
	for keyboard in [false,true]:
		trigger(.91)
		check(mode.trigger,"The right trigger is down in flight")
		if keyboard:
			tap(KEY_I)
		else:
			pad(JOY_BUTTON_Y)
		trigger(.97)
		check(panel.panel=="stash" and picker.port<0 and not mode.trigger,"Held fire does not select a mount when opening cargo with "+("I" if keyboard else "Y"))
		trigger(.18)
		trigger(.9)
		trigger(1.0)
		check(picker.port==kit.SUPPORT,"A fresh trigger press focuses once")
		trigger(0)
		trigger(.88)
		check(picker.port<0,"A second trigger press exits focus")
		trigger(0)
		pad(JOY_BUTTON_B)
		check(panel.panel=="" and not mode.trigger,"Returning to flight releases fire")

func protections():
	kit.put(0,null)
	kit.put(1,null)
	var first = kit.Wanted.claim(run,game,{"pos":run.pos})
	var repeat = kit.Wanted.claim(run,game,{"pos":run.pos})
	check(picker.protection(kit,first)=="Pinned" and not kit.can_recycle(first),"First bounty copy explains its sale lock")
	check(picker.protection(kit,repeat)=="" and kit.can_recycle(repeat),"Second bounty copy remains sellable")
	mode.arrive(Sector.PORT)
	tap(KEY_I)
	mount(first.slot)
	click(panel.row(0).get_center())
	tap(KEY_X)
	tap(KEY_X)
	check(not panel.selling and is_same(item(),first),"Selected bounty lock survives a repeated sell command")
	tap(KEY_S)
	check(is_same(item(),repeat) and picker.protection(kit,item())=="","Switching copies updates the displayed protection status")
	tap(KEY_ESCAPE)

func test():
	seed(733)
	path = "user://mounts-%d.json"%Time.get_ticks_usec()
	boot()
	tap(KEY_ENTER)
	tap(KEY_ENTER)
	picker = panel.mounts
	kit = game.gear
	starter()
	duplicates()
	handoff()
	deliveries()
	held_fire()
	protections()
	game.stop_audio()
	game.free()
	for file in [path,path+".bak",path+".tmp"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	print("%d of %d equipped mount checks passed"%[checks-failures,checks])
	quit(1 if failures else 0)
