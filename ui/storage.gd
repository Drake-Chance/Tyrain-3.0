extends "res://ui/canvas.gd"

const Gear = preload("res://gear.gd")
const MOUNT = Rect2(74,153,296,50)
const RECOVER = Rect2(1113,280,219,46)
const RARITY = Rect2(383,153,296,50)
const GROUP = Rect2(756,651,265,55)
const MARK = Rect2(1035,651,331,55)
const BACK = Rect2(74,792,228,54)
const OPEN = Rect2(316,792,220,54)
const CLEAR = Rect2(550,792,198,54)
const ACTION = Rect2(1043,784,323,68)
const GRID = Vector2(96,219)
const STEP = 70
var orders = preload("res://ui/orders.gd").new()
var game
var mount = -1
var tier = -1
var display = []
var marked = {}
var focus = 0
var confirm = false
var status = ""

func _ready():
	game = get_parent()

func open():
	if game.away_from_port():
		game.message("Manage storage at Breakwater")
		return
	orders.active = false
	mount = -1
	tier = -1
	marked.clear()
	game.bulk = false
	game.confirm = false
	game.held = -1
	game.toast_time = 0
	game.workshop.hide()
	refresh(game.selected)
	show()
	game.sfx("equip")

func compare(a,b):
	var x = game.gear.at(a)
	var y = game.gear.at(b)
	if x.slot!=y.slot:
		return x.slot<y.slot
	if x.model!=y.model:
		return x.model<y.model
	if x.tier!=y.tier:
		return x.tier>y.tier
	if x.level!=y.level:
		return x.level>y.level
	if x.base!=y.base:
		return x.base>y.base
	return a<b

func refresh(preferred=-1):
	display.clear()
	confirm = false
	status = ""
	for page in 2:
		for i in Gear.CAPACITY:
			var index = page*Gear.RESERVE+i
			var item = game.gear.at(index)
			if item and (mount<0 or item.slot==mount) and (tier<0 or item.tier==tier):
				display.append(index)
	display.sort_custom(compare)
	focus = maxi(0,display.find(preferred))
	queue_redraw()

func _process(_dt):
	if visible:
		queue_redraw()

func cell(i):
	return Rect2(GRID+Vector2(i%8,floori(i/8.0))*STEP,Vector2.ONE*(STEP-2))

func choose(i):
	if display.is_empty():
		return
	focus = posmod(i,display.size())
	confirm = false
	status = ""
	game.sfx("tick")

func protected_reason(item):
	if game.gear.protected_item(item):
		return "Pinned"
	if game.gear.builds.holds(item):
		return "Saved loadout"
	if item.has("chip"):
		return "Chip fitted"
	if item.tier==3:
		return "Legendary"
	return ""

func flip():
	if display.is_empty():
		return
	var index = display[focus]
	var item = game.gear.at(index)
	confirm = false
	if marked.has(index):
		marked.erase(index)
	elif protected_reason(item)=="":
		marked[index] = item
	else:
		game.sfx("alarm")
		return
	status = ""
	game.sfx("tick")

func group():
	confirm = false
	var before = marked.size()
	for index in display:
		var item = game.gear.at(index)
		if item.tier<2 and item.level==1 and protected_reason(item)=="":
			marked[index] = item
	status = "Added %d level 1 common and rare parts."%(marked.size()-before)
	game.sfx("tick")

func total():
	var amount = 0
	for part in marked.values():
		amount += game.gear.price(part)
	return amount

func action():
	if marked.is_empty():
		return
	if not confirm:
		confirm = true
		status = "Confirm all marked items, including other filters."
		game.sfx("tick")
		return
	# Validate the entire selection before removing anything. Deliver queued
	# rewards after the whole batch so a new item cannot inherit a mark.
	var sum = total()
	var count = marked.size()
	for index in marked:
		if not is_same(game.gear.at(index),marked[index]) or protected_reason(marked[index])!="":
			marked.clear()
			refresh()
			status = "The selection changed. No parts salvaged."
			return
	for index in marked:
		game.gear.put(index,null)
	marked.clear()
	game.gear.scrap += sum
	game.gear.deliver_rewards()
	game.choose_bay(game.bay)
	game.update_gear()
	refresh()
	status = "Salvaged %d parts    /    +%d scrap"%[count,sum]

func leave(inspect=false):
	if confirm:
		confirm = false
		status = ""
		return
	if inspect and not display.is_empty():
		game.selected = display[focus]
		game.bay = int(game.selected>=Gear.RESERVE)
	marked.clear()
	hide()
	if game.trip.state==game.trip.State.STORAGE:
		game.trip.close_storage(inspect and not display.is_empty())
		return
	game.sfx("equip")

