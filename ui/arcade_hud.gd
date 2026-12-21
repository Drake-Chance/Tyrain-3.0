extends "res://ui/canvas.gd"

const Sector = preload("res://world/rogue_map.gd")
const Record = preload("res://world/rogue.gd")
const View = preload("res://ui/arcade_view.gd")
const Briefing = preload("res://ui/gate_briefing.gd")
const Outfit = Rect2(1114,328,169,58)
const GOLD = View.GOLD
const FULL = Rect2(110,85,1220,730)
const CLOSE = Rect2(1130,116,156,44)
const GO = Rect2(960,713,324,62)
const OTHER = Rect2(603,713,338,62)
const EXTRA = Rect2(157,713,339,62)
const SELL = Rect2(1114,252,169,66)
const LOCAL_MAP = Rect2(1162,114,238,114)
const CHART = Rect2(165,227,696,334)
const BAG = Rect2(976,17,151,45)
const MAP = Rect2(1138,17,143,45)
const MENU = Rect2(1292,17,123,45)
const PROMPT = Rect2(532,689,376,47)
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
var right_wing = false
var selling = false
var chart = preload("res://ui/sector_chart.gd").new()

func _ready():
	a = get_parent()

func open(page):
	a.stop()
	panel = page
	selected = 0
	feedback = ""
	last_item = null
	right_wing = false
	selling = false
	if page=="crew" and a.run.record.escort>=0:
		selected = a.run.record.escort
	if page=="jumps":
		selected = a.anchor.get("area",1)-1
	if page=="map":
		chart.build(self)
	if page=="stash":
		for i in 64:
			if a.gear.at(address(i)):
				selected = i
				break
	queue_redraw()

func address(idx):
	return idx if idx<32 else a.gear.RESERVE+idx-32

func count():
	return {"shop":10,"gamble":10,"crew":3,"jumps":5,"stash":64}.get(panel,0)

func row(i):
	match panel:
		"crew": return Rect2(158+i*381,230,362,367)
		"stash": return Rect2(160+(i%8)*57+(i/32)*482,252+((i%32)/8)*57,53,53)
		"jumps": return Rect2(158,219+i*83,525,73)
	return Rect2(155+(i/5)*345,213+(i%5)*87,334,78)

func choose(i):
	selected = i
	selling = false
	feedback = ""
	last_item = null
	a.g.sfx("tick")

func note(text,ok=false):
	feedback = text
	success = ok
	a.g.sfx("equip" if ok else "alarm")
	if ok:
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
	if a.run.map.area!=0:
		return
	var gear = a.gear
	var source = address(selected)
	var part = gear.at(source)
	if not gear.can_recycle(part):
		note("Choose an unpinned part without sockets or saved builds")
		return
	var cost = gear.price(part)
	if not selling:
		note("Press X again to sell "+gear.title(part)+" for %d scrap"%cost)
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
	note("Received "+gear.RARITY[last_item.tier]+" "+gear.title(last_item)+"    /    "+("Stash" if dst>=gear.RESERVE else "Cargo"),true)
	a.g.sfx("loot")

func hire():
	var state = a.run.record
	if not state.hire(a.gear,selected):
		note("Lost in action" if state.lost(selected) else "You already have a contract" if state.escort>=0 else "Insufficient scrap")
		return
	a.run.dock_crew()
	note(Record.ROSTER[selected][0]+(" will stay at port" if state.berthed else " will fly with you"),true)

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
			open("")
			a.run.invincible = maxf(a.run.invincible,1.0)
		"reset":
			if a.run.record.next_case():
				a.anchor.clear()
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
	if code==KEY_ESCAPE:
		if panel=="intro": a.leave()
		elif panel=="evidence": confirm()
		else: open("")
	elif code in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_E]:
		confirm()
	elif code==KEY_O and panel in ["gate","stash"]:
		a.g.trip.outfit()
	elif panel=="map" and code in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_W,KEY_A,KEY_S,KEY_D]:
		chart.cycle(self,-1 if code in [KEY_LEFT,KEY_UP,KEY_W,KEY_A] else 1)
	elif panel=="gate":
		if code in [KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D]:
			a.g.trip.adjust(-1 if code in [KEY_LEFT,KEY_A] else 1)
		elif code==KEY_F2 or (code==KEY_Q and a.controller):
			a.g.trip.train()
	elif code==KEY_T:
		alternate()
	elif code==KEY_TAB or code==KEY_I:
		var target = "map" if code==KEY_TAB else "stash"
		if panel not in ["intro","evidence","witness","down","reset"]:
			open("" if panel==target else target)
	elif panel=="stash" and code==KEY_X:
		sell()
	elif panel=="stash" and code==KEY_Q:
		right_wing = not right_wing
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

