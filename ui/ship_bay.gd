extends "res://art.gd"

# One input owner and one set of item addresses for every fitting operation.
# The panel at the right may change. The actual ship never leaves the left.
const Gear = preload("res://gear.gd")
const Fit = preload("res://ui/fit_preview.gd")
const PORTS = Gear.Loadouts.MOUNTS
const PAGES = ["parts","upgrade","chips","builds","craft","storage"]
const TITLES = ["Parts","Upgrade","Chips","Builds","Craft","Storage"]
const BACK = Rect2(1225,21,188,53)
const TEST = Rect2(1120,824,294,54)
const END = Rect2(1120,824,294,54)
const PREFS = Rect2(930,824,178,54)
const LOG = Rect2(733,824,185,54)
const NAMES = ["Main gun","Missiles","Targeting","Reactor","Shield","Hull","Thrusters","Collector","Left wing","Right wing","Rear gun"]

var g
var gear
var options
var pad = false
var mouse = Vector2(-1000,-1000)
var page = "parts"
var port = Gear.CAPACITY
var source = -1
var candidate = []
var frame_id = 0
var core_id = -1
var pin = -1
var model = preload("res://ui/bay_model.gd").new()
var parts = preload("res://ui/bay_parts.gd").new()
var upgrade = preload("res://ui/bay_upgrade.gd").new()
var chips = preload("res://ui/bay_chips.gd").new()
var builds = preload("res://ui/bay_builds.gd").new()
var craft = preload("res://ui/bay_craft.gd").new()
var storage = preload("res://ui/bay_storage.gd").new()
var status = ""
var success = true
var timer = 0.0
var confirmation = ""
var origin = ""
var back_panel = ""
var active_tabs = [false,false]
var active_stick = [false,false]
var active_view = false
var active_log = false
var serial = 0
var previewing = false
var resume_angle = null

func _ready():
	g = get_parent()
	options = g.options
	init_art()
	hide()

func home():
	return not field() and origin!="debrief" and not g.away_from_port()

func field():
	return origin=="flight"

func pane():
	return get(page)

func fitted():
	return gear.at(port)

func picked():
	return source>=0 and not gear.mounted(source) and gear.at(source)!=null

func item():
	return gear.at(source) if picked() else fitted()

func address(i):
	if i<0 or i>=Gear.CAPACITY*2:
		return -1
	return i if i<Gear.CAPACITY else Gear.RESERVE+i-Gear.CAPACITY

func index_of(addr):
	if addr<0 or addr>=Gear.END or gear.mounted(addr):
		return -1
	return addr if addr<Gear.CAPACITY else addr-Gear.RESERVE+Gear.CAPACITY

func project(items,airframe=-1,computer=-2):
	candidate = items
	frame_id = gear.airframe if airframe<0 else airframe
	core_id = gear.core if computer==-2 else computer

func propose(part):
	var slots = gear.equipped+gear.supports
	if port in PORTS and (not part or gear.mount_type(port)==part.slot):
		slots[PORTS.find(port)] = part
	project(slots)

func reset_preview():
	pin = port
	if page=="parts" and picked():
		propose(item())
	else:
		project(gear.equipped+gear.supports)

func cancel():
	confirmation = ""
	timer = 0
	status = ""

func notice(message,ok=true,cue="equip"):
	cancel()
	status = message
	timer = 4.2
	success = ok
	g.sfx(cue if ok else "alarm")
	sync()

func ask(id,message):
	if confirmation==str(id) and confirmation!="":
		cancel()
		return true
	notice(message,false)
	confirmation = str(id)
	timer = 6.0
	sync()
	return false

func sync():
	if origin=="explore":
		var hud = g.arcade.hud
		hud.selected = index_of(source)
		hud.right_wing = port==Gear.SUPPORT+1
		hud.feedback = status
		hud.success = success
		hud.list_finds()
	else:
		g.selected = source if picked() else port
		if picked():
			g.bay = int(source>=Gear.RESERVE)

