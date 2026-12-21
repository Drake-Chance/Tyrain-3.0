extends "res://tests/expedition.gd"

var ship
var locker
var pilot

func test():
	seed(727)
	path = "user://hold-%d.json"%Time.get_ticks_usec()
	boot()
	tap(KEY_ENTER)
	tap(KEY_ENTER)
	ship = game.ship_ui
	locker = ship.storage
	pilot = game.gear
	mount_focus()
	batch()
	cargo_queue()
	rules_and_filters()
	game.free()
	print("%d of %d Ship storage checks passed"%[checks-failures,checks])
	quit(1 if failures else 0)

func storage():
	tap(KEY_I)
	click(ship.tab(ship.PAGES.find("storage")).get_center())
	check(ship.visible and ship.page=="storage" and ship.home(),"Ship opens on Storage at Breakwater")

func choose(item):
	var address = pilot.locate(item)
	var i = locker.display.find(address)
	check(i>=0 and address>=0,"Stored roll is visible")
	if i>=0:
		click(locker.cell(i).get_center())
		check(is_same(ship.item(),item) and locker.address()==address,"Storage and the hull share one picked item")

func mouse_gesture(item,button=MOUSE_BUTTON_RIGHT,double=false):
	var ev = InputEventMouseButton.new()
	ev.position = locker.cell(locker.display.find(pilot.locate(item))).get_center()
	ev.button_index = button
	ev.pressed = true
	ev.double_click = double
	game._input(ev)

func add(slot,tier,level=1):
	var part = pilot.roll(slot,tier)
	if level>1:
		part.level = level
	pilot.collect(part)
	return part

func mount_focus():
	# The first visit from a fitted item leaves both holds available. If
	# no spare fits the mount, the grid waits for a deliberate selection.
	tap(KEY_I)
	click(ship.model.tile(9).get_center())
	click(ship.tab(ship.PAGES.find("storage")).get_center())
	check(ship.port==Gear.SUPPORT+1 and ship.source<0 and locker.address()<0 and locker.display==[0],"Preserve an installed right wing when no spare fits")
	click(locker.SORT.get_center())
	check(ship.port==Gear.SUPPORT+1 and not ship.picked(),"Sorting never changes that mount")
	pad(JOY_BUTTON_DPAD_RIGHT)
	check(ship.source==0 and ship.port==32,"First pad step selects the visible spare")
	for slot in Gear.SLOTS.size():
		tap(KEY_TAB)
		check(locker.mount==slot and pilot.mount_type(ship.port)==slot,"The mount filter highlights its real socket even without spares")
	click(locker.RESET.get_center())
	tap(KEY_L)
	check(locker.choice==0 and pilot.priority_slot==-1,"Priority hotkey cycles the draft")
	tap(KEY_ESCAPE)
	check(not ship.visible and pilot.priority_slot==-1,"Closing discards unsaved orders")