func click(p):
	if panel!="":
		if panel=="gate":
			Briefing.click(self,p)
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
		elif panel=="stash" and SELL.has_point(p):
			sell()
		elif panel=="stash" and Outfit.has_point(p):
			key(KEY_O)
		elif GO.has_point(p):
			confirm()
		elif OTHER.has_point(p):
			alternate()
		elif EXTRA.has_point(p):
			if panel=="stash": key(KEY_Q)
			if panel=="pause": key(KEY_H)
		return true
	if BAG.has_point(p):
		open("stash")
	elif MAP.has_point(p) or (a.run.map.area and LOCAL_MAP.has_point(p)):
		open("map")
	elif MENU.has_point(p):
		a.pause()
	elif a.run.map.area and PROMPT.has_point(p) and a.run.map.closest(a.run.pos):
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
	right(944,49,"%d   SCRAP"%a.gear.scrap,19,GOLD,true)
	button(BAG,"Gear    [Y]" if a.controller else "Gear    [I]")
	button(MAP,"Map    [View]" if a.controller else "Map    [Tab]")
	button(MENU,"Start" if a.controller else "Esc")
	if zone:
		minimap(LOCAL_MAP,false)
		var site = run.map.closest(run.pos)
		if site:
			var action = "Inspect  " if site.kind=="stargate" else "Open  " if site.kind in ["cache","witness"] else "Enter  "
			button(PROMPT,action+site.title+("     [A]" if a.controller else "     [E]"),true)
		elif a.recall>0:
			middle(720,720,"Returning to port   %.1f"%a.recall,22,AQUA,true)
		if run.record.enlisted():
			var row_data = Record.ROSTER[run.record.escort]
			frame(Rect2(25,108,235,64),Color("02121ef0"),LINE)
			label(39,135,row_data[0],18,GREEN,true)
			right(243,135,str(ceili(run.wing_hp)),17,ICE,true)
			meter(40,149,201,run.wing_hp/float(row_data[3]),GREEN,6)
			frame(Rect2(25,172,235,35),Color("02121ef0"),LINE)
			label(39,196,("In cover" if run.guard else "On attack")+("   /   Switch [LS]" if a.controller else "   /   Switch [C]"),16,AQUA)
		frame(Rect2(0,806,1440,94),Color("030d19ee"))
		caption(26,835,"MINISTRY BLOCKADE    /    "+a.g.Challenge.NAMES[a.g.difficulty].to_upper(),17,ORANGE)
		label(26,875,run.map.objective(),22,ICE,true)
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
		caption(28,849,"NEXT MOVE",17,ORANGE)
		var order = "Review your case file" if run.record.evidence(2) else "Travel to High Court" if run.record.unlocked(4) else "Recover both flight logs" if run.record.seen(1) else "Launch into Picket Drift"
		label(28,880,order,20,ICE,true)
		middle(720,870,"Waypoints    [A]       /       Map    [View]" if a.controller else "Waypoints    [Enter]       /       Map    [Tab]",18,AQUA,true)
		var contract = "Solo flight"
		if run.record.escort>=0:
			contract = Record.ROSTER[run.record.escort][0]+("  /  At port" if run.record.berthed else "  /  On wing")
		right(1408,869,contract,19,GREEN,true)
	if run.notice_time>0 and panel=="":
		frame(Rect2(349,747,742,44),INK,STEEL)
		middle(720,776,run.noticed,18,ICE,true)

func minimap(rect,full):
	var map = a.run.map
	var scale_factor = rect.size/map.bounds.size
	var center = rect.get_center()
	frame(rect,Color("061425ed"),STEEL)
	for wall in map.walls:
		draw_rect(Rect2(center+wall.position*scale_factor,wall.size*scale_factor),RED if wall==Sector.DOOR else Color("67859e"))
	for e in a.run.enemies:
		var p = center+e.pos*scale_factor
		if e.elite:
			ring(p.x,p.y,10 if full else 5,GOLD,2)
		draw_circle(p,4 if full else 2,RED)
	for s in map.sites:
		var p = center+s.pos*scale_factor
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
	label(155,169,FORMAT[panel][1],35,ICE,true)
	right(1095,145,"%d   SCRAP"%a.gear.scrap,19,GOLD,true)
	button(CLOSE,"Back    [Esc]")
	line(156,191,1285,191,STEEL)
	if feedback!="":
		right(1281,686,feedback,17,GREEN if success else RED,true)