func changed(message):
	serial += 1
	var cue = g.refit.commit(g)
	if not picked() or gear.at(source).slot!=gear.mount_type(port):
		source = -1
	if origin=="explore":
		g.arcade.run.refresh()
	g.refresh()
	g.persist()
	reset_preview()
	notice(message,true,cue)
	queue_redraw()

func recent_address(skip=null):
	for rarity in [3,2,1,0]:
		for part in gear.recent:
			if part.tier==rarity and not is_same(part,skip):
				var addr = gear.locate(part)
				if addr>=0 and not gear.mounted(addr):
					return addr
	return -1

func start(where,addr=-1,wing=-1,tool="parts",back=""):
	g.controls.reset()
	var remember = is_same(gear,g.gear) and port in PORTS
	var last_port = port
	gear = g.gear
	g.refit.begin(g)
	storage.reopen(gear)
	origin = where
	back_panel = back
	previewing = false
	resume_angle = null
	pad = g.arcade.controller if where=="explore" else g.controls.pad
	mouse = Vector2(-1000,-1000)
	cancel()
	port = PORTS[0]
	source = -1
	page = tool if tool in PAGES else "parts"
	if addr<0:
		addr = recent_address()
		if addr<0 and remember:
			addr = last_port
		if addr<0:
			for i in 64:
				if gear.at(address(i)):
					addr = address(i)
					break
	if gear.at(addr):
		inspect(addr,wing)
	elif addr in PORTS:
		port = addr
	reset_preview()
	model.enter(self)
	pane().enter(self)
	sync()
	show()
	queue_redraw()

func inspect(addr,wing=-1):
	if addr not in PORTS and (index_of(addr)<0 or not gear.at(addr)):
		return false
	if source!=addr and picked():
		gear.acknowledge(item())
	cancel()
	if addr in PORTS:
		port = addr
		source = -1
	else:
		source = addr
		var part = gear.at(addr)
		var held_wing = port if port in [Gear.SUPPORT,Gear.SUPPORT+1] else -1
		port = gear.destination(part)
		if part.slot==8:
			if wing in [0,1]:
				wing += Gear.SUPPORT
			if wing in [Gear.SUPPORT,Gear.SUPPORT+1]:
				port = wing
			elif held_wing>=0:
				port = held_wing
	reset_preview()
	sync()
	return true

func select_port(addr,installed_only=false):
	if addr not in PORTS:
		return
	cancel()
	var same = port==addr and picked()
	if picked():
		gear.acknowledge(item())
	port = addr
	source = -1
	if page=="parts" and not installed_only and not same:
		var spares = gear.alternatives(port)
		if spares:
			source = spares[0]
			for part in gear.recent:
				var idx = gear.locate(part)
				if idx in spares:
					source = idx
					break
	reset_preview()
	if page=="craft":
		craft.enter(self,true)
	else:
		pane().enter(self)
	sync()
	g.sfx("tick")

func swap_wing():
	if port not in [Gear.SUPPORT,Gear.SUPPORT+1]:
		return
	var other = Gear.SUPPORT+int(port==Gear.SUPPORT)
	if picked():
		inspect(source,other)
		g.sfx("tick")
	else:
		select_port(other)

func switch(next):
	if next not in PAGES or next==page:
		return
	cancel()
	page = next
	reset_preview()
	pane().enter(self)
	sync()
	g.sfx("tick")

func next_find():
	var marked = item()
	var slot = recent_address(marked)
	if slot<0:
		slot = recent_address()
	if slot<0:
		notice("No new parts in either bay.",false)
		return
	if picked() and not is_same(marked,gear.at(slot)):
		gear.acknowledge(marked)
	inspect(slot)
	if page!="parts":
		switch("parts")
	g.sfx("tick")

func equip():
	if not picked():
		remove_part()
		return
	var part = item()
	var title = gear.title(part)
	var chip = part.get("chip",-1)
	var before = Gear.Loadouts.counts(gear.equipped+gear.supports) if chip>=0 else []
	if not gear.move_item(source,port):
		notice("Choose a part for this mount.",false)
		return
	var text = title+" fitted    /    "+NAMES[PORTS.find(port)]
	source = -1
	if chip>=0 and before[chip]==2 and Gear.Loadouts.counts(gear.equipped+gear.supports)[chip]==3:
		var stat = Gear.Loadouts.BOOST[chip]
		text = "%s ×3    /    +%d%s %s"%[Gear.Loadouts.NAMES[chip],Gear.Loadouts.EXTRA[chip],gear.UNITS[stat],gear.STATS[stat]]
	changed(text)

