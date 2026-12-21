extends RefCounted

# One view over both holds. A tile always names a real gear address, even
# when most of its neighbors were filtered out.
const View = preload("res://ui/locker_view.gd")
const Gear = preload("res://gear.gd")
const MOUNT = Rect2(535,178,199,45)
const RARITY = Rect2(743,178,196,45)
const BAY = Rect2(948,178,216,45)
const RESET = Rect2(1173,178,99,45)
const SORT = Rect2(1281,178,137,45)
const HOLD = Rect2(535,234,436,424)
const GRID = Vector2(550,244)
const STEP = 51
const DETAIL = Rect2(982,234,436,180)
const OPEN = Rect2(997,356,124,42)
const MOVE = Rect2(1129,356,129,42)
const MARK = Rect2(1266,356,137,42)
const RECOVER = MARK
const BULK = Rect2(982,425,436,233)
const GROUP = Rect2(997,516,232,40)
const CLEAR = Rect2(1238,516,165,40)
const ACTION = Rect2(997,595,406,48)
const RULES = Rect2(535,670,883,130)
const PRIORITY = Rect2(550,712,249,44)
const AUTO = Rect2(808,712,302,44)
const UNDO = Rect2(1119,712,113,44)
const APPLY = Rect2(1241,712,162,44)
const CONTROLS = [[MOUNT,RARITY,BAY,RESET,SORT],[OPEN,MOVE,MARK],[GROUP,CLEAR],
	[ACTION],[PRIORITY,AUTO,UNDO,APPLY]]

var gear
var display = []
var focus = 0
var cursor = Rect2()
var mount = -1
var tier = -1
var bay = -1
var marked = {}
var fingerprints = {}
var choice = -1
var rule = 0
var fresh = true
var invalidated = false

func reopen(pilot):
	# Marks survive the flight back to Breakwater. They belong only to the
	# same live inventory, never to a save file, a slot or another pilot.
	var same = is_same(gear,pilot)
	invalidated = same and (invalidated or not valid_marks())
	if not same or invalidated:
		clear_marks()
	gear = pilot
	display.clear()
	focus = 0
	cursor = Rect2()
	mount = -1
	tier = -1
	bay = -1
	fresh = true
	revert()

func enter(h):
	if not is_same(gear,h.gear):
		reopen(h.gear)
	if fresh:
		fresh = false
	elif h.source<0:
		# Selecting a mount on the permanent ship filters this same grid.
		mount = gear.mount_type(h.port)
		tier = -1
		bay = -1
	elif not matches(h.source):
		mount = -1
		tier = -1
		bay = -1
	var stale = invalidated or not valid_marks()
	invalidated = false
	if stale:
		clear_marks()
	refresh(h,h.source,true)
	if stale:
		h.notice("Stored parts changed. Mark them again before salvaging.",false)

func matches(index):
	var item = gear.at(index)
	return item and (tier<0 or item.tier==tier) and (mount<0 or item.slot==mount) and (bay<0 or int(index>=Gear.RESERVE)==bay)

func refresh(h,preferred=-1,keep_mount=false):
	display.clear()
	for i in 64:
		var index = h.address(i)
		if matches(index):
			display.append(index)
	if keep_mount and preferred<0:
		# Arriving with an installed item selected must not jump the hull
		# to a different mount just because its spare fills the first tile.
		focus = display.find_custom(func(index):return gear.at(index).slot==gear.mount_type(h.port))
	else:
		focus = maxi(0,display.find(preferred))
	cursor = Rect2() if display else RESET
	follow(h)

func cell(i):
	return Rect2(GRID+Vector2(i%8,i/8)*STEP,Vector2.ONE*(STEP-3))

func address():
	return display[focus] if focus>=0 and focus<display.size() else -1

func follow(h):
	var index = address()
	if index<0 and mount>=0 and gear.mount_type(h.port)!=mount:
		# Even a mount with no spares has a place on the ship.
		h.inspect(gear.destination({"slot":mount}))
	elif h.source!=index or (index>=0 and gear.at(index).slot!=gear.mount_type(h.port)):
		h.inspect(index if index>=0 else h.port)

func choose(h,i,audible=true):
	if i<0 or i>=display.size():
		return
	h.cancel()
	cursor = Rect2()
	focus = i
	follow(h)
	if audible:
		h.g.sfx("tick")

func protected_reason(item):
	if not item:
		return ""
	if gear.protected_item(item):
		return "Pinned"
	if gear.builds.holds(item):
		return "Saved build"
	if item.has("chip"):
		return gear.builds.NAMES[item.chip]+" chip"
	if item.tier==3:
		return "Legendary"
	return ""

func may_recover(item):
	return item and item.has("chip") and not gear.protected_item(item) and not gear.builds.holds(item)

func recover(h):
	var item = gear.at(address())
	if not may_recover(item):
		h.notice("Select a spare with a chip. Pinned and saved parts stay intact.",false)
		return
	var nameplate = gear.builds.NAMES[item.chip]
	if gear.builds.install(gear,address(),-1):
		h.changed(nameplate+" chip returned to stock.")
	else:
		h.notice("That chip cannot be recovered.",false)

