extends "res://ui/canvas.gd"

const Sector = preload("res://world/rogue_map.gd")
const Record = preload("res://world/rogue.gd")
const View = preload("res://ui/arcade_view.gd")
const Briefing = preload("res://ui/gate_briefing.gd")
const Fit = preload("res://ui/fit_preview.gd")
const Case = preload("res://ui/case_file.gd")
const Radio = preload("res://ui/radio.gd")
const Freight = preload("res://world/freight.gd")
const ConvoyArt = preload("res://ui/convoy_art.gd")
const Tide = preload("res://world/tide.gd")
const Coast = preload("res://ui/brine_hud.gd")
const Outfit = Rect2(1114,328,169,58)
const GOLD = View.GOLD
const FULL = Rect2(110,85,1220,730)
const CLOSE = Rect2(1130,116,156,44)
const GO = Rect2(960,713,324,62)
const OTHER = Rect2(603,713,338,62)
const EXTRA = Rect2(157,713,339,62)
const SELL = Rect2(1114,252,169,66)
const MANAGE = Rect2(1114,395,169,61)
const NEW = Rect2(1114,200,169,43)
const LOCAL_MAP = Rect2(1162,114,238,114)
const CHART = Rect2(165,227,696,334)
const BAG = Rect2(976,17,151,45)
const MAP = Rect2(1138,17,143,45)
const MENU = Rect2(1292,17,123,45)
const PROMPT = Rect2(532,689,376,47)
const OPTIONS = Rect2(158,422,280,60)
const FORMAT = {
	"intro":["MINISTRY WARRANT   /   01","The Lantern convoy"],
	"map":["FLIGHT COMPUTER","Case file"],
	"jumps":["BREAKWATER   /   TRANSIT","Waypoints"],
	"shop":["BREAKWATER   /   PARTS","Outfitter"],
	"gamble":["BREAKWATER   /   BLIND LOTS","Gamble"],
	"crew":["BREAKWATER   /   CONTRACTS","Mercenaries"],
	"stash":["PILOT   /   EQUIPMENT","Cargo & stash"],
	"pause":["FLIGHT SUSPENDED","Paused"],
	"down":["RECOVERY CREW","Towed to Breakwater"],
	"witness":["RESCUE   /   WITNESS","Statement recorded"],
	"reset":["NEW WARRANT","Reopen the case?"],
	"evidence":["RECOVERED TRANSMISSION","Evidence secured"]
}
var a
var panel = ""
var selected = 0
var feedback = ""
var success = false
var last_item = null
var receipt = -1
var finds = {}
var right_wing = false
var selling = false
var chart = preload("res://ui/sector_chart.gd").new()
var mounts = preload("res://ui/stash_mounts.gd").new()
var trader = preload("res://ui/black_market.gd").new()
var loot_rect = Rect2()
var bridge_rect = Rect2()
var flagship = preload("res://ui/bridge_hud.gd").new()
var loot = preload("res://ui/salvage_notice.gd").new()

func halo(p,radius,tint):
	draw_texture_rect(a.glow,Rect2(p-Vector2.ONE*radius,Vector2.ONE*2*radius),false,tint)

func _ready():
	a = get_parent()

func inventory():
	var exact = loot.inspect(a.gear)
	open("stash")
	if exact>=0:
		selected = exact

func training():
	var installed = loot.training(a.gear)
	if installed<0:
		return false
	loot.clear()
	a.g.trip.outfit(installed)
	if a.g.gear.at(installed).level==a.gear.MAX_LEVEL:
		a.g.master_panel.open()
	return true

func open(page):
	if panel=="stash":
		acknowledge()
	a.stop()
	if page!="":
		a.transit.finish()
		loot_rect = Rect2()
		bridge_rect = Rect2()
	panel = page
	selected = 0
	feedback = ""
	last_item = null
	receipt = -1
	trader.reset()
	right_wing = a.gear and a.gear.supports[0]!=null and a.gear.supports[1]==null
	selling = false
	if page in ["intro","evidence"]:
		Textures.request([Radio.Campaign.CHAPTERS,Radio.Campaign.PORTRAITS,Radio.PORTRAITS])
	if page!="evidence":
		flagship.finale = 0
	if page=="crew" and a.run.record.escort>=0:
		selected = a.run.record.escort
	if page=="jumps":
		if a.run.record.seen(Tide.ZONE):
			Textures.request([Coast.Descent.REEF])
		var next = chart.bearing.waypoint(a)
		selected = (next if next>0 else a.anchor.get("area",1))-1
	if page=="map":
		chart.build(self)
	if page=="stash":
		loot.clear()
		mounts.reset()
		for i in 64:
			if a.gear.at(address(i)):
				selected = i
				break
		list_finds()
		if finds:
			selected = finds.keys()[0]
	queue_redraw()

func acknowledge():
	if finds.has(selected) and is_same(a.gear.at(address(selected)),finds[selected]):
		a.gear.acknowledge(finds[selected])
	finds.erase(selected)

func list_finds():
	finds.clear()
	# Newest within each rarity, with the most unusual part up first.
	for tier in [3,2,1,0]:
		for part in a.gear.recent:
			if part.tier!=tier:
				continue
			var slot = a.gear.locate(part)
			if slot>=0 and not a.gear.mounted(slot):
				finds[slot if slot<32 else slot-a.gear.RESERVE+32] = part