func case_map():
	minimap(CHART,true)
	chart.draw(self)
	View.Gate.diamond(self,Vector2(182,594),8,View.Gate.GOLD)
	var discovered = a.run.record.gates.found().size()
	caption(208,600,"STARGATES    %d / 21          GOLD   /   OPEN         CORAL   /   LOCKED         GREEN   /   CLEARED"%discovered,17,SILVER)
	label(165,643,a.run.map.objective() if a.run.map.area or not a.run.record.evidence(2) else "Broadcast delivered    /    Warrant revoked",20,ICE,true)
	for i in 3:
		var x = 902
		var y = 240+i*135
		var known = a.run.record.evidence(i)
		caption(x,y,"%02d    /    "%(i+1)+("SECURED" if known else "MISSING"),18,GREEN if known else ORANGE)
		label(x,y+34,Record.FILES[i][1],24,ICE,true)
		label(x,y+65,Record.FILES[i][0],18,SILVER)
		line(x,y+88,1280,y+88,LINE)
	label(902,656,"Witnesses    %d / 3     + Living part"%a.run.record.witnesses(),18,GREEN,true)
	label(164,748,"Broadcasts sent    %d"%a.run.record.wins,19,GOLD,true)
	if can_reset():
		button(OTHER,"New warrant    [T]")
	else:
		label(461,748,"D-pad to select a destination" if a.controller else "Click the chart or use arrows to select a course.",17,AQUA)
	var action = "Plot course" if chart.index>=0 else "Return"
	button(GO,action+("    [A]" if a.controller else "    [Enter]"),true)

func waypoints():
	var state = a.run.record
	for i in 5:
		var id = i+1
		var unlocked = id==1 or state.seen(id)
		var r = row(i)
		frame(r,Color("15354a") if i==selected else PANEL,AQUA if i==selected else LINE)
		label(179,r.position.y+45,"%02d    %s"%[id,Sector.NAMES[id]],21,ICE if unlocked else DIM,true)
		var anchored = a.anchor.get("area")==id
		right(664,r.position.y+43,"Beacon" if anchored else "Online" if unlocked else "Unvisited",16,GOLD if anchored else GREEN if unlocked else DIM,true)
	var zone = selected+1
	View.sprite(self,[3,1,1,3,2][selected],Vector2(977,345),394 if zone in [2,3] else 224)
	caption(732,514,Sector.KINDS[zone],20,AQUA)
	var lines = [
		["Gold stargates lead to combat flights.","Board the derelicts to the northwest and northeast."],
		["Ministry customs have the bridge key.","Check the north holds for Major Locke."],
		["Inspect the south wards. Inspector Gray","is destroying the last witness records."],
		["Marshal Pell guards the Court approach.","Destroy his gunship for docking clearance."],
		["Pryce holds the key to the transmitter.","Breach the bridge and face Chancellor Voss."]
	][selected]
	for i in 2:
		label(732,555+29*i,lines[i],19,ICE)
	label(160,746,"Visit a destination in flight to unlock its waypoint.",18,SILVER)
	button(GO,"Launch    [Enter]",true,not (zone==1 or state.seen(zone)))

func contract():
	var state = a.run.record
	for i in 3:
		var pilot = Record.ROSTER[i]
		var r = row(i)
		var x = r.position.x
		var p = Vector2(x+181,357)
		var lost = state.lost(i)
		var active = state.escort==i
		var tint = RED if lost else GREEN if active else AQUA
		frame(r,Color("13273b") if selected==i else PANEL,tint if selected==i else LINE)
		var texture = Textures.fetch(a.Hull.LIVERY[[1,3,2][i]])
		aura(p,tint)
		draw_texture_rect(texture,Rect2(p-Vector2(83,83),Vector2(166,166)),false,Color("494952") if lost else Color.WHITE)
		var flag = "LOST IN ACTION" if lost else ("BERTHED" if state.berthed else "ON WING") if active else "%d SCRAP"%pilot[2]
		caption(x+18,263,flag,18,tint)
		right(x+345,263,"%d hull"%pilot[3],16,SILVER)
		middle(p.x,475,pilot[0],24,ICE,true)
		middle(p.x,506,pilot[1],17,tint,true)
		middle(p.x,559,pilot[4],15,SILVER)
	label(160,644,"One contract at a time. A fallen pilot is gone forever. Leave your wingmate at port to keep them safe.",19,GOLD,true)
	var title = "Hire" if state.escort!=selected else "Return to wing" if state.berthed else "Stay at port"
	button(GO,title+"    [Enter]",true,state.lost(selected) or (state.escort>=0 and state.escort!=selected))

