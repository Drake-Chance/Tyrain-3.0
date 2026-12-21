extends "res://tests/expedition.gd"

var bay
var parts
var kit

func axis(id,value):
	var ev = InputEventJoypadMotion.new()
	ev.device = 0
	ev.axis = id
	ev.axis_value = value
	game._input(ev)

func trigger(value):
	axis(JOY_AXIS_TRIGGER_RIGHT,value)

func slot():
	return bay.index_of(bay.source)

func item():
	return bay.item()

func mount(index):
	click(bay.model.tile(index).get_center())

func select_cell(i):
	click(parts.cell(i).get_center())

func layout():
	var occupied = [bay.TEST,bay.BACK]
	var controls = [parts.PREV,parts.NEXT,parts.PIN,parts.SELL,parts.TRANSFER,parts.FIND,parts.EQUIP,parts.WING,parts.REMOVE]
	for i in bay.PAGES.size():
		controls.append(bay.tab(i))
	for i in bay.PORTS.size():
		controls.append(bay.model.tile(i))
	for i in 64:
		controls.append(parts.cell(i))
		check(bay.index_of(bay.address(i))==i,"Display and storage resolve to the same slot %d"%i)
	for rect in controls:
		var free = Rect2(0,0,1440,900).encloses(rect)
		for used in occupied:
			free = free and not rect.intersects(used)
		check(free,"Unobstructed target at "+str(rect.position))
		occupied.append(rect)

func starter():
	tap(KEY_I)
	check(bay.visible and bay.page=="parts" and bay.picked(),"Both holds and fitted ship on entry")
	layout()
	var spare = item()
	var installed = kit.equipped[0]
	var scrap = kit.scrap
	var autofire = game.options.values.auto_fire
	mount(0)
	check(not bay.picked() and is_same(item(),installed),"Selecting the current mount inspects its fitted part")
	mount(0)
	check(bay.port==32 and is_same(item(),spare) and kit.title(item())=="Twin lance","Starter gun comparison selects the exact spare")
	check(game.options.values.auto_fire==autofire,"Ship navigation leaves flight preferences alone")
	tap(KEY_X)
	check(bay.confirmation.begins_with("sell"),"Arm a sale before selecting another mount")
	mount(9)
	check(bay.port==73 and not bay.picked() and bay.confirmation.is_empty(),"No match clears the prior item and sale")
	for code in [KEY_ENTER,KEY_X,KEY_X,KEY_T]:
		tap(code)
	check(kit.scrap==scrap and is_same(kit.at(0),spare) and is_same(kit.equipped[0],installed),"No stale sale, transfer or equip on an empty match")
	select_cell(0)
	check(bay.port==32 and is_same(item(),spare),"Direct selection leaves a mount with no spares")
	tap(KEY_A)
	check(bay.port==kit.SUPPORT+2 and not bay.picked(),"Mount navigation wraps to the rear gun")
	tap(KEY_D)
	check(bay.port==32 and is_same(item(),spare),"Mount navigation wraps back to the main gun")
	click(bay.tab(5).get_center())
	check(bay.page=="storage" and bay.visible and not game.storage.visible,"Storage is an inline tool on Ship")
	click(bay.tab(0).get_center())
	check(bay.page=="parts" and is_same(item(),spare),"Parts restores the previous item")
	mount(5)
	tap(KEY_O)
	check(not bay.visible and mode.visible,"The former Outfit shortcut closes Ship in one action")
	tap(KEY_O)
	check(bay.visible and bay.page=="parts" and bay.port==37 and not bay.picked(),"The same Ship screen retains the empty replacement filter")
	select_cell(0)
	check(is_same(item(),spare),"A direct spare click reopens the original comparison")
	tap(KEY_ESCAPE)