func remove_part():
	var part = fitted()
	if not part:
		notice("That mount is empty.",false)
		return
	var dst = gear.free_slot()
	if dst<0:
		notice("Both bays are full.",false)
		return
	if not ask("remove%d"%port,"Remove "+gear.title(part)+"?    Select again to confirm."):
		return
	if gear.move_item(port,dst):
		source = -1
		changed(gear.title(part)+" removed.")

func transfer():
	if not picked():
		notice("Select a part in Cargo or Stash first.",false)
		return
	var reserve = source<Gear.CAPACITY
	var dst = (gear.reserve if reserve else gear.cargo).find(null)
	if dst<0:
		notice("Stash is full." if reserve else "Cargo is full.",false)
		return
	dst += Gear.RESERVE if reserve else 0
	if gear.move_item(source,dst):
		source = dst
		changed("Moved to Stash." if reserve else "Moved to Cargo.")

func pin_item():
	var part = item()
	if not part:
		return
	if gear.protected_item(part):
		part.erase("locked")
	else:
		part.locked = true
	changed(gear.title(part)+(" pinned." if gear.protected_item(part) else " unpinned."))

func sell():
	if not home():
		notice("Return to Breakwater to sell parts.",false)
		return
	if not picked() or not gear.can_recycle(item()):
		notice("Select an unpinned spare without a chip or saved build.",false)
		return
	var price = gear.price(item())
	var nameplate = gear.title(item())
	if not ask("sell%d"%source,"Sell %s for %d scrap?    Select again to confirm."%[nameplate,price]):
		return
	if gear.salvage(source):
		# A queued delivery can occupy the very address we just freed.
		# Only keep it selected if it belongs to the same mount.
		if not picked() or item().slot!=gear.mount_type(port):
			source = -1
		changed("Sold %s    /    +%d scrap"%[nameplate,price])

func short(title,keyboard,controller):
	var suffix = controller if pad else keyboard
	return title+("    ["+suffix+"]" if suffix!="" else "")