func aura(p,tint):
	draw_texture_rect(a.glow,Rect2(p-Vector2(135,135),Vector2(270,270)),false,Color(tint,.25))
	ring(p.x,p.y,84,Color(tint,.37))

func trade():
	var gamble = panel=="gamble"
	var gear = a.gear
	for i in count():
		var rect = row(i)
		var x = rect.position.x
		var y = rect.position.y
		frame(rect,Color("163149") if selected==i else PANEL,AQUA if selected==i else LINE)
		var item = a.run.record.stock(gear,i)
		var price = a.run.record.price(i,gamble)
		if gamble:
			middle(x+37,y+51,"?",35,GOLD,true)
		else:
			icon(item,Vector2(x+37,y+39),56)
		label(x+78,y+33,gear.SLOTS[i] if gamble else gear.title(item),18,ICE,true)
		caption(x+78,y+59,"SEALED LOT" if gamble else gear.SLOTS[i].to_upper(),16,DIM)
		right(x+311,y+48,str(price),19,GOLD,true)
	var part = last_item if last_item or gamble else a.run.record.stock(gear,selected)
	if part:
		var color = Color(gear.COLORS[part.tier])
		aura(Vector2(1065,330),color)
		icon(part,Vector2(1065,330),120)
		middle(1065,463,gear.title(part),27,color,true)
		middle(1065,495,"%s    /    Level %d"%[gear.RARITY[part.tier],part.level],18,ICE)
		var y = 543
		var stats = gear.bonuses(part)
		for i in stats.size():
			if stats[i]:
				label(900,y,gear.STATS[i],18,SILVER)
				right(1231,y,"+%d"%stats[i]+gear.UNITS[i],18,GREEN,true)
				y += 29
	else:
		aura(Vector2(1065,330),GOLD)
		middle(1065,357,"?",80,GOLD,true)
		middle(1065,470,"Unidentified "+gear.SLOTS[selected].to_lower(),22,ICE,true)
		for i in 4:
			label(918,512+32*i,gear.RARITY[i],18,Color(gear.COLORS[i]),true)
			right(1227,512+32*i,str([45,35,16,4][i])+"%",18,ICE,true)
	var price = a.run.record.price(selected,gamble)
	label(160,740,"Each roll costs scrap. The slot is guaranteed." if gamble else "The listed stats and model are guaranteed.",18,SILVER)
	label(160,767,"Press I to compare and equip your purchase.",17,AQUA)
	button(GO,("Roll" if gamble else "Buy")+"    /    %d scrap    [Enter]"%price,true,gear.scrap<price or gear.free_slot()<0)

func stash():
	var gear = a.gear
	button(Outfit,"Outfit    [RS]" if a.controller else "Outfit    [O]")
	for i in 2:
		var bay = gear.cargo if i==0 else gear.reserve
		caption(160+482*i,231,("CARGO" if i==0 else "STASH    /    RESERVE")+"     %d of 32"%(32-bay.count(null)),19,AQUA)
	for i in 64:
		var r = row(i)
		var item = gear.at(address(i))
		var color = Color(gear.COLORS[item.tier]) if item else LINE
		frame(r,Color("1c364e") if selected==i else PANEL,color if item else LINE)
		if item:
			icon(item,r.get_center(),42)
			if not gear.can_recycle(item):
				box(r.position.x+4,r.position.y+4,6,6,GOLD)
		if selected==i:
			draw_rect(r.grow(2),ICE,false,2)
	var part = gear.at(address(selected))
	if part:
		if a.run.map.area==0:
			button(SELL,"Confirm    [X]" if selling else "Sell   +%d    [X]"%gear.price(part),selling,not gear.can_recycle(part))
		var equipped = gear.at(destination(part))
		var color = Color(gear.COLORS[part.tier])
		icon(part,Vector2(208,579),80)
		label(268,560,gear.title(part),23,color,true)
		var xp = "MAX" if part.level==gear.MAX_LEVEL else "%d/%d XP"%[part.xp,gear.need(part)]
		label(268,591,"%s   /   Lv %d   /   %s"%[gear.RARITY[part.tier],part.level,xp],17,SILVER)
		label(268,623,"Fitted    "+(gear.title(equipped) if equipped else "Empty"),18,ICE,true)
		var values = gear.bonuses(part)
		var old = gear.bonuses(equipped)
		var j = 0
		for i in 10:
			var diff = values[i]-old[i]
			if diff==0:
				continue
			var x = 628+211*(j/4)
			var y = 539+(j%4)*33
			label(x,y,gear.STATS[i],16,SILVER)
			right(x+190,y,"%+d"%diff+gear.UNITS[i],17,GREEN if diff>0 else RED,true)
			j += 1
		if part.slot==8:
			button(EXTRA,"Wing    /    "+("Right" if right_wing else "Left")+"    [Q]")
	else:
		label(160,570,"Choose a part in either bay.",21,SILVER)
	button(OTHER,"To "+("stash" if selected<32 else "cargo")+"    [T]",false,not part)
	button(GO,"Equip    [Enter]",true,not part)