func duplicates():
	var wings = [1,7,15,25,32,40,47,51,59,63]
	var original = kit.roll(8,1,2)
	for i in 64:
		var kind = 9 if i%9==8 else i%9
		kit.put(bay.address(i),original.duplicate(true) if i in wings else kit.roll(kind,1))
	tap(KEY_I)
	mount(9)
	check(bay.port==kit.SUPPORT+1 and slot()==wings[0],"A full pair of bays focuses the first available wing")
	check(kit.alternatives(bay.port).size()==wings.size(),"All spare sidekicks, excluding fitted copies")
	for i in wings.size():
		check(slot()==wings[i] and is_same(item(),kit.at(bay.address(wings[i]))),"Identical wing roll at physical address "+str(wings[i]))
		if i%3==0:
			click(parts.NEXT.get_center())
		elif i%3==1:
			pad(JOY_BUTTON_RIGHT_SHOULDER)
		else:
			tap(KEY_PAGEDOWN)
	check(slot()==wings.front(),"Cycle wraps through both bays")
	click(parts.PREV.get_center())
	check(slot()==63 and parts.Cards.location(bay,bay.source)=="STASH  32","Reverse cycle reaches the last stash slot")
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	check(slot()==1 and parts.Cards.location(bay,bay.source)=="CARGO  02","Pad returns to the first matching cargo slot")
	pad(JOY_BUTTON_LEFT_SHOULDER)
	var chosen = item()
	tap(KEY_Q)
	check(is_same(item(),chosen) and bay.port==kit.SUPPORT,"Keyboard wing switch preserves the chosen copy")
	pad(JOY_BUTTON_X)
	check(is_same(item(),chosen) and bay.port==kit.SUPPORT+1,"Pad wing switch preserves the chosen copy")
	var left = kit.supports[0]
	var right = kit.supports[1]
	var proposed = bay.Fit.project(kit,item(),bay.port)
	check(proposed.mount==9 and is_same(proposed.old,right),"The preview compares the chosen wing")
	pad(JOY_BUTTON_A)
	check(is_same(kit.supports[1],chosen) and is_same(kit.supports[0],left),"Equip targets the right wing only")
	check(is_same(kit.at(bay.address(63)),right) and not bay.picked() and run.stats==proposed.after,"Displaced part returns to its slot and the preview matches flight")
	select_cell(63)
	click(parts.WING.get_center())
	check(bay.port==kit.SUPPORT and is_same(item(),right),"Adjacent wing retains the candidate")
	click(parts.WING.get_center())
	check(bay.port==kit.SUPPORT+1,"Mouse switches to the correct side")
	select_cell(40)
	check(slot()==40 and bay.port==kit.SUPPORT+1,"Direct click on another match stays focused")
	tap(KEY_X)
	select_cell(0)
	check(slot()==0 and bay.port==32 and bay.confirmation.is_empty(),"Different type changes the mount and cancels selling")
	mount(8)
	var moving = item()
	tap(KEY_T)
	check(slot()==1 and is_same(item(),moving),"Full stash cannot lose a candidate")
	kit.put(kit.RESERVE+2,null)
	pad(JOY_BUTTON_RIGHT_STICK)
	check(slot()==34 and is_same(item(),moving) and bay.port==kit.SUPPORT,"Transfer follows the selected copy across bays")
	pad(JOY_BUTTON_BACK)
	pad(JOY_BUTTON_BACK)
	check(kit.at(kit.RESERVE+2)==null and not bay.picked() and bay.confirmation.is_empty(),"Selling cannot carry an old confirmation or preview")
	pad(JOY_BUTTON_A)
	check(item().slot==8 and bay.picked(),"The next comparison remains on the same wing")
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
			select_cell(38)
			if bay.port!=dest:
				tap(KEY_Q)
			check(is_same(item(),wing) and bay.port==dest,"Physical wing and exact reserve copy selected")
			click(bay.tab(1).get_center())
			check(bay.page=="upgrade" and bay.source==kit.RESERVE+6 and bay.port==dest,"Inline Upgrade uses the chosen wing")
			click(bay.tab(0).get_center())
			check(bay.page=="parts" and bay.port==dest and is_same(item(),wing),"Comparison targets the same socket")
			click(parts.EQUIP.get_center())
			check(is_same(kit.at(dest),wing) and is_same(kit.supports[1-side],other),"Fit only the chosen wing")
			check(bay.port==dest and not bay.picked() and is_same(kit.at(kit.RESERVE+6),outgoing),"Retain the fitted ship and leave the displaced wing in the same slot")
			tap(KEY_ESCAPE)
			check(not bay.visible and mode.visible,"One Back from Ship restores Explore")

func deliveries():
	for i in 64:
		kit.put(bay.address(i),kit.roll(4,0))
	var last = kit.roll(6,0)
	kit.put(0,last)
	var incoming = kit.relic(1)
	check(kit.collect(incoming) and kit.pending_rewards.size()==1,"A different legendary part is waiting")
	tap(KEY_I)
	mount(6)
	check(is_same(item(),last),"Only the matching thrusters are selected")
	tap(KEY_X)
	tap(KEY_X)
	check(not bay.picked() and is_same(kit.at(0),incoming) and bay.recent_address()==0,"Incompatible queued delivery never takes the sold item's focus")
	tap(KEY_N)
	check(bay.port==kit.destination(incoming) and is_same(item(),incoming),"New find jumps out of the empty filter")
	tap(KEY_ESCAPE)
	var same_type = kit.relic(0)
	kit.put(0,last)
	kit.collect(same_type)
	tap(KEY_I)
	mount(6)
	tap(KEY_X)
	tap(KEY_X)
	check(bay.port==38 and is_same(item(),same_type) and bay.recent_address()==0 and bay.confirmation.is_empty(),"A compatible delivery keeps focus, gets a new badge and never inherits the sale")
	tap(KEY_ESCAPE)
	for i in 64:
		kit.put(bay.address(i),kit.roll(8,1,0))
	tap(KEY_I)
	mount(8)
	for i in 64:
		check(slot()==i and bay.source==bay.address(i),"All 64 identical copies remain independently addressable "+str(i))
		tap(KEY_PAGEDOWN)
	check(slot()==0,"Full-bay wrap")
	tap(KEY_ESCAPE)