func review(h):
	if display and h.inspect(address()):
		h.switch("parts")
	else:
		h.notice("Choose a stored part to review.",false)

func filter(h,control,step):
	var index = address()
	if control==MOUNT:
		mount = posmod(mount+step+1,Gear.SLOTS.size()+1)-1
	elif control==RARITY:
		tier = posmod(tier+step+1,Gear.RARITY.size()+1)-1
	elif control==BAY:
		bay = posmod(bay+step+1,3)-1
	else:
		mount = -1
		tier = -1
		bay = -1
	refresh(h,index)
	h.g.sfx("tick")

func clear_marks():
	marked.clear()
	fingerprints.clear()

func remember(index,item):
	marked[index] = item
	fingerprints[index] = item.hash()

func valid_marks():
	for index in marked:
		var item = marked[index]
		if not is_same(item,gear.at(index)) or item.hash()!=fingerprints[index] or protected_reason(item)!="":
			return false
	return true

func relocate():
	# Only an intentional move or sort here may relocate a mark. An
	# externally changed address must instead fail the whole transaction.
	var items = marked.values()
	clear_marks()
	for item in items:
		var index = gear.locate(item)
		if index>=0 and not gear.mounted(index):
			remember(index,item)

func transfer(h):
	var item = gear.at(address())
	if not item:
		h.notice("Choose a spare to move.",false)
		return
	if not valid_marks():
		clear_marks()
	follow(h)
	var old = address()
	h.transfer()
	var dst = gear.locate(item)
	if dst!=old:
		relocate()
		if bay>=0:
			bay = int(dst>=Gear.RESERVE)
		refresh(h,dst)

func sort_bays(h):
	if gear.cargo.count(null)+gear.reserve.count(null)==64:
		return
	var item = gear.at(address())
	if not valid_marks():
		clear_marks()
	for page in 2:
		gear.sort_bay(page)
	relocate()
	# Inspect acknowledges the previous address when focus changes. After
	# sorting that address may hold an entirely different, unseen part.
	h.source = gear.locate(item)
	refresh(h,h.source,true)
	h.changed("Cargo and Stash sorted. Pinned parts come first.")

func flip(h):
	var index = address()
	var item = gear.at(index)
	if not item:
		h.notice("Choose a spare to mark for salvage.",false)
	elif marked.has(index):
		marked.erase(index)
		fingerprints.erase(index)
		h.g.sfx("tick")
	elif protected_reason(item)!="":
		h.notice(protected_reason(item)+"   /   Protected from batch salvage.",false)
	else:
		remember(index,item)
		h.g.sfx("tick")

func groupable():
	var available = []
	for index in display:
		var part = gear.at(index)
		if part and not marked.has(index) and part.tier<2 and part.level==1 and protected_reason(part)=="":
			available.append(index)
	return available

func group(h):
	var available = groupable()
	for index in available:
		remember(index,gear.at(index))
	var added = available.size()
	if not added:
		h.notice("No more visible level 1 common or rare parts to mark.")
	else:
		h.notice("Marked %d more %s."%[added,"parts" if added>1 else "part"])

func total():
	var value = 0
	for item in marked.values():
		value += gear.price(item)
	return value

func hidden():
	var count = marked.size()
	for index in display:
		if marked.has(index):
			count -= 1
	return count

func salvage(h):
	if not h.home():
		h.notice("Return to Breakwater to salvage marked parts.",false)
		return
	if not marked:
		h.notice("Mark at least one spare for salvage.",false)
		return
	if not valid_marks():
		clear_marks()
		refresh(h,address(),true)
		h.notice("Selection changed. No parts salvaged.",false)
		return
	var count = marked.size()
	var value = total()
	var detail = " (%d hidden)"%hidden() if hidden() else ""
	var label = "%d %s"%[count,"parts" if count>1 else "part"]
	if not h.ask("storage/%d/%d"%[count,value],"Salvage %s%s for %d scrap? Select again to confirm."%[label,detail,value]):
		return
	# Keep all marks tied to their original rolls until the last slot has
	# been emptied. Only then can a queued reward take one of the slots.
	var old = address()
	var current = gear.at(old)
	for index in marked:
		gear.put(index,null)
	clear_marks()
	gear.scrap += value
	gear.deliver_rewards()
	# A delivered reward can fill a just-sold address. Inspect it afresh
	# so the selected mount follows the new roll and its badge survives.
	h.source = gear.locate(current)
	refresh(h,h.source if h.source>=0 else old,true)
	h.changed("Salvaged %s   /   +%d scrap"%[label,value])

func revert():
	choice = gear.priority_slot
	rule = gear.auto_salvage

func dirty():
	return rule!=gear.auto_salvage or choice!=gear.priority_slot