func next_find():
	selling = false
	feedback = ""
	acknowledge()
	if finds:
		choose(finds.keys()[0])

func address(idx):
	if idx<0:
		return -1
	return idx if idx<32 else a.gear.RESERVE+idx-32

func count():
	if panel=="jumps":
		return 6 if a.run.record.seen(Tide.ZONE) else 5
	return {"shop":10,"gamble":10,"crew":3,"stash":64}.get(panel,0)

func row(i):
	match panel:
		"crew": return Rect2(158+i*381,230,362,367)
		"stash": return Rect2(160+(i%8)*57+(i/32)*482,291+((i%32)/8)*50,53,46)
		"jumps": return Rect2(158,216+i*76,525,69) if count()==6 else Rect2(158,219+i*83,525,73)
	return Rect2(155+(i/5)*345,213+(i%5)*87,334,78)

func choose(i):
	if panel=="stash" and selected!=i:
		acknowledge()
	if panel=="stash":
		mounts.select(self,i)
	selected = i
	selling = false
	feedback = ""
	last_item = null
	receipt = -1
	a.g.sfx("tick")

func note(text,ok=false):
	feedback = text
	success = ok
	a.g.sfx("equip" if ok else "alarm")
	if ok:
		if panel=="stash":
			list_finds()
			mounts.sync(self)
		a.run.refresh()
		a.g.persist()

func destination(item):
	if item.slot==8:
		return a.gear.SUPPORT+int(right_wing)
	return a.gear.destination(item)

func transfer():
	selling = false
	var gear = a.gear
	var src = address(selected)
	var part = gear.at(src)
	if not part:
		return
	var idx = (gear.reserve if selected<32 else gear.cargo).find(null)
	if idx<0:
		note("Destination full")
		return
	idx += 32 if selected<32 else 0
	if gear.move_item(src,address(idx)):
		selected = idx
		note(gear.title(part)+" moved to "+("stash" if selected>=32 else "cargo"),true)

func equip():
	selling = false
	var gear = a.gear
	var item = gear.at(address(selected))
	if item and gear.move_item(address(selected),destination(item)):
		note(gear.title(item)+" fitted",true)

func sell():
	if a.run.map.area!=0 or selected<0:
		return
	var gear = a.gear
	var source = address(selected)
	var part = gear.at(source)
	if not gear.can_recycle(part):
		note("Choose an unpinned part without sockets or saved builds")
		return
	var cost = gear.price(part)
	if not selling:
		note(("Press RB" if a.controller else "Press X")+" again to sell "+gear.title(part)+" for %d scrap"%cost)
		selling = true
		return
	if gear.salvage(source):
		note("Sold "+gear.title(part)+"    /    +%d scrap"%cost,true)
	selling = false

func buy():
	var gear = a.gear
	var dst = a.run.record.purchase(gear,selected,panel=="gamble")
	if dst<0:
		note("Both bays full" if gear.free_slot()<0 else "Insufficient scrap")
		return
	last_item = gear.at(dst)
	receipt = dst
	# Purchases stay discoverable through New Finds even after the pilot
	# leaves the counter. Do not award a second drop or filter a paid part.
	gear.acknowledge(last_item)
	gear.recent.push_front(last_item)
	trader.receive(self)
	note("Received "+gear.RARITY[last_item.tier]+" "+gear.title(last_item)+"    /    "+("Stash" if dst>=gear.RESERVE else "Cargo"),true)
	a.ambience.reward(last_item)

func review_purchase():
	# Duplicate rolls compare equal. Follow the transaction's actual address.
	var dst = trader.latest(a.gear)
	var wing = right_wing
	var purchased = trader.part
	open("stash")
	if purchased and dst>=0 and is_same(purchased,a.gear.at(dst)):
		selected = dst if dst<32 else dst-a.gear.RESERVE+32
		right_wing = wing

func hire():
	var state = a.run.record
	if not state.hire(a.gear,selected):
		note("Lost in action" if state.lost(selected) else "You already have a contract" if state.escort>=0 else "Insufficient scrap")
		return
	a.run.dock_crew()
	a.ambience.radio(true)
	note(Record.ROSTER[selected][0]+(" will stay at port" if state.berthed else " will fly with you"),true)

func inspect_salvage():
	var part = a.run.bridge.salvage
	if not part:
		return
	var at = a.gear.locate(part)
	confirm()
	open("stash")
	if at<0:
		note("Legendary part queued. Free a slot to collect it.",true)
	elif not a.gear.mounted(at):
		selected = at if at<32 else at-a.gear.RESERVE+32

func confirm():
	match panel:
		"intro":
			a.run.record.enter(a.gear)
			a.g.persist()
			open("")
			a.run.tell("Advance paid    /    +160 scrap    /    Open Waypoints to launch")
		"gate": a.g.trip.launch()
		"map":
			if chart.index>=0:
				chart.plot(self,chart.index)
			else:
				open("")
		"stash": equip()
		"shop","gamble": buy()
		"crew": hire()
		"jumps":
			if not a.jump(selected+1):
				note("Reach this area in flight to activate it")
		"evidence":
			a.run.briefing = -1
			if a.run.hull<=0:
				a.arrive(0)
				return
			open("")
			a.run.invincible = maxf(a.run.invincible,1.0)
			a.run.wing_guard = maxf(a.run.wing_guard,1.0)
		"reset":
			if a.run.record.next_case():
				a.anchor.clear()
				chart.bearing.lead.clear()
				chart.bearing.hunt.clear()
				a.arrive(0)
				a.run.tell("New warrant issued    /    Ministry reinforcements deployed")
		_: open("")