func fit_text(x,y,text,width,size=18,tint=ICE,strong=false):
	var face = bold if strong else font
	var copy = str(text)
	while size>13 and face.get_string_size(copy,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>width:
		size -= 1
	label(x,y,copy,size,tint,strong,width)

func corner(rect,active=false):
	cut_panel(rect,AQUA if active else STEEL,10)
	cut_panel(rect.grow(-1),Color("0c2234") if active else Color("0b1727"),9)

func action(rect,text,primary=false,enabled=true,selected=false):
	var over = enabled and not pad and rect.has_point(mouse)
	var ink = INK if primary and enabled else ICE if enabled else DIM
	var tint = ORANGE if primary and enabled else Color("16415a") if selected else Color("14283e") if enabled else Color("0b1827")
	var edge = ORANGE if primary and enabled else AQUA if over or selected else STEEL if enabled else LINE
	cut_panel(rect,edge,8)
	cut_panel(rect.grow(-1),tint.lightened(.14) if over else tint,7)
	var size = 18 if rect.size.y>=48 else 16
	while size>13 and bold.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>rect.size.x-15:
		size -= 1
	var mid = rect.get_center()
	middle(mid.x,mid.y+size*.35,text,size,ink,true)

func tab(i):
	return Rect2(535+148*i,104,143,60)

func hint():
	if page=="parts" and picked():
		var link = chips.part_hint(self)
		if link!="":
			return link
	if page=="parts" and picked() and item().has("chip"):
		return Fit.chip_note(gear,item(),fitted())
	if page=="storage" and gear.pending_rewards:
		var count = gear.pending_rewards.size()
		return "%d delivery waiting for space."%count if count==1 else "%d deliveries waiting for space."%count
	match page:
		"parts":
			if not fitted() and not picked():
				return "No part fitted. Choose a highlighted spare for this mount."
			if picked() and home():
				return "Preview only. Test fire compares both ships. Equip fits the highlighted part."
			return "Select a mount on the hull to see its matching parts in Cargo and Stash."
		"upgrade":
			if picked():
				return "Upgrading a spare keeps it in storage. Choose Parts to fit it."
			return "Fitted parts gain XP in combat. At level 10, choose a mastery."
		"chips":
			return chips.hint(self)
		"builds":
			if builds.group==builds.SET:
				return "Amber mounts would change. Select one to keep its current part."
			return "Saved ships share your actual parts. Upgrades carry across builds."
		"craft":
			return "Select a design to preview it. New parts go to Cargo first, then Stash."
		"storage":
			return "Right-click a spare to mark it for salvage." if home() else "Mark spares now and salvage them at Breakwater."
	return ""

func footer():
	line(22,811,1418,811,STEEL)
	var space = 686 if field() else 872
	if timer>0:
		var tint = GREEN if success else Color("ffc169")
		box(24,832,4,38,tint)
		fit_text(43,858,status,space-14,19,tint,true)
	elif pad:
		var stick = "Stick   Mount     Up / down   Fitted / spare" if page=="parts" else "Stick   Mount"
		if page=="craft":
			stick += "     LB / RB   Categories"
		fit_text(29,843,hint(),space,18,PEARL)
		fit_text(29,874,stick+"     LT / RT   Tools     D-pad   Select     A   Use     B   Back",space,17,SILVER,true)
	else:
		fit_text(29,843,hint(),space,18,PEARL)
		var context = "PgUp / PgDn    Cycle spares" if page=="parts" else "Tab    Parts" if page!="storage" else "E    Review in Parts"
		if page=="craft":
			context = "PgUp / PgDn    Categories"
		fit_text(29,874,"A / D    Mount         [ / ]    Tools         "+context,space,17,SILVER,true)
	if home():
		action(TEST,short("Test fire","F2","Start"))
	elif field():
		action(LOG,short("Flight log","F4","RS down"))
		action(PREFS,short("Settings","F3","RS up"))
		action(END,short("Withdraw","End","Start"))

func _process(dt):
	if not visible:
		return
	clock = g.clock
	if timer>0:
		timer -= dt
		if timer<=0:
			cancel()
	queue_redraw()

func _draw():
	if not gear or not visible:
		return
	# No remnants of a second inventory, the paused game or the hangar
	# are actionable underneath this screen.
	box(0,0,1440,900,Color("06101d"))
	box(0,0,1440,90,Color("0c1c2d"))
	line(0,90,1440,90,STEEL)
	box(23,20,4,53,AQUA)
	var location = "BREAKWATER" if home() else "FLIGHT PAUSED" if field() else "FLIGHT REPORT" if origin=="debrief" else "EXPLORE"
	caption(43,35,location,17,AQUA)
	label(42,73,"Ship",34,ICE,true)
	var stats = gear.stats()
	for i in 4:
		var id = [0,3,4,5][i]
		var x = 266+137*i
		caption(x,36,Gear.STATS[id].to_upper(),16,SILVER)
		label(x,69,str(stats[id])+Gear.UNITS[id],23,ICE,true)
	for i in 2:
		var x = 1027+162*i
		right(x,36,["SPORES","SCRAP"][i],16,SILVER,true)
		right(x,69,str(gear.spores if not i else gear.scrap),24,GREEN if not i else Color("ffd078"),true)
	action(BACK,short("Back","Esc","B"))
	for i in PAGES.size():
		var active = page==PAGES[i]
		var r = tab(i)
		var title = TITLES[i]
		if PAGES[i]=="storage" and gear.pending_rewards:
			title += "  +%d"%gear.pending_rewards.size()
		action(r,title,false,true,active)
		if active:
			box(r.position.x+10,r.end.y-4,r.size.x-20,4,AQUA)
	reset_preview()
	pane().draw(self)
	model.draw(self)
	footer()

func finish():
	if picked():
		gear.acknowledge(item())
	var context = origin
	hide()
	origin = ""
	cancel()
	g.controls.reset()
	g.release_controls()
	g.persist()
	if context=="explore":
		g.arcade.controller = pad
		g.arcade.hud.open(back_panel)
	elif context=="flight":
		g.change_view()
	elif context=="debrief":
		g.dock = false
	elif g.trip.active():
		g.trip.resume()
	else:
		g.front.open(g.Frontend.Page.TITLE)
	g.sfx("tick")

func suspend():
	# Free the viewport while flying. Restore the same inspection angle
	# on return, without carrying an armed transaction across contexts.
	resume_angle = model.viewer.index if model.viewer.active() else null
	cancel()
	hide()

func resume_tools():
	# The release of the button that dismissed a log or settings lands in
	# Ship. Do not leave that button held in the previous input handler.
	g.controls.reset()
	pad = g.controls.pad
	show()
	if resume_angle!=null and not model.viewer.active():
		model.viewer.index = resume_angle
		model.viewer.start(self)
		model.viewer.sync(self)
	resume_angle = null
	queue_redraw()

func trial(items,airframe=-1,computer=-2,rival=-1,lab=null):
	if not home() or g.drill.active or g.flying or items.size()!=11:
		notice("Use the firing range at Breakwater.",false)
		return
	var hull = gear.airframe if airframe<0 else airframe
	g.persist()
	g.release_controls()
	if origin=="explore":
		g.arcade.stop()
		g.arcade.ambience.stop()
		g.arcade.hide()
	previewing = true
	suspend()
	g.drill.lab = lab
	g.drill.begin(g,0,0,hull,items,rival,computer)

func return_trial():
	previewing = false
	if origin=="explore":
		g.arcade.show()
		g.arcade.score(g.arcade.track)
		g.arcade.ambience.enter(g.arcade.run.map.area)
		g.arcade.run.refresh()
	resume_tools()
	notice("Test complete. Your fitted ship is unchanged.")

func test_current():
	if page in ["parts","storage"]:
		reset_preview()
		if picked():
			propose(item())
	trial(candidate,frame_id,core_id)

func settings():
	if field():
		suspend()
		g.front.open(g.Frontend.Page.OPTIONS,true)

func withdraw():
	if field():
		suspend()
		g.front.open(g.Frontend.Page.ABORT,true)

func show_log():
	if field() and g.recorder.session:
		suspend()
		g.flight_log.open()

func click(p):
	if BACK.has_point(p):
		finish()
		return
	for i in PAGES.size():
		if tab(i).has_point(p):
			switch(PAGES[i])
			return
	if TEST.has_point(p) and home():
		test_current()
	elif field() and PREFS.has_point(p):
		settings()
	elif field() and LOG.has_point(p):
		show_log()
	elif field() and END.has_point(p):
		withdraw()
	elif not model.click(self,p):
		pane().click(self,p)

func change_tab(step):
	switch(PAGES[posmod(PAGES.find(page)+step,PAGES.size())])

func key(code):
	match code:
		KEY_I,KEY_O,KEY_ESCAPE:
			finish()
			return
		KEY_BRACKETLEFT,KEY_BRACKETRIGHT:
			change_tab(-1 if code==KEY_BRACKETLEFT else 1)
			return
		KEY_A,KEY_D:
			select_port(PORTS[posmod(PORTS.find(port)+(-1 if code==KEY_A else 1),11)])
			return
		KEY_V:
			model.key(self,code)
			return
		KEY_END:
			withdraw()
			return
		KEY_F3:
			settings()
			return
		KEY_F4:
			show_log()
			return
		KEY_F2:
			if home():
				test_current()
			return
	if pane().key(self,code):
		return
	match code:
		KEY_U: switch("upgrade")
		KEY_K: switch("chips")
		KEY_P,KEY_S: switch("builds")
		KEY_G,KEY_J: switch("craft")
		KEY_TAB: switch("parts")
		KEY_N: next_find()
		KEY_DELETE:
			if page=="parts":
				sell()

func observe_axis(ev):
	# While flying these axes steer and fire. Require release before a held
	# control can switch tabs or move the cursor in the fitting bay.
	if ev.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
		active_stick[ev.axis] = absf(ev.axis_value)>.28
	elif ev.axis==JOY_AXIS_RIGHT_X:
		active_view = absf(ev.axis_value)>.28
	elif ev.axis==JOY_AXIS_RIGHT_Y:
		active_log = absf(ev.axis_value)>.28
	elif ev.axis in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]:
		active_tabs[int(ev.axis==JOY_AXIS_TRIGGER_RIGHT)] = ev.axis_value>.28