func batch():
	# Preserve a saved identity while selling another copy of its exact roll.
	var epic = pilot.at(0)
	pilot.builds.assign(pilot,0)
	pilot.move_item(0,32)
	var saved = pilot.at(0)
	var clone = saved.duplicate(true)
	pilot.collect(clone)
	var pinned = add(4,0)
	pinned.locked = true
	var legend = add(5,3)
	var trained = add(7,1,2)
	var chipped = add(7,1,4)
	chipped.chip = 1
	var plain = add(3,0)
	var original = pilot.scrap
	storage()
	mouse_gesture(trained,MOUSE_BUTTON_LEFT,true)
	check(is_same(ship.item(),trained) and not locker.marked,"A repeated left click only selects")
	mouse_gesture(plain)
	check(is_same(ship.item(),plain) and locker.marked.size()==1,"Right click selects and marks one spare")
	mouse_gesture(plain)
	check(not locker.marked,"Right click clears its own mark")
	var amount = pilot.builds.stock[1]
	mouse_gesture(chipped)
	check(chipped.has("chip") and not locker.marked and amount==pilot.builds.stock[1],"Quick marking never extracts a chip")
	pad(JOY_BUTTON_Y)
	check(locker.groupable().is_empty() and locker.marked.size()==2 and locker.marked.has(pilot.locate(clone)) and locker.marked.has(pilot.locate(plain)),"Group marks visible level-one common and rare spares, keeping a saved twin safe")
	for part in [saved,pinned,legend,chipped]:
		choose(part)
		pad(JOY_BUTTON_A)
		check(locker.marked.size()==2 and not ship.success,"A protected roll rejects direct marking")
	chipped.locked = true
	tap(KEY_U)
	check(chipped.has("chip") and pilot.builds.stock[1]==amount,"Pinned chips cannot be extracted")
	chipped.erase("locked")
	click(locker.RECOVER.get_center())
	check(not chipped.has("chip") and pilot.builds.stock[1]==amount+1 and pilot.scrap==original,"Recover the actual chip without charging")
	choose(trained)
	click(locker.MARK.get_center())
	var total = pilot.price(trained)+pilot.price(plain)+pilot.price(clone)
	check(locker.marked.size()==3 and locker.total()==total,"Manual salvage quotes the leveled roll")
	tap(KEY_F)
	click(locker.MOVE.get_center())
	check(locker.bay==1 and locker.address()>=Gear.RESERVE and is_same(ship.item(),trained) and locker.marked.has(ship.source),"Move follows a marked spare to Stash")
	check(locker.hidden()==2 and locker.total()==total,"Filtered marks remain in the visible total")
	click(locker.ACTION.get_center())
	check(ship.confirmation!="" and "2 hidden" in ship.status and pilot.scrap==original,"Ask about hidden marks before sale")
	ship._process(6.1)
	check(ship.confirmation=="" and locker.marked.size()==3,"Expired confirmations leave the marks")
	click(locker.ACTION.get_center())
	check(ship.confirmation!="" and pilot.scrap==original,"An expired confirmation must be renewed")
	click(locker.RESET.get_center())
	check(ship.confirmation=="" and locker.hidden()==0,"Changing a filter cancels confirmation")
	var unseen = pilot.recent.duplicate()
	click(locker.SORT.get_center())
	check(is_same(ship.item(),trained) and locker.valid_marks() and locker.total()==total,"Sort tracks selection and marks by identity")
	check(pilot.recent.size()==unseen.size(),"Sorting acknowledges no extra drops")
	check(is_same(pilot.at(0),pinned),"Pinned parts sort first")
	tap(KEY_DELETE)
	tap(KEY_DELETE)
	check(pilot.scrap==original+total and not locker.marked and not ship.confirmation,"Confirmed batch pays once")
	check(pilot.locate(clone)<0 and pilot.locate(plain)<0 and pilot.locate(trained)<0,"Only the chosen rolls were recycled")
	check(pilot.builds.holds(saved) and pilot.locate(saved)>=0 and pilot.locate(legend)>=0 and pilot.locate(chipped)>=0,"Surviving saved, legendary and trained rolls stay in the hold")
	check(is_same(pilot.at(32),epic),"Review and storage actions never refit the ship")
	mouse_gesture(chipped)
	click(locker.OPEN.get_center())
	click(ship.parts.PIN.get_center())
	tap(KEY_BRACKETLEFT)
	check(not locker.marked and not ship.success and pilot.protected_item(chipped),"Changing protection in Parts invalidates stale Storage marks")
	var restored = Gear.new()
	check(restored.restore(path) and restored.scrap==pilot.scrap and restored.builds.holds(restored.at(pilot.locate(saved))),"Reopening the save keeps the exact protected part")
	tap(KEY_ESCAPE)

func cargo_queue():
	var first = add(6,0)
	var second = add(8,0)
	while pilot.free_slot()>=0:
		add(2,1)
	var a = pilot.relic(1)
	var b = pilot.relic(2)
	var c = pilot.relic(3)
	for reward in [a,b,c]:
		pilot.collect(reward)
	storage()
	check(locker.display.size()==64 and pilot.pending_rewards.size()==3,"Queued parts have no borrowed tiles")
	var boxes = []
	for i in 64:
		var r = locker.cell(i)
		check(locker.HOLD.encloses(r) and not boxes.any(func(p):return p.intersects(r)),"All 64 hitboxes fit without overlap")
		boxes.append(r)
		click(r.get_center())
		check(ship.source==ship.address(i),"Dense hold maps each tile through the mount-address gap")
	choose(first)
	var addr = ship.source
	tap(KEY_T)
	check(not ship.success and ship.source==addr and is_same(ship.item(),first),"Full opposite bay rejects transfer safely")
	var balance = pilot.scrap
	for reason in ["replacement","protected","upgraded"]:
		choose(second)
		tap(KEY_ENTER)
		choose(first)
		tap(KEY_ENTER)
		tap(KEY_DELETE)
		match reason:
			"replacement":
				first = first.duplicate(true)
				pilot.put(addr,first)
			"protected":
				first.locked = true
			"upgraded":
				first.level = 2
		tap(KEY_DELETE)
		check(not ship.success and locker.marked.is_empty() and ship.confirmation=="","Stale batch invalidated by "+reason)
		check(pilot.locate(second)>=0 and pilot.scrap==balance and pilot.pending_rewards.size()==3,"No partial sale or delivery after "+reason)
		first.erase("locked")
	choose(second)
	tap(KEY_ENTER)
	choose(first)
	tap(KEY_ENTER)
	var value = locker.total()
	click(locker.ACTION.get_center())
	click(locker.ACTION.get_center())
	check(pilot.scrap==balance+value and pilot.pending_rewards.size()==1,"Both slots freed before the queue drains")
	check(pilot.locate(a)==addr and pilot.locate(b)>=0 and is_same(ship.item(),a) and pilot.mount_type(ship.port)==a.slot,"Storage inspects a cross-mount delivery at the freed address")
	check(is_same(pilot.recent[0],b) and is_same(pilot.recent[1],a) and not locker.marked,"Each delivered reward has a fresh badge and no inherited mark")
	click(locker.ACTION.get_center())
	check(pilot.scrap==balance+value and is_same(ship.item(),a) and ship.confirmation=="","Repeated clicks do not sell a replacement")
	# Parts keeps its original mount if the next delivery fits elsewhere.
	choose(pilot.reserve.back())
	pad(JOY_BUTTON_X)
	var held = ship.port
	tap(KEY_X)
	tap(KEY_X)
	check(ship.page=="parts" and ship.port==held and ship.source==-1 and is_same(pilot.recent.front(),c),"Parts retains the sold mount and flags an unrelated incoming reward")
	pad(JOY_BUTTON_Y)
	check(is_same(ship.item(),c) and pilot.mount_type(ship.port)==c.slot,"Next find reviews the cross-mount delivery")
	tap(KEY_ESCAPE)