func can_reset():
	return a.run.map.area==0 and a.run.record.evidence(2)

func alternate():
	match panel:
		"stash": transfer()
		"pause","intro": a.leave()
		"map":
			if can_reset():
				open("reset")
		"reset": open("map")
		"evidence","down":
			a.arrive(0)
			open("jumps")

func key(code):
	if panel=="stash" and mounts.key(self,code):
		return
	if code==KEY_ESCAPE:
		if panel=="intro": a.leave()
		elif panel=="evidence": confirm()
		else: open("")
	elif code in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_E]:
		confirm()
	elif code==KEY_O and panel in ["gate","stash"]:
		a.g.trip.outfit()
	elif panel=="map" and code==KEY_Q:
		chart.toggle(self)
	elif panel=="map" and (code==KEY_L or (a.controller and code==KEY_C)) and chart.next_ace(self):
		return
	elif panel=="map" and code in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_W,KEY_A,KEY_S,KEY_D]:
		chart.cycle(self,-1 if code in [KEY_LEFT,KEY_UP,KEY_W,KEY_A] else 1)
	elif panel=="gate":
		if code in [KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D]:
			a.g.trip.adjust(-1 if code in [KEY_LEFT,KEY_A] else 1)
		elif code==KEY_F2 or (code==KEY_Q and a.controller):
			a.g.trip.train()
		elif code==KEY_L or (a.controller and code==KEY_I):
			Briefing.track(self)
	elif code==KEY_T:
		alternate()
	elif panel=="pause" and (code==KEY_S or (a.controller and code==KEY_Q)):
		a.g.trip.options()
	elif panel=="pause" and a.controller and code==KEY_I and not a.run.map.area:
		key(KEY_H)
	elif code==KEY_I and panel in ["shop","gamble"]:
		review_purchase()
	elif code==KEY_I and panel=="evidence":
		inspect_salvage()
	elif code==KEY_TAB or code==KEY_I:
		var target = "map" if code==KEY_TAB else "stash"
		if panel not in ["intro","evidence","witness","down","reset"]:
			open("" if panel==target else target)
	elif panel=="stash" and code==KEY_X:
		sell()
	elif panel=="stash" and (code==KEY_L or (a.controller and code==KEY_C)):
		a.g.trip.storage()
	elif panel=="stash" and code==KEY_N:
		next_find()
	elif code==KEY_Q and (panel=="stash" or (panel in ["shop","gamble"] and selected==8)):
		right_wing = not right_wing
		selling = false
		a.g.sfx("tick")
	elif panel=="pause" and code==KEY_H and not a.run.map.area:
		a.g.set_option("difficulty",(a.g.difficulty+1)%4)
	elif count():
		var stride = 8 if panel=="stash" else 1
		var step = 5 if panel in ["shop","gamble"] else 1
		if code in [KEY_UP,KEY_W,KEY_DOWN,KEY_S]:
			choose(posmod(selected+(-stride if code in [KEY_UP,KEY_W] else stride),count()))
		elif code in [KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D]:
			choose(posmod(selected+(-step if code in [KEY_LEFT,KEY_A] else step),count()))
		elif code>=KEY_1 and code<KEY_1+mini(count(),9):
			choose(code-KEY_1)
		elif code==KEY_0 and panel in ["shop","gamble"]:
			choose(9)

func click(p):
	if panel!="":
		if panel=="evidence" and flagship.finale>0:
			flagship.finale = 0
			return true
		if panel=="evidence" and Case.SALVAGE.has_point(p):
			inspect_salvage()
			return true
		if panel=="gate":
			Briefing.click(self,p)
			return true
		if panel=="stash" and mounts.click(self,p):
			return true
		if panel=="map" and chart.click(self,p):
			return true
		if panel=="map" and CHART.has_point(p):
			chart_course(p)
			return true
		for i in count():
			if row(i).has_point(p):
				choose(i)
				return true
		if CLOSE.has_point(p):
			key(KEY_ESCAPE)
		elif panel=="pause" and OPTIONS.has_point(p):
			a.g.trip.options()
		elif panel=="stash" and SELL.has_point(p):
			sell()
		elif panel=="stash" and Outfit.has_point(p):
			key(KEY_O)
		elif panel=="stash" and MANAGE.has_point(p):
			a.g.trip.storage()
		elif panel=="stash" and NEW.has_point(p):
			next_find()
		elif GO.has_point(p):
			confirm()
		elif OTHER.has_point(p):
			if panel in ["shop","gamble"]: review_purchase()
			else: alternate()
		elif EXTRA.has_point(p):
			if panel in ["stash","shop","gamble"]: key(KEY_Q)
			if panel=="pause": key(KEY_H)
		return true
	var checking = loot_rect.has_area() and loot.CHECK.has_point(p)
	if checking and training():
		return true
	if BAG.has_point(p) or (checking and loot.inspect(a.gear)>=0):
		inventory()
	elif MAP.has_point(p) or (a.run.map.area and flagship.hide_map<=0 and LOCAL_MAP.has_point(p)):
		open("map")
	elif MENU.has_point(p):
		a.pause()
	elif a.run.map.area and chart.bearing.click(self,p):
		return true
	elif a.run.map.area and PROMPT.has_point(p) and show_prompt(a.run.map.closest(a.run.pos)):
		a.interact(a.run.map.closest(a.run.pos))
	else:
		return false
	return true