func held_fire():
	mode.jump(1)
	for keyboard in [false,true]:
		trigger(.91)
		axis(JOY_AXIS_LEFT_X,.90)
		axis(JOY_AXIS_LEFT_Y,.74)
		check(mode.trigger,"The right trigger is down in flight")
		if keyboard:
			tap(KEY_I)
		else:
			pad(JOY_BUTTON_Y)
		var initial = bay.port
		trigger(.97)
		axis(JOY_AXIS_LEFT_X,.93)
		axis(JOY_AXIS_LEFT_Y,.96)
		check(bay.visible and bay.page=="parts" and not mode.trigger and bay.port==initial,"Held motion does not change the entry tab or mount via "+("I" if keyboard else "Y"))
		check(not bay.picked(),"A held downward stick never auto-selects a spare on entry")
		axis(JOY_AXIS_LEFT_X,.08)
		axis(JOY_AXIS_LEFT_Y,0)
		axis(JOY_AXIS_LEFT_X,.92)
		axis(JOY_AXIS_LEFT_X,.99)
		check(bay.port==bay.PORTS[posmod(bay.PORTS.find(initial)+1,11)],"Fresh horizontal stick motion selects once")
		axis(JOY_AXIS_LEFT_X,0)
		select_cell(32)
		pad(JOY_BUTTON_X)
		var side = bay.port
		axis(JOY_AXIS_LEFT_Y,-.92)
		axis(JOY_AXIS_LEFT_Y,-1)
		axis(JOY_AXIS_LEFT_X,.79)
		check(not bay.picked() and is_same(item(),kit.at(side)) and bay.port==side,"Stick up inspects fitted hardware, ignoring diagonal drift")
		axis(JOY_AXIS_LEFT_X,0)
		axis(JOY_AXIS_LEFT_Y,0)
		axis(JOY_AXIS_LEFT_Y,.96)
		axis(JOY_AXIS_LEFT_Y,1)
		check(bay.picked() and is_same(item(),kit.cargo[0]) and bay.port==side,"Stick down compares the first matching copy, without switching wings")
		axis(JOY_AXIS_LEFT_Y,0)
		trigger(.18)
		trigger(.9)
		trigger(1.0)
		check(bay.page=="upgrade","Fresh trigger press changes tabs once")
		trigger(0)
		trigger(.88)
		check(bay.page=="chips","Release and press again to change tabs")
		trigger(0)
		pad(JOY_BUTTON_B)
		check(not bay.visible and mode.visible and not mode.trigger,"Returning to flight releases fire")

func protections():
	kit.put(0,null)
	kit.put(1,null)
	var first = kit.Wanted.claim(run,game,{"pos":run.pos})
	var repeat = kit.Wanted.claim(run,game,{"pos":run.pos})
	check(parts.protection(kit,first)=="Pinned" and not kit.can_recycle(first),"First bounty copy explains its sale lock")
	check(parts.protection(kit,repeat)=="" and kit.can_recycle(repeat),"Second bounty copy remains sellable")
	mode.arrive(Sector.PORT)
	tap(KEY_I)
	select_cell(0)
	tap(KEY_X)
	tap(KEY_X)
	check(bay.confirmation.is_empty() and is_same(item(),first),"Selected bounty lock survives a repeated sell command")
	tap(KEY_PAGEDOWN)
	check(is_same(item(),repeat) and parts.protection(kit,item())=="","Switching copies updates the displayed protection status")
	repeat.level = 4
	repeat.chip = 1
	tap(KEY_X)
	tap(KEY_X)
	check(bay.confirmation.is_empty() and is_same(item(),repeat) and parts.sell_label(bay,item())=="Chip fitted","Socketed gear stays protected in both holds")
	tap(KEY_ESCAPE)

func test():
	seed(733)
	path = "user://mounts-%d.json"%Time.get_ticks_usec()
	boot()
	tap(KEY_ENTER)
	tap(KEY_ENTER)
	bay = game.ship_ui
	parts = bay.parts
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
	quit(int(failures>0))
