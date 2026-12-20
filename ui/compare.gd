extends "res://ui/canvas.gd"

# Each candidate points to an inventory address, including exact duplicates.
# The two loadouts share read-only item references until the range clones them.
const Gear = preload("res://gear.gd")
const Links = preload("res://world/reactions.gd")
const Bio = Gear.Bio
const Ports = Gear.Loadouts.MOUNTS
const OPEN = Rect2(59,596,155,36)
const BACK = Rect2(50,791,212,60)
const TRIAL = Rect2(803,791,256,60)
const FIT = Rect2(1073,791,317,60)
const UP = Rect2(529,43,52,46)
const DOWN = Rect2(860,43,52,46)
const PREV = Rect2(50,124,56,71)
const NEXT = Rect2(1334,124,56,71)
const MORE = Rect2(509,572,422,39)
const COUNT = 14
var game
var mount = 0
var selected = 0
var copies = []
var current = []
var proposed = []
var values = []
var changes = []
var page = 0
var clock = 0.0

func _ready():
	game = get_parent()

func _process(dt):
	if visible:
		if not game.options.values.reduced_motion:
			clock += dt
		queue_redraw()

func open():
	var gear = game.gear
	var address = game.selected
	var item = gear.at(address)
	var port = Ports.find(address) if gear.mounted(address) else Ports.find(gear.destination(item)) if item else 0
	game.held = -1
	game.confirm = false
	game.bulk = false
	game.toast_time = 0
	game.loadout.hide()
	game.sfx("equip")
	select_port(port,address)
	show()

func select_port(i,preferred=-1):
	var gear = game.gear
	mount = posmod(i,Ports.size())
	copies.clear()
	var slot = gear.mount_type(Ports[mount])
	for address in Gear.SUPPORT:
		if gear.mounted(address):
			continue
		var item = gear.at(address)
		if item and item.slot==slot:
			copies.append(address)
	choose(maxi(0,copies.find(preferred)))

func cycle(n):
	var previous = copies[selected] if copies else -1
	select_port(mount+n,previous)

func totals(parts):
	var result = game.gear.stats_for(parts)
	for i in 3:
		result.append(game.gear.power(parts[8+i]) if parts[8+i] else 0)
	return result

static func effects(parts):
	var result = []
	var family = preload("res://world/set_powers.gd").full(parts)
	if family>=0:
		result.append("Full charge    /    "+preload("res://world/set_powers.gd").NAMES[family])
	var tally = Bio.counts(parts)
	var chips = Gear.Loadouts.counts(parts)
	for k in 4:
		if chips[k]>=6:
			result.append("Special    /    "+Gear.Loadouts.SPECIALS[k])
		for tier in 2:
			var need = [2,4][tier] if k==3 else [3,5][tier]
			if tally[k]>=need:
				result.append("%s %d    /    %s"%[Bio.LINES[k],need,Bio.BONUSES[k][tier]])
		if chips[k]>=3:
			var stat = Gear.Loadouts.BOOST[k]
			result.append("%s 3    /    +%d%s %s"%[Gear.Loadouts.NAMES[k],Gear.Loadouts.EXTRA[k],Gear.UNITS[stat],Gear.STATS[stat].to_lower()])
	for k in [Bio.Strain.FERAL,Bio.Strain.TIDAL]:
		if Bio.Strain.count(parts,k)>=Bio.Strain.NEED:
			result.append(Bio.Strain.NAMES[k]+" 3    /    "+Bio.Strain.EFFECT[k])
	var sockets = Links.read(parts)
	for pair in Links.PAIRS.size():
		if Links.matches(sockets,pair):
			result.append("Weapon link    /    "+Links.NAMES[pair])
	return result

func choose(n):
	selected = posmod(n,copies.size()) if copies else 0
	current = game.gear.equipped+game.gear.supports
	proposed = current.duplicate()
	if copies:
		proposed[mount] = game.gear.at(copies[selected])
		game.field_loot.forget(proposed[mount])
	values = [totals(current),totals(proposed)]
	changes.clear()
	page = 0
	var a = effects(current)
	var b = effects(proposed)
	for change in a:
		if not change in b:
			changes.append([false,change])
	for change in b:
		if not change in a:
			changes.append([true,change])

func test_ship():
	if not copies or game.flying:
		return
	hide()
	game.drill.comparing = true
	game.drill.begin(game,0,0,game.gear.airframe,proposed)

func apply():
	if not copies:
		return
	var address = copies[selected]
	if not is_same(proposed[mount],game.gear.at(address)):
		select_port(mount)
		return
	game.bay = int(address>=Gear.RESERVE)
	game.swap(address,Ports[mount])
	hide()

func card(i):
	return Rect2(133+i*85,116,69,86)

func navigate(key):
	match key:
		KEY_X,KEY_ESCAPE: hide()
		KEY_ENTER,KEY_E,KEY_KP_ENTER: apply()
		KEY_UP: cycle(-1)
		KEY_DOWN: cycle(1)
		KEY_LEFT: choose(selected-1)
		KEY_RIGHT: choose(selected+1)
		KEY_TAB: page = (page+1)%maxi(1,ceili(changes.size()/5.0))
		KEY_R: test_ship()
		_: return
	if visible:
		game.sfx("tick")