func chart_course(p):
	var map = a.run.map
	var pin = chart.at(p)
	if pin>=0:
		chart.plot(self,pin)
	else:
		course_to((p-CHART.get_center())*map.bounds.size/CHART.size,null)

func course_to(point,goal):
	var map = a.run.map
	if goal and (map.area==0 or a.run.pos.distance_to(point)<Sector.RADIUS):
		open("")
		if not map.area:
			open(a.SERVICES[goal.to])
		else:
			a.interact(goal)
		return
	if map.route(a.run.pos,point).is_empty():
		note("No route. Check bulkheads and bridge access.")
		return
	open("")
	a.navigate(point,goal)

func incoming_rescue():
	return a.radio.left>0 and a.radio.who==Radio.CIVILIAN and a.run.record.lantern.active(a.run.map.area)

func show_prompt(site):
	return site and not (site.kind=="stargate" and site.completed and incoming_rescue())

func convoy_orders():
	var c = a.run.convoy
	var heading = c.hauler.title.to_upper()
	var tone = GOLD
	var hint = c.tip
	if c.stage==c.BOARD:
		tone = GREEN
		heading += "    /    CARGO   %d%%"%floori(c.progress*100)
		meter(308,820,164,c.progress,GREEN,6)
		hint = "Stay close to take the cargo" if c.distance<=c.tether else "Close to within %d m to board"%roundi(c.tether)
	elif c.wake:
		tone = RED
		heading += "    /    DISCHARGE"
		hint = "Fly across the wake or dash through it"
	else:
		heading += "    /    DRIVES DISABLED    %d / 2"%c.disabled
		if c.exposed:
			tone = GREEN
			if not a.options.values.auto_fire and not a.focus and not a.trigger and not a.held.has(KEY_SPACE):
				hint = "Shoot the exposed drive    "+("[RT]" if a.controller else "[Space]")
		elif c.distance>c.OUTER:
			hint = "Catch the freighter and get behind it"
		elif c.distance<c.INNER:
			hint = "Drop back behind the engines"
	caption(26,835,heading,18,tone)
	label(26,875,hint,22,ICE,true)

func nav():
	var run = a.run
	var zone = run.map.area
	box(0,0,1440,81,Color("04101df6"))
	line(0,81,1440,81,STEEL)
	caption(30,30,"EXPLORE    /    "+Sector.KINDS[zone],17,AQUA)
	label(29,64,Sector.NAMES[zone],29,ICE,true)
	if not zone:
		caption(393,31,"SAFE HARBOR    /    DIFFICULTY   "+a.g.Challenge.NAMES[a.g.difficulty].to_upper(),17,GREEN)
		label(393,60,"Choose a berth or outfit your ship    "+("[RS]" if a.controller else "[O]"),20,ICE,true)
	else:
		for i in 2:
			var x = 335+i*211
			var v = run.shield if i else run.hull
			var maximum = run.stats[5-i]
			caption(x,36,"SHIELD" if i else "HULL",17,SILVER)
			right(x+180,35,"%d / %d"%[ceili(v),maximum],17,ICE,true)
			meter(x,49,180,v/maxf(1,maximum),AQUA if i else ORANGE,7)
	var mastery = run.systems.mastery
	var cells = zone and mastery.has_cells
	right(944,35 if cells else 49,"%d   SCRAP"%a.gear.scrap,19,GOLD,true)
	if cells:
		var reserve = mastery.charged.reserve
		caption(762,59,"VOLLEY",15,GOLD if reserve>=3 else SILVER)
		for i in 3:
			meter(825+i*41,49,36,reserve-i,GOLD if reserve>=3 else AQUA,7)
	var added = a.gear.recent.size()
	button(BAG,"Gear"+(" +%d"%added if added else "")+("   [Y]" if a.controller else "   [I]"))
	button(MAP,"Map    [View]" if a.controller else "Map    [Tab]")
	button(MENU,"Start" if a.controller else "Esc")
	if zone:
		if flagship.hide_map<=0:
			minimap(LOCAL_MAP,false)
		var site = run.map.closest(run.pos)
		if show_prompt(site):
			var action = "Inspect  " if site.kind=="stargate" else "Open  " if site.kind in ["cache","witness"] else "Enter  "
			button(PROMPT,action+site.title+("     [A]" if a.controller else "     [E]"),true)
		elif a.recall>0:
			middle(720,648 if flagship.below>0 else 720,"Returning to port   %.1f"%a.recall,22,AQUA,true)
		if run.record.enlisted():
			var row_data = Record.ROSTER[run.record.escort]
			var y = 424 if flagship.lower_wing>0 else 108
			frame(Rect2(25,y,235,64),Color("02121ef0"),LINE)
			label(39,y+27,row_data[0],18,GREEN,true)
			right(243,y+27,str(ceili(run.wing_hp)),17,ICE,true)
			meter(40,y+41,201,run.wing_hp/float(row_data[3]),GREEN,6)
			frame(Rect2(25,y+64,235,35),Color("02121ef0"),LINE)
			label(39,y+88,("In cover" if run.guard else "On attack")+("   /   Switch [LS]" if a.controller else "   /   Switch [C]"),16,AQUA)
		frame(Rect2(0,806,1440,94),Color("030d19ee"))
		if run.bridge.active:
			flagship.status(self)
		elif run.convoy.active:
			convoy_orders()
		elif zone==Sector.SALT:
			Coast.orders(self)
		else:
			var help = a.lantern.hint(a)
			var rescue = help!="" and (incoming_rescue() or chart.bearing.id.begins_with("lantern-"))
			if rescue:
				caption(26,835,"OPTIONAL RESCUE    /    "+("MAP    [VIEW]" if a.controller else "MAP    [TAB]"),18,GREEN)
			elif help!="":
				label(26,835,"Rescue     /     "+help,18,GREEN,true)
			elif chart.bearing.lead.active():
				label(26,835,chart.bearing.lead.hint(a),17,GOLD,true)
			elif chart.bearing.hunt.area:
				label(26,835,chart.bearing.hunt.hint(a),17,GOLD,true)
			else:
				caption(26,835,"MINISTRY BLOCKADE    /    "+a.g.Challenge.NAMES[a.g.difficulty].to_upper(),17,ORANGE)
			label(26,875,help if rescue else run.map.objective(),22,ICE,true)
		for i in 2:
			var t = run.charge if i else run.dash
			var x = 764+203*i
			var pad_keys = "PULSE    [X]" if i else "DASH    [RB]"
			caption(x,839,pad_keys if a.controller else "PULSE    [Q]" if i else "DASH    [SHIFT]",18,AQUA)
			label(x,873,"Ready" if t<=0 else "%.1f s"%t,19,GREEN if t<=0 else SILVER,true)
		caption(1174,839,"RECALL    [LB]" if a.controller else "RECALL    [T]",18,GOLD)
		label(1174,873,"Return to port",19,ICE,true)
	else:
		frame(Rect2(0,820,1440,80),Color("030d19ef"))
		var hop = chart.bearing.waypoint(a)
		var course = "GATE LEAD" if chart.bearing.lead.active() else "BOUNTY"
		caption(28,849,course if hop>0 else "NEXT MOVE",17,ORANGE)
		var order = "Launch to "+Sector.NAMES[hop] if hop>0 else "Review your case file" if run.record.evidence(2) else "Travel to High Court" if run.record.unlocked(4) else "Recover both flight logs" if run.record.seen(1) else "Launch into Picket Drift"
		label(28,880,order,20,ICE,true)
		if run.notice_time>0:
			middle(720,870,run.noticed,17,ICE,true)
		else:
			middle(720,870,"Waypoints    [A]       /       Map    [View]" if a.controller else "Waypoints    [Enter]       /       Map    [Tab]",18,AQUA,true)
		var contract = "Solo flight"
		if run.record.escort>=0:
			contract = Record.ROSTER[run.record.escort][0]+("  /  At port" if run.record.berthed else "  /  On wing")
		right(1408,869,contract,19,GREEN,true)
	if zone and run.notice_time>0 and panel=="" and flagship.below<=0 and not (run.bridge.active and run.noticed.ends_with("Overdrive")):
		frame(Rect2(349,747,742,44),INK,STEEL)
		middle(720,776,run.noticed,18,ICE,true)