func handle(ev):
	if ev is InputEventMouseMotion:
		if ev.relative!=Vector2.ZERO:
			mouse = ev.position
			pad = false
	elif ev is InputEventMouseButton and ev.pressed:
		mouse = ev.position
		pad = false
		if ev.button_index==MOUSE_BUTTON_LEFT:
			click(mouse)
		elif ev.button_index==MOUSE_BUTTON_RIGHT and page=="storage":
			storage.quick(self,mouse)
		elif ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			key(KEY_PAGEUP if ev.button_index==MOUSE_BUTTON_WHEEL_UP else KEY_PAGEDOWN)
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		mouse = Vector2(-1000,-1000)
		pad = false
		key(ev.keycode)
	elif ev is InputEventJoypadButton and ev.pressed:
		mouse = Vector2(-1000,-1000)
		pad = true
		g.controls.device = ev.device
		var map = {JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,
			JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN,JOY_BUTTON_A:KEY_ENTER,
			JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_X:KEY_Q,JOY_BUTTON_Y:KEY_Y,
			JOY_BUTTON_LEFT_SHOULDER:KEY_PAGEUP,JOY_BUTTON_RIGHT_SHOULDER:KEY_PAGEDOWN,
			JOY_BUTTON_LEFT_STICK:KEY_L,JOY_BUTTON_RIGHT_STICK:KEY_U,
			JOY_BUTTON_BACK:KEY_SPACE,JOY_BUTTON_START:KEY_F2 if home() else KEY_END}
		if map.has(ev.button_index):
			key(map[ev.button_index])
	elif ev is InputEventJoypadMotion and ev.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
		if absf(ev.axis_value)<=.28:
			active_stick[ev.axis] = false
		elif absf(ev.axis_value)>.65 and not active_stick.has(true):
			pad = true
			g.controls.device = ev.device
			active_stick[ev.axis] = true
			mouse = Vector2(-1000,-1000)
			if ev.axis==JOY_AXIS_LEFT_X:
				key(KEY_A if ev.axis_value<0 else KEY_D)
			elif page=="parts" and ev.axis_value<0:
				select_port(port,true)
			elif page=="parts" and not picked():
				select_port(port)
	elif ev is InputEventJoypadMotion and ev.axis==JOY_AXIS_RIGHT_X:
		if absf(ev.axis_value)<=.28:
			active_view = false
		elif absf(ev.axis_value)>.65 and not active_view and not active_log:
			active_view = true
			pad = true
			g.controls.device = ev.device
			mouse = Vector2(-1000,-1000)
			key(KEY_V)
	elif ev is InputEventJoypadMotion and ev.axis==JOY_AXIS_RIGHT_Y:
		if absf(ev.axis_value)<=.28:
			active_log = false
		elif absf(ev.axis_value)>.75 and not active_view and not active_log:
			active_log = true
			if field():
				pad = true
				g.controls.pad = true
				g.controls.device = ev.device
				mouse = Vector2(-1000,-1000)
				key(KEY_F3 if ev.axis_value<0 else KEY_F4)
	elif ev is InputEventJoypadMotion and ev.axis in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]:
		var axis = int(ev.axis==JOY_AXIS_TRIGGER_RIGHT)
		if ev.axis_value<.28:
			active_tabs[axis] = false
		elif ev.axis_value>.65 and not active_tabs[axis]:
			active_tabs[axis] = true
			pad = true
			g.controls.device = ev.device
			mouse = Vector2(-1000,-1000)
			change_tab(1 if axis else -1)
	g.controls.pad = pad
	if origin=="explore":
		g.arcade.controller = pad
	queue_redraw()