func change_filter(hand,delta):
	if hand==0:
		mount = posmod(mount+delta+1,11)-1
	else:
		tier = posmod(tier+delta+1,5)-1
	refresh()
	game.sfx("tick")

func clear_marks():
	marked.clear()
	confirm = false
	status = ""
	game.sfx("tick")

func recover():
	if display.is_empty() or confirm:
		return
	var index = display[focus]
	var gear = game.gear
	var part = gear.at(index)
	if not part or not part.has("chip") or gear.builds.holds(part) or gear.protected_item(part):
		return
	var chip = part.chip
	if gear.builds.install(gear,index,-1):
		game.update_gear()
		status = gear.builds.NAMES[chip]+" returned to stock."
		game.sfx("equip")

func handle(event):
	if orders.active:
		orders.handle(self,event)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE,KEY_R:
				leave()
			KEY_L:
				orders.open(self)
			KEY_U:
				recover()
			KEY_E:
				leave(true)
			KEY_DELETE:
				action()
			KEY_TAB:
				change_filter(0,-1 if event.shift_pressed else 1)
			KEY_C:
				change_filter(1,-1 if event.shift_pressed else 1)
			KEY_G:
				group()
			KEY_X:
				clear_marks()
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:
				flip()
			KEY_LEFT,KEY_A:
				choose(focus-1)
			KEY_RIGHT,KEY_D:
				choose(focus+1)
			KEY_UP,KEY_W:
				choose(focus-8)
			KEY_DOWN,KEY_S:
				choose(focus+8)
	elif event is InputEventMouseButton and event.pressed:
		var p = event.position
		var secondary = event.button_index==MOUSE_BUTTON_RIGHT
		if event.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			return
		if MOUNT.has_point(p) or RARITY.has_point(p):
			change_filter(int(RARITY.has_point(p)),-1 if secondary else 1)
			return
		for i in display.size():
			if cell(i).has_point(p):
				choose(i)
				if secondary or event.double_click:
					flip()
				return
		if secondary:
			return
		if orders.ENTRY.has_point(p):
			orders.open(self)
		elif BACK.has_point(p):
			leave()
		elif RECOVER.has_point(p):
			recover()
		elif OPEN.has_point(p):
			leave(true)
		elif MARK.has_point(p):
			flip()
		elif GROUP.has_point(p):
			group()
		elif ACTION.has_point(p):
			action()
		elif CLEAR.has_point(p):
			clear_marks()