func minimap(rect,full):
	if chart.surface_map(self,rect,full):
		return
	var map = a.run.map
	var scale_factor = rect.size/map.bounds.size
	var center = rect.get_center()
	frame(rect,Color("061425ed"),STEEL)
	for wall in map.walls:
		draw_rect(Rect2(center+wall.position*scale_factor,wall.size*scale_factor),RED if wall==Sector.DOOR else Color("67859e"))
	for e in a.run.enemies:
		var p = center+e.pos*scale_factor
		if chart.freight_blip(self,e,p,full):
			continue
		if chart.ace_blip(self,e,p,full):
			continue
		if e.elite:
			ring(p.x,p.y,10 if full else 5,GOLD,2)
		draw_circle(p,4 if full else 2,RED)
	for s in map.sites:
		var p = center+s.pos*scale_factor
		if chart.descent_blip(self,s,p,full):
			continue
		var color = GOLD if s.kind=="cache" else GREEN if s.kind=="witness" else AQUA if s.to<0 or map.area==0 or a.run.record.unlocked(s.to) else RED
		var size = 9 if full else 4
		if s.kind=="stargate":
			color = View.Gate.color(self,s)
			View.Gate.diamond(self,p,size+1,color)
		else:
			draw_colored_polygon(PackedVector2Array([p+Vector2.UP*size,p+Vector2.RIGHT*size,p+Vector2.DOWN*size,p+Vector2.LEFT*size]),color)
	var pos = center+a.run.pos*scale_factor
	ring(pos.x,pos.y,10 if full else 6,GREEN,2)
	draw_circle(pos,4,GREEN)