func handle(event):
	if event is InputEventKey and event.pressed and not event.echo:
		navigate(event.keycode)
	if not (event is InputEventMouseButton and event.pressed):
		return
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		navigate(KEY_LEFT if event.button_index==MOUSE_BUTTON_WHEEL_UP else KEY_RIGHT)
	elif event.button_index==MOUSE_BUTTON_LEFT:
		var actions = {BACK:KEY_ESCAPE,TRIAL:KEY_R,FIT:KEY_E,UP:KEY_UP,DOWN:KEY_DOWN,
			PREV:KEY_LEFT,NEXT:KEY_RIGHT,MORE:KEY_TAB}
		for rect in actions:
			if rect.has_point(event.position):
				navigate(actions[rect])
				return
		var start = (selected/COUNT)*COUNT
		for i in mini(COUNT,copies.size()-start):
			if card(i).has_point(event.position):
				choose(i+start)
				game.sfx("tick")
				return

func shade(item):
	return Bio.Strain.color(item) if Bio.alien(item) else Color(Gear.COLORS[item.tier]) if item else DIM

func row_of_parts():
	var start = (selected/COUNT)*COUNT
	var count = mini(COUNT,copies.size()-start)
	var mouse = get_local_mouse_position()
	button(PREV,"‹",false,copies.size()<2)
	button(NEXT,"›",false,copies.size()<2)
	var focus = selected
	for i in count:
		var r = card(i)
		var item = game.gear.at(copies[i+start])
		var c = shade(item)
		var active = i+start==selected
		frame(r,Color(c,.25 if active else .12 if r.has_point(mouse) else .04),c if active else STEEL)
		icon(item,r.get_center()-Vector2(0,10),54)
		middle(r.get_center().x,195,"Lv. %d"%item.level,15,c,true)
		if item.has("chip"):
			Gear.Loadouts.icon(self,item.chip,r.position+Vector2(56,53),20)
		if active:
			box(r.position.x,r.end.y,69,4,c)
		if r.has_point(mouse):
			focus = i+start
	if count<1:
		middle(720,167,"No spare parts for this mount. Switch mounts or visit the Shipyard.",20,DIM)
	elif count<=9:
		var item = game.gear.at(copies[focus])
		right(1295,154,game.gear.title(item),20,shade(item),true)
		var guide = "D-pad left / right to select" if game.controls.pad else "Use Left, Right or the mouse wheel"
		right(1295,183,guide,16,DIM)

func description(item):
	var notes = []
	var hint = Bio.describe(item)
	if not hint:
		hint = Gear.RECIPES[[0,6,0,0,0,0,0,0,9,12][item.slot]+item.model][3]
	if item.has("razor"):
		notes.append([Bio.Razor.HINT,Bio.Razor.COLOR])
	notes.append([hint,ICE])
	if item.slot in [0,1]:
		notes.append([Gear.pattern(item),SILVER])
	if item.tier==3:
		notes.append([Gear.PERKS[item.slot],Color(Gear.COLORS[3])])
	if item.has("vault"):
		notes.append([Bio.EFFECT[item.slot],Bio.BIO])
	if item.has("affix"):
		notes.append([Gear.Affix.label(item),Gear.Affix.COLORS[item.affix]])
	if item.has("signature"):
		notes.append([Gear.Signature.EFFECTS[item.signature],Gear.Signature.TINT[item.signature]])
	if item.has("relic"):
		for rule in Gear.Relics.RULES[item.relic]:
			notes.append([rule,Gear.Relics.HUE])
	if item.has("mastery"):
		notes.append([Gear.Mastery.DESCRIPTION[item.slot][item.mastery],Gear.Mastery.TINT[item.mastery]])
	return notes

func modifiers(item):
	var labels = ["DMG","Missiles","Crit","Rate","Shield","Hull","Speed","Range","Wing","Aft"]
	var lines = []
	var bonus = game.gear.bonuses(item)
	for i in [item.slot]+range(8):
		if bonus[i]>0:
			lines.append("+%d%s %s"%[bonus[i],Gear.UNITS[i],labels[i]])
			bonus[i] = 0
	return "     ".join(lines)