func rules_and_filters():
	storage()
	click(ship.model.tile(8).get_center())
	check(locker.mount==8 and not locker.display and ship.port==72,"Selecting an empty mount filters the same view")
	pad(JOY_BUTTON_A)
	check(locker.mount==-1 and locker.display.size()==64,"No-match state offers Reset on the pad")
	pad(JOY_BUTTON_LEFT_SHOULDER)
	check(locker.mount==0 and locker.display.all(func(i):return pilot.at(i).slot==0),"LB filters by mount")
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	check(locker.tier==0 and locker.display.is_empty(),"RB combines rarity and mount")
	click(locker.RESET.get_center())
	click(locker.BAY.position+Vector2(14,17))
	check(locker.bay==1 and locker.display.size()==32 and locker.display.all(func(i):return i>=Gear.RESERVE),"Left chevron cycles back to Stash")
	click(locker.RESET.get_center())
	click(locker.cell(7).get_center())
	pad(JOY_BUTTON_DPAD_RIGHT)
	check(locker.cursor==locker.OPEN,"At the shelf edge D-pad reaches item controls")
	pad(JOY_BUTTON_DPAD_DOWN)
	check(locker.cursor==locker.GROUP,"D-pad reaches bulk controls")
	pad(JOY_BUTTON_DPAD_DOWN)
	check(locker.cursor==locker.ACTION,"D-pad reaches salvage")
	pad(JOY_BUTTON_DPAD_DOWN)
	check(locker.cursor in locker.CONTROLS.back(),"D-pad reaches pickup rules")
	click(locker.PRIORITY.get_center())
	tap(KEY_3)
	tap(KEY_SPACE)
	check(ship.confirmation.begins_with("orders/") and pilot.auto_salvage==0 and pilot.priority_slot==-1,"Riskier pickup rules stay a draft")
	click(locker.UNDO.get_center())
	check(not locker.dirty() and not ship.confirmation,"Revert clears a pending policy")
	pad(JOY_BUTTON_LEFT_STICK)
	pad(JOY_BUTTON_A)
	pad(JOY_BUTTON_DPAD_RIGHT)
	pad(JOY_BUTTON_A)
	pad(JOY_BUTTON_A)
	pad(JOY_BUTTON_BACK)
	pad(JOY_BUTTON_BACK)
	check(pilot.priority_slot==0 and pilot.auto_salvage==2 and locker.display.size()==64,"Controller applies rules to future pickups only")
	var candidate = pilot.roll(7,1)
	check(pilot.filtered(candidate) and not pilot.filtered(pilot.roll(0,0)) and not pilot.filtered(pilot.roll(7,2)),"Auto-salvage protects priority and epic drops")
	candidate.xp = 1
	check(not pilot.filtered(candidate),"Partial experience exempts a new drop")
	var restored = Gear.new()
	check(restored.restore(path) and restored.priority_slot==0 and restored.auto_salvage==2,"Confirmed rules persist")
	tap(KEY_1)
	tap(KEY_ENTER)
	check(not ship.confirmation and pilot.auto_salvage==0 and not locker.dirty(),"Turning automatic sales off is immediate on Apply")
	pad(JOY_BUTTON_Y)
	check(not locker.marked.is_empty(),"Active pilot has field marks")
	tap(KEY_ESCAPE)
	var other = Gear.new()
	other.initial(false)
	locker.reopen(other)
	check(locker.marked.is_empty() and locker.display.is_empty() and not locker.dirty(),"No marks or pickup drafts cross live pilots")