func chrome():
	box(0,0,1440,900,Color("020710be"))
	frame(FULL,Color("081322fa"),STEEL)
	box(111,86,7,99,AQUA)
	caption(157,125,FORMAT[panel][0],18,AQUA)
	var cleared = panel=="evidence" and a.run.briefing==2
	label(155,169,"Warrant revoked" if cleared else FORMAT[panel][1],35,ICE,true)
	if panel=="evidence":
		var credit = 250 if a.gear.legendary(7) else 125
		caption(665,145,"+%d SCRAP"%credit+("    /    +3 SPORES" if cleared else ""),19,GREEN)
	right(1095,145,"%d   SCRAP"%a.gear.scrap,19,GOLD,true)
	button(CLOSE,"Back    [B]" if a.controller else "Back    [Esc]")
	line(156,191,1285,191,STEEL)
	if feedback!="" and panel not in ["shop","gamble"]:
		var size = 17
		while panel=="map" and size>12 and font.get_string_size(feedback,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>370:
			size -= 1
		right(1281,686,feedback,size,GREEN if success else RED,true)

func case_map():
	minimap(CHART,true)
	chart.draw(self)
	if not chart.surface_legend(self):
		View.Gate.diamond(self,Vector2(182,594),8,View.Gate.GOLD)
		var discovered = a.run.record.gates.found().size()
		caption(208,600,"STARGATES    %d / 21          GOLD   /   OPEN         CORAL   /   LOCKED         GREEN   /   CLEARED"%discovered,17,SILVER)
	var order = a.run.map.objective()
	if not a.run.map.area:
		var hop = chart.bearing.waypoint(a)
		if a.run.record.evidence(2):
			order = "Broadcast delivered    /    Warrant revoked"
		elif hop>0:
			order = "Launch to "+Sector.NAMES[hop]
		elif a.run.record.seen(1):
			order = "Open Waypoints to return to a visited sector"
	label(165,643,order,20,ICE,true)
	if not chart.ace_card(self):
		for i in 3:
			var x = 902
			var y = 240+i*135
			var known = a.run.record.evidence(i)
			caption(x,y,"%02d    /    "%(i+1)+("SECURED" if known else "MISSING"),18,GREEN if known else ORANGE)
			label(x,y+34,Record.FILES[i][1],24,ICE,true)
			label(x,y+65,Record.FILES[i][0],18,SILVER)
			line(x,y+88,1280,y+88,LINE)
	if a.run.map.area!=Tide.ZONE:
		label(902,656,"Witnesses    %d / 3     + Living part"%a.run.record.witnesses(),18,GREEN,true)
	label(164,748,"Broadcasts sent    %d"%a.run.record.wins,19,GOLD,true)
	if can_reset():
		button(OTHER,"New warrant    [LB]" if a.controller else "New warrant    [T]")
	else:
		label(461,748,"D-pad select    /    X pin" if a.controller else "Click to fly    /    Right-click to pin",17,AQUA)
	var action = "Plot course" if chart.index>=0 else "Return"
	button(GO,action+("    [A]" if a.controller else "    [Enter]"),true)

func freight_signal(zone):
	var state = a.run.record
	return (zone==Sector.DRIFT or state.seen(zone)) and Freight.available(state,zone)

func waypoints():
	var state = a.run.record
	var lead = chart.bearing.lead
	var next = chart.bearing.waypoint(a)
	for i in count():
		var id = i+1
		var unlocked = id==1 or state.seen(id)
		var r = row(i)
		frame(r,Color("15354a") if i==selected else PANEL,AQUA if i==selected else LINE)
		label(179,r.position.y+45,"%02d    %s"%[id,Sector.NAMES[id]],21,ICE if unlocked else DIM,true)
		var anchored = a.anchor.get("area")==id
		var status = "Beacon" if anchored else "Online" if unlocked else "Unvisited"
		if freight_signal(id):
			ConvoyArt.badge(self,Vector2(430,r.position.y+36),14,GOLD)
		if next==id:
			status = ("Beacon   /   " if anchored else "")+("Gate lead" if lead.active() else "Bounty")
		right(664,r.position.y+43,status,16,GOLD if anchored or next==id else GREEN if unlocked else DIM,true)
	var zone = selected+1
	if zone==Tide.ZONE:
		Coast.planet(self)
	else:
		View.sprite(self,[3,1,1,3,2][selected],Vector2(977,345),394 if zone in [2,3] else 224)
	caption(732,514,Sector.KINDS[zone],20,AQUA)
	var lines = [
		["Gold stargates lead to combat flights.","Board the derelicts to the northwest and northeast."],
		["Ministry customs have the bridge key.","Check the north holds for Major Locke."],
		["Inspect the south wards. Inspector Gray","is destroying the last witness records."],
		["Marshal Pell guards the Court approach.","Destroy his gunship for docking clearance."],
		["Pryce holds the key to the transmitter.","Breach the bridge and face Chancellor Voss."],
		Coast.waypoint(state)
	][selected]
	if zone==Sector.DRIFT and Tide.available(state) and not state.seen(Tide.ZONE):
		lines = ["Saltglass is open northeast of the Rift.","Descend to the coast to hunt Dredge Nine."]
	for i in 2:
		label(732,555+29*i,lines[i],19,ICE)
	if freight_signal(zone):
		var chart_key = "[View]" if a.controller else "[Tab]"
		frame(Rect2(732,601,553,66),Color("191b24"),Color(GOLD,.48))
		ConvoyArt.badge(self,Vector2(762,634),18,GOLD)
		caption(798,626,"INTERCEPT    /    "+Freight.name_of(zone).to_upper(),17,GOLD)
		label(798,651,"Track on arrival   %s     /     %s"%[chart_key,Freight.prize(zone)],18,ICE,true)
	elif zone==Tide.ZONE:
		Coast.report(self,state)
	if next>0 and lead.active():
		caption(160,733,"TRACKING    /    "+state.gates.get_site(lead.id).title.to_upper(),18,GOLD)
		label(160,767,lead.hint(a),18,ICE,true)
	elif next>0:
		caption(160,733,"MINISTRY BOUNTY",18,GOLD)
		label(160,767,chart.bearing.hunt.hint(a),18,ICE,true)
	else:
		label(160,746,"Visit a destination in flight to unlock its waypoint.",18,SILVER)
	button(GO,"Launch    [A]" if a.controller else "Launch    [Enter]",true,not (zone==1 or state.seen(zone)))

func contract():
	var state = a.run.record
	for i in 3:
		var pilot = Record.ROSTER[i]
		var r = row(i)
		var x = r.position.x
		var p = Vector2(x+289,353)
		var lost = state.lost(i)
		var active = state.escort==i
		var tint = RED if lost else GREEN if active else AQUA
		frame(r,Color("13273b") if selected==i else PANEL,tint if selected==i else LINE)
		var face = Rect2(x+15,245,202,202)
		Radio.portrait(self,Radio.ROOK+i,face,lost)
		draw_rect(face,tint if selected==i else STEEL,false,1)
		if selected==i:
			box(x,230,r.size.x,4,tint)
			for y in [245,444]:
				box(x+15,y,24,3,tint)
				box(x+193,y,24,3,tint)
		var texture = Textures.fetch(a.Hull.LIVERY[[1,3,2][i]])
		draw_texture_rect(a.glow,Rect2(p-Vector2(72,72),Vector2(144,144)),false,Color(tint,.21))
		ring(p.x,p.y,54,Color(tint,.36))
		draw_texture_rect(texture,Rect2(p-Vector2(52,52),Vector2(104,104)),false,Color("494952") if lost else Color.WHITE)
		var flag = "FALLEN" if lost else ("BERTHED" if state.berthed else "ON WING") if active else "%d SCRAP"%pilot[2]
		middle(p.x,274,flag,16,tint,true)
		middle(p.x,438,"Offline" if lost else "%d hull"%pilot[3],16,SILVER)
		label(x+16,488,pilot[0],25,ICE,true)
		right(x+345,487,pilot[1],16,tint,true)
		line(x+16,507,x+345,507,STEEL)
		var copy = "“"+Radio.LAST[i]+"”" if lost else pilot[4]
		var rows = Radio.wrap_lines(self,copy,326,17)
		for j in rows.size():
			label(x+17,540+24*j,rows[j],17,SILVER)
	label(160,639,"A fallen pilot is gone forever. You can leave your wingmate at port between flights.",19,GOLD,true)
	label(160,751,"Call for cover [LS] and heal your wing with Pulse [X]." if a.controller else "Call for cover [C] and heal your wing with Pulse [Q].",17,SILVER)
	var title = "Hire" if state.escort!=selected else "Return to wing" if state.berthed else "Stay at port"
	if state.lost(selected):
		title = "Lost in action"
	elif state.escort>=0 and state.escort!=selected:
		title = "Already under contract"
	else:
		title += "    [A]" if a.controller else "    [Enter]"
	button(GO,title,true,state.lost(selected) or (state.escort>=0 and state.escort!=selected) or (state.escort<0 and a.gear.scrap<Record.ROSTER[selected][2]))

func aura(p,tint):
	draw_texture_rect(a.glow,Rect2(p-Vector2(135,135),Vector2(270,270)),false,Color(tint,.25))
	ring(p.x,p.y,84,Color(tint,.37))

func trade():
	trader.draw(self)

func wing_button():
	button(EXTRA,"Wing    /    "+("Right" if right_wing else "Left")+("    [X]" if a.controller else "    [Q]"))

func stash():
	var gear = a.gear
	button(Outfit,"Outfit    [RS]" if a.controller else "Outfit    [O]")
	if not a.run.map.area:
		button(MANAGE,"Manage    [LS]" if a.controller else "Manage    [L]")
	if finds:
		button(NEW,"%d new"%finds.size()+("    [LT]" if a.controller else "    [N]"))
	if gear.pending_rewards:
		right(1091,282,"%d queued"%gear.pending_rewards.size(),16,GOLD,true)
	for i in 2:
		var bay = gear.cargo if i==0 else gear.reserve
		caption(160+482*i,282,("CARGO" if i==0 else "STASH    /    RESERVE")+"     %d of 32"%(32-bay.count(null)),19,AQUA)
	for i in 64:
		var r = row(i)
		var item = gear.at(address(i))
		var color = Color(gear.COLORS[item.tier]) if item else LINE
		frame(r,Color("1c364e") if selected==i else PANEL,color if item else LINE)
		if item:
			icon(item,r.get_center(),39)
			if not gear.can_recycle(item):
				mounts.lock_icon(self,r.position+Vector2(12,12))
			if finds.has(i):
				var edge = r.position+Vector2(53,0)
				poly([edge.x-14,edge.y,edge.x,edge.y,edge.x,edge.y+14],GREEN)
		if selected==i:
			draw_rect(r.grow(2),ICE,false,2)
	mounts.draw(self)
	var part = gear.at(address(selected))
	if part:
		if a.run.map.area==0:
			button(SELL,("Confirm" if selling else "Sell   +%d"%gear.price(part))+("   [RB]" if a.controller else "   [X]"),selling,not gear.can_recycle(part))
		var equipped = gear.at(destination(part))
		var color = Color(gear.COLORS[part.tier])
		icon(part,Vector2(208,579),80)
		label(268,560,gear.title(part),23,color,true)
		mounts.progress(self,part)
		var installed = gear.title(equipped)+"    /    Lv %d"%equipped.level if equipped else "Empty"
		var fitted_size = 18
		while fitted_size>14 and bold.get_string_size("Fitted    "+installed,HORIZONTAL_ALIGNMENT_LEFT,-1,fitted_size).x>340:
			fitted_size -= 1
		label(268,623,"Fitted    "+installed,fitted_size,ICE,true)
		var preview = Fit.project(gear,part,destination(part))
		var hint = Fit.feature(preview)
		var size = 17
		while size>13 and font.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>455:
			size -= 1
		label(160,654,hint,size,GOLD)
		caption(628,511,"SHIP TOTALS    /    CHANGE IF FITTED",18,AQUA)
		var note = Fit.breakpoint_note(preview)
		var note_size = 16
		while note_size>13 and bold.get_string_size(note,HORIZONTAL_ALIGNMENT_LEFT,-1,note_size).x>363:
			note_size -= 1
		right(1281,511,note,note_size,GOLD,true)
		if preview.changes.size()<=8:
			Fit.table(self,preview,628,540,330,2,4,31)
		else:
			Fit.table(self,preview,628,540,211,3,4,31)
		if part.slot==8:
			wing_button()
	elif not mounts.empty(self):
		label(160,570,"Choose a part in either bay.",21,SILVER)
	button(OTHER,"To "+("stash" if selected<32 else "cargo")+("    [LB]" if a.controller else "    [T]"),false,not part)
	button(GO,"Equip    [A]" if a.controller else "Equip    [Enter]",true,not part)

func message_page():
	var lines = []
	var subtitle = ""
	var primary = "Continue"
	var second = ""
	var art = 0
	match panel:
		"pause":
			subtitle = Sector.NAMES[a.run.map.area]+"    /    "+a.g.Challenge.NAMES[a.g.difficulty]
			lines = ["Your ship, gear, crew and discoveries are saved automatically.",
				"After leaving, you’ll resume at Breakwater with your waypoints and gates."]
			button(OPTIONS,"Settings    [X]" if a.controller else "Settings    [S]")
			var auto = "Automatic fire on" if a.options.values.auto_fire else "Automatic fire off"
			label(472,459,auto+("    /    Hold RT to shoot" if a.controller else "    /    Switch in flight [F]"),18,AQUA,true)
			primary = "Resume"
			second = "Save and return to title"
			if not a.run.map.area:
				button(EXTRA,"Difficulty    /    "+a.g.Challenge.NAMES[a.g.difficulty]+("   [Y]" if a.controller else "   [H]"))
		"down":
			subtitle = "Your ship has been recovered."
			lines = ["Repairs are complete. Your equipment and evidence are safe.",
				"Surviving wingmates have returned. Fallen pilots stay on the memorial."]
			primary = "Visit port"
			second = "Waypoints"
		"reset":
			subtitle = "The Ministry has dispatched reinforcements."
			lines = ["Replace the cleared map with a more dangerous patrol.",
				"Reopen all lockers and fight for both logs again. You keep your",
				"equipment, earnings and surviving wingmate. Deaths are permanent."]
			primary = "New warrant"
			second = "Cancel"
			art = 2
	View.sprite(self,art,Vector2(1109,370),322)
	label(158,269,subtitle,26,GOLD,true)
	for i in lines.size():
		label(159,323+38*i,lines[i],20,ICE)
	line(157,519,1283,519,LINE)
	caption(158,562,"FREE FLIGHT",20,AQUA)
	label(159,603,"Left stick moves. Right stick aims and fires. A boards. RB dashes. X clears fire. LS switches wing orders." if a.controller else "Steer with WASD or hold left mouse. Tap to plot. Right mouse fires. Shift dashes, Q pulses, C calls your wing.",19,ICE)
	label(159,642,"Y swaps gear. View opens your map. LB recalls you to port if you avoid damage." if a.controller else "E interacts. I swaps gear. Tab opens your map. T recalls you to port if you avoid damage.",19,SILVER)
	if a.run.systems.mastery.has_cells:
		label(159,680,"A full bank releases a volley at your next target. Pulse also commands Echo and Relay wings.",18,GOLD)
	Case.buttons(self,primary,second)

func _draw():
	if not a or not a.gear:
		return
	if panel=="evidence" and flagship.finale>0:
		flagship.aftermath(self)
		return
	if panel=="" and a.run.map.area:
		a.camera.draw(self)
	nav()
	if panel=="":
		bridge_rect = flagship.draw(self)
		loot_rect = Rect2() if bridge_rect.has_area() else loot.draw(self)
		if incoming_rescue() and chart.bearing.tracked=="" and not chart.bearing.lead.active() and not a.run.path:
			chart.bearing.marker = Rect2()
		else:
			chart.bearing.draw(self)
		if not flagship.speaking(a):
			a.radio.draw(self)
	elif panel=="gate":
		Briefing.draw(self)
	elif panel!="":
		chrome()
		match panel:
			"intro": Case.opening(self)
			"witness": Case.witness(self)
			"evidence": Case.evidence(self)
			"map": case_map()
			"jumps": waypoints()
			"stash": stash()
			"crew": contract()
			"shop","gamble": trade()
			_: message_page()
	if a.g.save_due>0 and a.g.toast.begins_with("Save failed"):
		middle(720,75,"Save failed   /   Check storage",18,RED,true)