func message_page():
	var lines = []
	var subtitle = ""
	var primary = "Continue"
	var second = ""
	var art = 0
	match panel:
		"witness":
			var person = Record.WITNESSES[a.run.map.area]
			subtitle = person[0]+"    /    "+Sector.NAMES[a.run.map.area]
			lines = [person[1],person[2],"Rescue paid    /    +85 scrap",
				"All three witnesses are safe. A living part awaits in your cargo." if a.run.record.witnesses()==3 else "Rescue all three witnesses for a living part."]
		"intro":
			subtitle = "They put your name on the firing order."
			lines = ["You pulled survivors from the wreckage. Now the Ministry wants",
				"you to confess to the attack. You left with your ship instead.",
				"Two freighters in Picket Drift still carry the original flight logs.",
				"Recover both and broadcast the truth from High Court."]
			primary = "Accept   /   +160 scrap"
			second = "Title"
			art = 1
		"evidence":
			var i = a.run.briefing
			var file = Record.FILES[i]
			subtitle = file[0]+"     /     "+file[1]
			lines = [file[2],"A legendary part has been recovered from the bridge.",
				"Both records are intact. Take the north gate in Picket Drift." if a.run.record.unlocked(4) else "The second freighter still has a copy of the order."]
			if i==2:
				lines = [file[2],"Aboard Breakwater, the families of the missing hear their names.",
					"Patrol craft lower their weapons. The Lantern inquiry has begun.",
					"Your crew receives three spores and a legendary part."]
			art = 2 if i==2 else 1
			primary = "Keep exploring"
			second = "Port repairs"
		"pause":
			subtitle = "Return to the flight or leave for the title."
			lines = ["Parts, kills, evidence and lost crew are saved with your pilot.",
				"Continue from Breakwater with your waypoints and stargates charted."]
			primary = "Resume"
			second = "Save and exit"
			if not a.run.map.area:
				button(EXTRA,"Difficulty    /    "+a.g.Challenge.NAMES[a.g.difficulty]+"   [H]")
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
	if panel=="intro":
		caption(158,562,"FIRST STOP     /     BREAKWATER",20,AQUA)
		label(159,603,"Spend your advance on equipment or hire a wingmate. Open Waypoints when you’re ready to launch.",19,ICE)
		label(159,642,"Fly freely in Picket Drift. Investigate the gold stargate ahead or chart a course for a freighter.",19,SILVER)
	elif panel=="evidence":
		caption(158,562,"EXTRACTION",20,AQUA)
		label(159,603,"Stay and search for survivors, hidden stargates and cargo, or return to Breakwater.",19,ICE)
		label(159,642,"Docking repairs your ship and surviving crew. Use Waypoints to return.",19,SILVER)
	else:
		caption(158,562,"FREE FLIGHT",20,AQUA)
		label(159,603,"Stick to fly. A boards or inspects a gate. RB dashes and X clears fire. LS switches wing orders." if a.controller else "WASD or click to fly. Hold right-click to aim. Shift dashes and Q clears fire. C switches wing orders.",19,ICE)
		label(159,642,"Y swaps gear. View opens your map. LB recalls you to port if you avoid damage." if a.controller else "E interacts. I swaps gear. Tab opens your map. T recalls you to port if you avoid damage.",19,SILVER)
	if second!="":
		button(OTHER,second+("    [LB]" if a.controller else "    [T]"))
	button(GO,primary+("    [A]" if a.controller else "    [Enter]"),true)

func _draw():
	if not a or not a.gear:
		return
	nav()
	if panel=="gate":
		Briefing.draw(self)
	elif panel!="":
		chrome()
		match panel:
			"map": case_map()
			"jumps": waypoints()
			"stash": stash()
			"crew": contract()
			"shop","gamble": trade()
			_: message_page()
	if a.g.save_due>0 and a.g.toast.begins_with("Save failed"):
		middle(720,75,"Save failed   /   Check storage",18,RED,true)