func _draw():
	var gear = game.gear
	var pad = game.controls.pad
	if orders.active:
		orders.draw(self)
		return
	var pointer = get_local_mouse_position()
	draw_texture_rect(Textures.fetch(game.SKY),Rect2(0,0,1440,900),false,Color(.31,.44,.62))
	box(0,0,1440,900,Color("020b19ae"))
	caption(74,52,"OUTFITTING    /    CARGO AND RESERVE",18,ORANGE)
	label(73,110,"Manage storage",44,ICE,true)
	right(1366,77,"%d   SCRAP"%gear.scrap,23,ORANGE,true)
	right(1366,110,"%d / 64 stored     •     %d awaiting delivery"%[64-gear.cargo.count(null)-gear.reserve.count(null),gear.pending_rewards.size()],17,SILVER)
	button(orders.ENTRY,"Loot rules"+("    [LS]" if pad else "    [L]"),gear.priority_slot>=0 or gear.auto_salvage>0)
	button(MOUNT,("All mounts" if mount<0 else gear.SLOTS[mount])+("    [LB]" if pad else "    [Tab]"))
	button(RARITY,("All rarities" if tier<0 else gear.RARITY[tier])+("    [RB]" if pad else "    [C]"))
	for i in 64:
		var r = cell(i)
		var active = i==focus and i<display.size()
		var p = r.get_center()
		if i>=display.size():
			frame(r,Color("081424b8"))
			continue
		var index = display[i]
		var item = gear.at(index)
		var flagged = marked.has(index)
		var tint = Color(gear.COLORS[item.tier])
		frame(r,Color("44232b") if flagged else Color("203a55") if r.has_point(pointer) or active else PANEL,tint if not flagged else RED)
		icon(item,p,56)
		box(p.x-34,p.y-34,18,17,INK)
		middle(p.x-25,p.y-20,"R" if index>=Gear.RESERVE else "C",12,DIM,true)
		box(p.x+14,p.y-34,21,17,INK)
		middle(p.x+24,p.y-20,item.level,12,tint,true)
		if protected_reason(item)!="":
			box(p.x-34,p.y+15,19,19,INK)
			draw_arc(p+Vector2(-25,22),4,PI,TAU,8,AQUA,1.7,true)
			box(p.x-30,p.y+22,10,8,AQUA)
		if flagged:
			box(p.x+10,p.y+10,23,23,RED)
			middle(p.x+23,p.y+30,"×",22,INK,true)
		if active:
			draw_rect(r.grow(-2),ICE,false,3)
	frame(Rect2(756,153,610,472),PANEL,STEEL)
	if display.is_empty():
		middle(1061,386,"No parts match these filters",22,SILVER,true)
	else:
		show_item(gear,display[focus])
	var can_mark = not display.is_empty() and protected_reason(gear.at(display[focus]))==""
	var remove = not display.is_empty() and marked.has(display[focus])
	button(GROUP,"Mark level 1"+("    [Y]" if pad else "    [G]"))
	button(MARK,("Unmark" if remove else "Mark for salvage")+("    [A]" if pad else "    [Enter]"),false,not can_mark)
	label(758,735,"Mark level 1 selects visible common and rare parts of that level.",16,SILVER)
	label(758,759,"Legendary, pinned, socketed and saved parts stay protected.",16,SILVER)
	button(BACK,("Cancel" if confirm else "‹    Outfitting")+("    [B]" if pad else "    [Esc]"))
	button(OPEN,"Inspect"+("    [X]" if pad else "    [E]"),false,display.is_empty() or confirm)
	button(CLEAR,"Clear marks"+("    [LT]" if pad else "    [X]"),false,marked.is_empty())
	right(1018,826,"%d marked    /    +%d scrap"%[marked.size(),total()],17,ORANGE,true)
	button(ACTION,("Confirm salvage" if confirm else "Salvage marked")+("    [Start]" if pad else "    [Del]"),true,marked.is_empty())
	middle(1061,605,status if status!="" else ("Select a part with the D-pad." if pad else "Right-click a part to toggle its mark."),16,ORANGE if confirm else SILVER)

func show_item(gear,index):
	var item = gear.at(index)
	var tint = Color(gear.COLORS[item.tier])
	var why = protected_reason(item)
	caption(786,194,("RESERVE" if index>=Gear.RESERVE else "CARGO")+"    /    "+gear.SLOTS[item.slot].to_upper(),19,SILVER)
	right(1331,194,"LEVEL %d"%item.level,16,tint,true)
	icon(item,Vector2(856,294),139)
	label(956,266,gear.title(item),30,tint,true)
	label(957,301,"Relic" if item.has("relic") else gear.RARITY[item.tier],18,ICE)
	label(957,337,why+"   /   Protected" if why!="" else "Salvage for %d scrap"%gear.price(item),17,AQUA if why!="" else ORANGE,true)
	if item.has("chip"):
		gear.builds.icon(self,item.chip,Vector2(904,341),52)
		if why=="Chip fitted":
			button(RECOVER,"Recover chip  [RS]" if game.controls.pad else "Recover chip   [U]",false,confirm)
	line(787,381,1334,381,STEEL)
	var values = gear.bonuses(item)
	var row = 0
	for i in [item.slot]+range(8):
		if values[i]>0:
			label(789,421+row*33,gear.STATS[i],19,ICE)
			right(1330,421+row*33,"+%d%s"%[values[i],gear.UNITS[i]],19,tint,true)
			values[i] = 0
			row += 1
	if item.has("affix"):
		label(788,532,Gear.Affix.label(item),17,Gear.Affix.COLORS[item.affix],true)
	elif item.tier==3:
		label(788,532,gear.PERKS[item.slot],17,ORANGE,true)
	if Gear.Foundry.fitted(item):
		label(788,560,Gear.Foundry.detail(gear,item),17,Gear.Foundry.VOLT,true)
	elif item.has("signature"):
		label(788,560,Gear.Signature.EFFECTS[item.signature],17,Gear.Signature.TINT[item.signature],true)
	elif Gear.Bio.alien(item):
		label(788,560,Gear.Bio.describe(item),17,Gear.Bio.BIO,true)
	elif item.has("relic"):
		label(788,560,Gear.Relics.HOOKS[item.relic]+"   /   "+Gear.Relics.detail(item.relic,gear.rank(item)),17,Gear.Relics.HUE,true)