func section(x,side,parts,title):
	var item = parts[mount]
	var color = shade(item)
	var center = Vector2(x+218,408)
	var id = game.gear.airframe
	var k = .74*Gear.Hull.SPAN[id]
	var w = Vector2.ONE*336*k
	frame(Rect2(x,227,436,539),PANEL,LINE if side==0 else Color(color,.65))
	caption(x+22,259,title,18,ICE if not side else AQUA)
	if side==1 and copies:
		var addr = copies[selected]
		var place = "CARGO" if addr<Gear.RESERVE else "RESERVE"
		right(x+413,259,"%s   %02d"%[place,addr%Gear.RESERVE+1],16,SILVER,true)
	elif side==0:
		right(x+413,259,Gear.Hull.NAMES[id],16,Gear.Hull.COLORS[id],true)
	for i in 10:
		line(x+35+i*41,280,x+35+i*41,538,Color("14263a"))
	for i in 7:
		line(x+20,286+i*41,x+416,286+i*41,Color("14263a"))
	draw_texture_rect(game.glow,Rect2(center-Vector2(205,150),Vector2(410,300)),false,Color(color,.17))
	ring(center.x,center.y,116,Color(color,.2))
	draw_texture_rect(Textures.fetch(Gear.Hull.LIVERY[id]),Rect2(center-w*.5,w),false,Hardware.skin(parts))
	Hardware.paint(self,parts,id,center,k,0,false,mount,clock,true)
	Hardware.core(self,game.gear.core,id,center,k,0)
	line(x+22,547,x+414,547,LINE)
	if not item:
		label(x+23,601,"Empty mount",24,SILVER,true)
		return
	icon(item,Vector2(x+53,587),66)
	label(x+97,581,game.gear.title(item),24,color,true)
	var family = Bio.family(item)
	var attr = Bio.LINES[family] if family>=0 else Gear.RARITY[item.tier]
	if item.has("strain"):
		attr = Bio.Strain.NAMES[item.strain]
	if item.has("mastery"):
		attr += "    /    "+Gear.Mastery.name(item)
	if item.has("chip"):
		var chip = item.chip
		Gear.Loadouts.icon(self,chip,Vector2(x+392,594),34)
		right(x+410,625,Gear.Loadouts.NAMES[chip],14,Gear.Loadouts.COLOR[chip],true)
	label(x+97,607,"Lv. %d    /    %s"%[item.level,attr],16,SILVER)
	label(x+23,637,modifiers(item),15,color,true)
	var y = 663
	for pair in description(item):
		var size = 16
		while size>12 and font.get_string_size(pair[0],HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>392:
			size -= 1
		label(x+23,y,pair[0],size,pair[1])
		y += 18

func draw_changes():
	caption(515,259,"SHIP TOTALS",20,SILVER)
	right(742,259,"Fitted",15,SILVER,true)
	right(833,259,"New",15,AQUA,true)
	right(924,259,"Change",15,SILVER,true)
	for i in 11:
		var y = 292+i*26
		var name_text = Gear.STATS[i] if i<8 else Gear.SUPPORT_LABELS[i-8]
		var unit = Gear.UNITS[i] if i<8 else ""
		var delta = values[1][i]-values[0][i]
		var c = GREEN if delta>0 else RED if delta<0 else STEEL
		if delta:
			box(509,y-20,422,25,Color(c,.085))
		label(516,y,name_text,16,ICE if delta else DIM)
		right(742,y,str(values[0][i])+unit,17,SILVER)
		right(833,y,str(values[1][i])+unit,17,ICE,true)
		right(924,y,("%+d"%delta)+unit if delta else "–",17,c,true)
	line(510,569,930,569,LINE)
	caption(516,599,"SET, CHIP AND LINK CHANGES",19,SILVER)
	if changes.is_empty():
		label(516,636,"No set, chip or link bonuses change.",16,DIM)
		return
	if changes.size()>5:
		var shortcut = "Y" if game.controls.pad else "Tab"
		right(924,599,"%d / %d   [%s]"%[page+1,ceili(changes.size()/5.0),shortcut],16,AQUA,true)
	for i in mini(5,changes.size()-page*5):
		var entry = changes[i+page*5]
		var c = GREEN if entry[0] else RED
		var y = 631+i*27
		label(516,y,"GAIN" if entry[0] else "LOSE",14,c,true)
		label(575,y,entry[1],16,ICE)

func _draw():
	box(0,0,1440,900,INK)
	var pad = game.controls.pad
	caption(50,40,"OUTFITTING    /    "+Gear.Hull.NAMES[game.gear.airframe].to_upper(),18,ORANGE)
	label(50,83,"Compare gear",36,ICE,true)
	button(UP,"")
	draw_polyline(PackedVector2Array([Vector2(545,71),Vector2(555,61),Vector2(565,71)]),ICE,3,true)
	button(DOWN,"")
	draw_polyline(PackedVector2Array([Vector2(876,61),Vector2(886,71),Vector2(896,61)]),ICE,3,true)
	middle(721,74,game.yard.mount_title(mount),24,ICE,true)
	right(1390,53,"%d / %d  stored"%[selected+1 if copies else 0,copies.size()],19,AQUA,true)
	right(1390,80,"Up / Down   Change mount",16,SILVER)
	row_of_parts()
	section(50,0,current,"FITTED")
	section(954,1,proposed,"PROPOSED" if copies else "NO ALTERNATIVE")
	draw_changes()
	button(BACK,"Back    [B]" if pad else "Back    [Esc]")
	button(TRIAL,"Range    [X]" if pad else "Firing range    [R]",false,not copies or game.flying)
	button(FIT,"Equip    [A]" if pad else "Equip    [E]",not copies.is_empty(),copies.is_empty())
	var tip = "Resume from outfitting. The range opens between flights." if game.flying else "Try both ships in the range. Your gear stays in storage."
	if not copies:
		tip = "Build new models and test them in the Shipyard."
	label(291,828,tip,16,SILVER)