func apply(h):
	if not dirty():
		h.notice("Pickup rules are already saved.")
		return
	if rule>gear.auto_salvage:
		var which = "common" if rule==1 else "common and rare"
		if not h.ask("orders/%d/%d"%[choice,rule],"Auto-salvage new level 1 %s drops? Apply again to confirm."%which):
			return
	gear.priority_slot = choice
	gear.auto_salvage = rule
	h.changed("Pickup rules saved. Stored parts stay untouched.")

func step_rules(h,control,step):
	if control==PRIORITY:
		choice = posmod(choice+step+1,Gear.SLOTS.size()+1)-1
	else:
		rule = posmod(rule+step,3)
	h.g.sfx("tick")

func activate(h,control,step=1):
	if control==ACTION:
		salvage(h)
		return
	if control==APPLY:
		apply(h)
		return
	var cancelling = h.confirmation.begins_with("storage/")
	h.cancel()
	if control==RESET and mount<0 and tier<0 and bay<0:
		return
	if control in [MOUNT,RARITY,BAY,RESET]:
		filter(h,control,step)
	elif control==SORT:
		sort_bays(h)
	elif control==OPEN:
		review(h)
	elif control==MOVE:
		transfer(h)
	elif control==MARK:
		if may_recover(gear.at(address())):
			recover(h)
		else:
			flip(h)
	elif control==GROUP:
		group(h)
	elif control==CLEAR:
		if not cancelling:
			clear_marks()
		h.g.sfx("tick")
	elif control in [PRIORITY,AUTO]:
		step_rules(h,control,step)
	elif control==UNDO:
		revert()
		h.g.sfx("tick")

func draw(h):
	View.paint(h,self)

func tile_at(p):
	if not HOLD.has_point(p):
		return -1
	for i in display.size():
		if cell(i).has_point(p):
			return i
	return -1

func quick(h,p):
	# Right-click is deliberately mark-only. It must never invoke the
	# recovery action that shares a button with Mark on socketed gear.
	var i = tile_at(p)
	if i<0:
		return false
	choose(h,i,false)
	flip(h)
	return true

func click(h,p):
	var i = tile_at(p)
	if i>=0:
		choose(h,i)
		return true
	for row in CONTROLS:
		for control in row:
			if control.has_point(p):
				cursor = control
				activate(h,control,-1 if p.x<control.position.x+36 else 1)
				return true
	return false

func navigate(h,dir):
	h.cancel()
	if not cursor and display:
		if focus<0:
			choose(h,0)
			return
		var next = focus+dir.x+dir.y*8
		if dir.x>0 and (focus%8==7 or next>=display.size()):
			cursor = OPEN if focus<32 else GROUP if focus<56 else ACTION
		elif dir.x<0 and (focus%8==0 or next<0):
			cursor = MOUNT
		elif next<0:
			cursor = MOUNT if focus%8<4 else RARITY
		elif next>=display.size():
			cursor = PRIORITY if focus%8<5 else AUTO
		else:
			choose(h,next)
			return
	else:
		var row = CONTROLS.find_custom(func(items):return cursor in items)
		row = maxi(0,row)
		var column = maxi(0,CONTROLS[row].find(cursor))
		if dir.x:
			if display and dir.x<0 and column==0 and row in [1,2,3]:
				cursor = Rect2()
			else:
				cursor = CONTROLS[row][posmod(column+dir.x,CONTROLS[row].size())]
		elif display and ((row==0 and dir.y>0 and column<2) or (row==4 and dir.y<0 and column<2)):
			cursor = Rect2()
		else:
			var choices = CONTROLS[posmod(row+dir.y,CONTROLS.size())]
			var nearest = choices.front()
			for target in choices:
				if absf(target.get_center().x-cursor.get_center().x)<absf(nearest.get_center().x-cursor.get_center().x):
					nearest = target
			cursor = nearest
	h.g.sfx("tick")

func key(h,code):
	match code:
		KEY_LEFT: navigate(h,Vector2i.LEFT)
		KEY_RIGHT: navigate(h,Vector2i.RIGHT)
		KEY_UP: navigate(h,Vector2i.UP)
		KEY_DOWN: navigate(h,Vector2i.DOWN)
		KEY_ENTER,KEY_KP_ENTER:
			if cursor:
				activate(h,cursor)
			else:
				h.cancel()
				flip(h)
		KEY_TAB,KEY_PAGEUP: activate(h,MOUNT)
		KEY_C,KEY_PAGEDOWN: activate(h,RARITY)
		KEY_F: activate(h,BAY)
		KEY_S: activate(h,SORT)
		KEY_E,KEY_Q: activate(h,OPEN)
		KEY_T: activate(h,MOVE)
		KEY_G,KEY_Y: activate(h,GROUP)
		KEY_X: activate(h,CLEAR)
		KEY_U:
			h.cancel()
			recover(h)
		KEY_DELETE: activate(h,ACTION)
		KEY_L:
			cursor = PRIORITY
			h.cancel()
			if not h.pad:
				step_rules(h,PRIORITY,1)
		KEY_1,KEY_2,KEY_3:
			cursor = APPLY
			rule = code-KEY_1
			h.cancel()
		KEY_SPACE: activate(h,APPLY)
		_: return false
	return true
