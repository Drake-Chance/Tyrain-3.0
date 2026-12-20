extends "res://ui/canvas.gd"

const Gear = preload("res://gear.gd")
const Bio = Gear.Bio
const TestFire = preload("res://ui/test_fire.gd")
var preview
const PORTS = Gear.Loadouts.MOUNTS
const CENTER = Vector2(671,384)
const ENTRY = Rect2(275,449,148,43)
const BACK = Rect2(54,789,245,61)
const SET = Rect2(326,789,302,61)
const FLY = Rect2(648,789,286,61)
const APPLY = Rect2(958,789,429,61)
const BROWSE = Rect2(981,436,190,36)
const PREVIOUS = Rect2(985,219,41,62)
const NEXT = Rect2(1320,219,41,62)
const PER_PAGE = 5
const SPORES = 4
const PRICE = 180
const CULTURE = 240
var growth = preload("res://ui/strain_menu.gd").new()
var inspection = preload("res://ui/inspection.gd").new()
var game
var mount = 0
var slot = 0
var mode = 0
var full = false
var demo = 3
var choices = []
var sources = []
var owned = false
var spares = []
var counts = []
var candidate = []
var armed = false
var notice = ""
var clock = 0.0

func _ready():
	game = get_parent()
	visibility_changed.connect(end_fire)

func can_fire():
	return mount<2 and not inspection.room and not growth.active

func end_fire():
	if preview:
		preview.hide()

func toggle_fire():
	if not can_fire():
		return
	if preview and preview.visible:
		end_fire()
		return
	if not preview:
		preview = TestFire.new()
		add_child(preview)
	armed = false
	notice = ""
	preview.start(self)

func _process(dt):
	if visible:
		if preview and preview.visible:
			if can_fire() and not game.controls.guide:
				preview.animate(dt)
			else:
				end_fire()
		if inspection.room:
			inspection.step(self,dt)
		if not game.options.values.reduced_motion:
			clock += dt
		queue_redraw()

func open():
	game.held = -1
	game.confirm = false
	game.bulk = false
	game.toast_time = 0.0
	game.loadout.hide()
	full = false
	owned = false
	var index = game.selected
	var item = game.gear.at(index)
	if item and not game.gear.mounted(index):
		select_port(PORTS.find(game.fitting_port(item)))
		show_design(index)
	else:
		select_port(maxi(0,PORTS.find(index)))
	show()
	game.sfx("equip")

func show_design(index):
	var item = game.gear.at(index)
	mode = choices.size()-1 if Bio.alien(item) else item.model
	choices[mode] = item
	sources[mode] = index
	rebuild()

# An unowned blueprint has a fixed roll. Browsing it consumes no RNG.
static func blueprint(kind,model):
	var living = model==Gear.NAMES[kind].size()
	var quality = 3 if living else 1
	var mods = {}
	for j in 2 if living else 1:
		var index = (kind+2+j*3)%8
		mods[str(index)] = maxi(1,roundi(.25*Gear.POWER[index]))
	var item = {"slot":kind,"model":Bio.MODELS[kind] if living else model,"tier":quality,
		"base":roundi(Gear.POWER[kind]*(1+.16*quality)),"level":1,"xp":0,"mods":mods}
	if living:
		item.living = true
		item.locked = true
	return item

func select_port(i):
	mount = posmod(i,PORTS.size())
	var gear = game.gear
	slot = gear.mount_type(PORTS[mount])
	choices.clear()
	sources.clear()
	counts.clear()
	for address in PORTS:
		counts.append(gear.alternatives(address).size())
	spares = gear.alternatives(PORTS[mount])
	# Keep exact addresses. Different copies of the same blueprint may
	# have different chips, levels, pins, traits or living strains.
	if full or spares.is_empty():
		owned = false
	if owned:
		sources = spares.duplicate()
		if gear.at(PORTS[mount]):
			sources.push_front(PORTS[mount])
		for address in sources:
			choices.append(gear.at(address))
		mode = 0
		rebuild()
		return
	for n in Gear.NAMES[slot].size()+1:
		choices.append(blueprint(slot,n))
		sources.append(-1)
	# For each alternative prefer the most powerful stored copy. An explicitly
	# selected item from outfitting overrides this choice on entry.
	for address in Gear.END:
		var part = gear.at(address)
		if not part or part.slot!=slot or gear.mounted(address):
			continue
		var index = choices.size()-1 if Bio.alien(part) else part.model
		if sources[index]<0 or gear.power(part)>gear.power(choices[index]):
			choices[index] = part
			sources[index] = address
	var current = gear.at(PORTS[mount])
	mode = 0
	if current:
		mode = choices.size()-1 if Bio.alien(current) else current.model
		choices[mode] = current
		sources[mode] = PORTS[mount]
	rebuild()

func toggle_owned():
	if full or spares.is_empty():
		return
	var id = sources[mode]
	owned = not owned
	select_port(mount)
	if owned:
		var target = id if id in spares else spares.front()
		change(sources.find(target))
	else:
		if id in spares:
			show_design(id)
		game.sfx("tick")

func paged():
	return owned and choices.size()>7

func page_start():
	return mode/PER_PAGE*PER_PAGE if paged() else 0

func visible_choices():
	var start = page_start()
	return range(start,mini(start+PER_PAGE,choices.size())) if paged() else range(choices.size())

func turn_page(direction):
	var pages = ceili(float(choices.size())/PER_PAGE)
	var page = posmod(mode/PER_PAGE+direction,pages)
	change(page*PER_PAGE)

func rebuild():
	candidate = game.gear.equipped+game.gear.supports
	if full:
		for n in candidate.size():
			var kind = game.gear.mount_type(PORTS[n])
			candidate[n] = blueprint(kind,Gear.NAMES[kind].size() if demo==3 else demo)
			candidate[n].level = game.Sets.LEVEL
		mode = choices.size()-1 if demo==3 else demo
	else:
		candidate[mount] = choices[mode]
	notice = ""
	armed = false
	end_fire()
	inspection.update_parts(self)

func change(n):
	var firing = preview and preview.visible
	full = false
	mode = posmod(n,choices.size())
	rebuild()
	if firing:
		toggle_fire()
	else:
		game.sfx("tick")

func experiment():
	set_trial(-1 if full else 3)

func set_trial(n):
	full = n>=0
	if full:
		demo = n
	select_port(mount)
	game.sfx("tick")

func trial():
	if game.flying:
		notice = "Finish this mission before testing."
		game.sfx("alarm")
		return
	armed = false
	if inspection.room:
		inspection.toggle(self)
	hide()
	game.drill.begin(game,0,0,game.gear.airframe,candidate)

func accept():
	end_fire()
	if full:
		experiment()
		return
	var gear = game.gear
	var from = sources[mode]
	var dest = PORTS[mount]
	if from==dest:
		return
	var part = candidate[mount]
	var living = Bio.alien(part)
	var cost = CULTURE if living else PRICE
	if from<0:
		if game.flying:
			notice = "Dock before building parts."
		elif living and gear.spores<SPORES:
			notice = "Need %d more spores from mission victories."%(SPORES-gear.spores)
		elif gear.scrap<cost:
			notice = "Need %d more scrap."%(cost-gear.scrap)
		elif gear.at(dest) and gear.free_slot()<0:
			notice = "Free a cargo slot for the old part."
		elif not armed:
			armed = true
			notice = "The previous part will return to storage." if gear.at(dest) else "Fits directly onto this empty mount."
			game.sfx("tick")
			return
		else:
			if gear.at(dest):
				gear.put(gear.free_slot(),gear.at(dest))
			gear.put(dest,part.duplicate(true))
			gear.scrap -= cost
			if living:
				gear.spores -= SPORES
			fitted()
			return
		game.sfx("alarm")
	elif is_same(part,gear.at(from)) and gear.move_item(from,dest):
		fitted()

func fitted():
	game.picker.select(game,PORTS[mount])
	game.update_gear()
	select_port(mount)
	notice = game.gear.title(candidate[mount])+" fitted."
	game.sfx("up")

func leave():
	if armed:
		rebuild()
	else:
		hide()
	game.sfx("tick")

func tile(i):
	return Rect2(54,147+i*55,278,51)

func option(i):
	if paged():
		return Rect2(1038+i%PER_PAGE*55,219,51,62)
	return Rect2(986+i*55,219,51,62)

func availability(index):
	var address = sources[index]
	if address==PORTS[mount]:
		return "Fitted"
	if address>=0:
		return "Cargo" if address<Gear.RESERVE else "Reserve"
	return "Grow" if Bio.alien(choices[index]) else "Build"

func storage_label(address):
	if address==PORTS[mount]:
		return "Fitted"
	return "R%02d"%(address-Gear.RESERVE+1) if address>=Gear.RESERVE else "C%02d"%(address+1)

func handle(event):
	if growth.active:
		growth.handle(self,event)
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_I:
		end_fire()
		inspection.toggle(self)
		return
	if inspection.room and inspection.handle(self,event):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE,KEY_O:
				if preview and preview.visible:
					end_fire()
				else:
					leave()
			KEY_SPACE: toggle_fire()
			KEY_C: toggle_owned()
			KEY_LEFT,KEY_A: change(mode-1)
			KEY_RIGHT,KEY_D: change(mode+1)
			KEY_UP,KEY_W: select_port(mount-1)
			KEY_DOWN,KEY_S: select_port(mount+1)
			KEY_ENTER,KEY_KP_ENTER,KEY_E: accept()
			KEY_TAB: experiment()
			KEY_1,KEY_2,KEY_3,KEY_4: set_trial(event.keycode-KEY_1)
			KEY_PAGEUP: set_trial((demo+1)%4 if full else 0)
			KEY_R: trial()
			KEY_G: growth.open(self)
	if not (event is InputEventMouseButton and event.pressed):
		return
	if event.button_index==MOUSE_BUTTON_WHEEL_DOWN:
		change(mode+1)
	elif event.button_index==MOUSE_BUTTON_WHEEL_UP:
		change(mode-1)
	elif event.button_index==MOUSE_BUTTON_LEFT:
		var p = event.position
		if can_fire() and TestFire.BUTTON.has_point(p):
			toggle_fire()
			return
		if preview and preview.visible and TestFire.PANEL_AREA.has_point(p):
			end_fire()
			return
		if not full and BROWSE.has_point(p):
			toggle_owned()
			return
		if paged() and (PREVIOUS.has_point(p) or NEXT.has_point(p)):
			turn_page(-1 if PREVIOUS.has_point(p) else 1)
			return
		if growth.ENTRY.has_point(p) and Bio.alien(candidate[mount]):
			growth.open(self)
			return
		if inspection.INSPECT.has_point(p):
			end_fire()
			inspection.toggle(self)
			return
		for i in 4:
			if not inspection.room and set_card(i).has_point(p):
				set_trial(i)
				return
		for i in visible_choices():
			if option(i).has_point(p):
				change(i)
				return
		for i in PORTS.size():
			if tile(i).has_point(p):
				select_port(i)
				game.sfx("tick")
				return
		if BACK.has_point(p):
			leave()
		elif APPLY.has_point(p):
			accept()
		elif SET.has_point(p):
			experiment()
		elif FLY.has_point(p):
			trial()
		elif Rect2(340,144,620,470).has_point(p):
			var distance = 48.0
			var index = -1
			for n in PORTS.size():
				for side in [-1,1] if Hardware.paired(n) else [1]:
					var point = CENTER+Hardware.port(game.gear.airframe,n,side)*zoom()
					var d = p.distance_to(point)
					if d<distance:
						index = n
						distance = d
			if index>=0:
				select_port(index)
				game.sfx("tick")

func zoom():
	return 1.17*Gear.Hull.SPAN[game.gear.airframe]

func mount_title(i):
	return Gear.SLOTS[i] if i<8 else Gear.SUPPORT_LABELS[i-8]

func paint_ship():
	var id = game.gear.airframe
	var tint = Bio.Strain.color(candidate[mount]) if Bio.alien(candidate[mount]) else Gear.Hull.COLORS[id]
	for i in 15:
		line(369+41*i,151,369+41*i,618,Color("112035"))
	for i in 12:
		line(353,158+41*i,949,158+41*i,Color("112035"))
	draw_texture_rect(game.glow,Rect2(CENTER-Vector2(308,280),Vector2(616,560)),false,Color(tint,.19))
	for radius in [117,183,219]:
		ring(CENTER.x,CENTER.y,radius,Color(tint,.26))
	for i in 80:
		var u = Vector2.from_angle(i*TAU/80)
		draw_line(CENTER+u*(210 if i%5==0 else 215),CENTER+u*219,Color(tint,.55),1.4,true)
	var w = Vector2.ONE*336*zoom()
	draw_texture_rect(Textures.fetch(Gear.Hull.LIVERY[id]),Rect2(CENTER-w*.5,w),false,Hardware.skin(candidate))
	Hardware.paint(self,candidate,id,CENTER,zoom(),0,false,mount,clock,true)
	Hardware.core(self,game.gear.core,id,CENTER,zoom(),0)

static func set_card(i):
	return Rect2(352+151*i,636,145,110)

func draw_sets():
	var tally = Bio.counts(candidate)
	var ready = game.Sets.tally(candidate)
	for i in 4:
		var x = 352+151*i
		var levels = [2,4] if i==3 else [3,5]
		var shade = Bio.COLORS[i]
		var card = set_card(i)
		var active = ready[i]>=game.Sets.NEED
		frame(card,Color(shade,.15) if active else Color("0d1b2c"),ICE if card.has_point(get_local_mouse_position()) else shade if tally[i]>=levels[0] else LINE)
		label(x+8,658,("%d   "%(i+1) if not game.controls.pad else "")+Bio.LINES[i],17,shade,true)
		right(x+133,658,tally[i],16,ICE,true)
		for n in 2:
			var y = 678+n*23
			var ink = GREEN if tally[i]>=levels[n] else DIM
			var effect = Bio.BONUSES[i][n] if i!=3 else ["Brood swarm","Heal 12 on swarm"][n]
			label(x+10,y,"%d  %s"%[levels[n],effect],13,ink)
			meter(x+10,y+4,122,float(tally[i])/levels[n],shade,2)
		label(x+10,731,game.Sets.NAMES[i],14,shade if active else SILVER,true)
		right(x+132,731,"%d/6"%mini(ready[i],6),14,GREEN if active else DIM,true)

func details():
	var gear = game.gear
	var part = candidate[mount]
	var living = Bio.alien(part)
	var c = Bio.Strain.color(part) if living else Color(Gear.COLORS[part.tier])
	var source = sources[mode]
	var fitted_here = source==PORTS[mount]
	var tag = "SIMULATION" if full else "FITTED" if fitted_here else "STORED" if source>=0 else "BLUEPRINT"
	frame(Rect2(961,147,426,599),PANEL,STEEL)
	caption(986,189,mount_title(mount).to_upper(),22,SILVER)
	if living:
		button(growth.ENTRY,"Strains    [LS]" if game.controls.pad else "Strains    [G]",true)
	else:
		right(1360,188,tag,15,c,true)
	if paged():
		button(PREVIOUS,"‹")
		button(NEXT,"›")
	for n in visible_choices():
		var r = option(n)
		var tone = GREEN if sources[n]==PORTS[mount] else AQUA if sources[n]>=0 else DIM
		var over = r.has_point(get_local_mouse_position())
		frame(r,Color(tone,.21) if sources[n]>=0 else INK,tone if sources[n]>=0 else LINE)
		icon(choices[n],r.get_center()-Vector2(0,6 if owned else 0),42 if owned else 45)
		if owned:
			box(r.position.x+1,r.end.y-17,r.size.x-2,16,Color(INK,.92))
			middle(r.get_center().x,r.end.y-4,"Lv. %d"%choices[n].level,13,Color(Gear.COLORS[choices[n].tier]),true)
			if gear.protected_item(choices[n]):
				box(r.position.x+1,r.position.y+1,16,16,INK)
				label(r.position.x+4,r.position.y+14,"P",13,ORANGE,true)
			if choices[n].has("chip"):
				gear.builds.icon(self,choices[n].chip,r.position+Vector2(39,12),23)
			if gear.builds.holds(choices[n]):
				box(r.position.x+1,r.position.y+28,16,16,INK)
				label(r.position.x+4,r.position.y+41,"S",13,AQUA,true)
		if n==mode or over:
			draw_rect(r.grow(.5),ICE if over else ORANGE,false,2)
		if n==mode:
			var x = r.get_center().x
			poly([x-7,208,x+7,208,x,215],ORANGE)
		middle(r.get_center().x,296,storage_label(sources[n]) if owned else availability(n),13 if owned else 12,tone,true)
	label(987,327,gear.title(part),27,c,true)
	right(1360,327,"Lv. %d"%part.level,17,ICE,true)
	var family = Bio.family(part)
	var subtitle = "Living relic" if living and part.has("relic") else "Living tech" if living else Gear.RARITY[part.tier]
	if living:
		subtitle = ("Crowned" if part.has("crown") else tag.capitalize())+"    /    "+Bio.Strain.NAMES[Bio.Strain.id(part)]
	if part.has("mastery"):
		subtitle += "    /    "+Gear.Mastery.name(part)
	elif part.has("signature"):
		subtitle += "     /     Overrun"
	elif family>=0:
		subtitle += "     /     "+Bio.LINES[family]
	label(987,355,subtitle,17,c)
	var hint = Bio.describe(part)
	if not hint:
		hint = Gear.RECIPES[[0,6,0,0,0,0,0,0,9,12][slot]+part.model][3]
	label(987,386,hint,15,ICE)
	if part.has("razor"):
		label(987,410,"Razor     /     Dash converts rounds to thorns.",15,Bio.Razor.COLOR)
	elif part.has("affix"):
		label(987,410,Gear.Affix.label(part),14,Gear.Affix.COLORS[part.affix])
	elif part.has("signature"):
		label(987,410,Gear.Signature.EFFECTS[part.signature],15,Gear.Signature.TINT[part.signature])
	elif part.has("relic"):
		label(987,410,Gear.Relics.HOOKS[part.relic]+"   /   "+Gear.Relics.detail(part.relic,gear.rank(part)),15,Gear.Relics.HUE)
	elif living:
		label(987,410,"Two living parts hatch a swarm every 8 kills.",15,c)
	else:
		label(987,410,"Match three or five parts for set bonuses." if family>=0 else "Green marks your mount. Blue marks stored gear.",15,SILVER)
	line(986,430,1360,430,LINE)
	if full or not spares:
		caption(987,460,"SHIP TOTALS" if full else "NO SPARES",16,SILVER)
	else:
		var swap = "Designs" if owned else "1 spare" if spares.size()==1 else "%d spares"%spares.size()
		button(BROWSE,swap+("  [Start]" if game.controls.pad else "    [C]"),owned)
	right(1274,459,"TOTAL",13,AQUA,true)
	right(1359,459,"CHANGE",13,DIM,true)
	var values = gear.stats_for(candidate)
	for i in 10:
		var y = 487+25*i
		var value = values[i] if i<8 else auxiliary(candidate,i)
		var diff = value-(game.stats[i] if i<8 else auxiliary(gear.supports,i))
		label(987,y,Gear.STATS[i],16,SILVER)
		right(1274,y,str(value)+Gear.UNITS[i],17,ICE,true)
		right(1359,y,"%+d"%diff if diff else "–",16,GREEN if diff>0 else RED if diff<0 else STEEL,true)
	var pad = game.controls.pad
	var action = "Fitted" if fitted_here else "Fit from storage"
	var disabled = fitted_here
	if full:
		action = "Leave simulation"
		disabled = false
	elif source<0:
		action = ("Grow    4 spores   +   %d scrap"%CULTURE) if living else "Build and fit    %d scrap"%PRICE
		if armed:
			action = "Confirm    "+action
		disabled = game.flying or gear.scrap<(CULTURE if living else PRICE) or (living and gear.spores<SPORES)
		if game.flying:
			action = "Dock to build"
	button(APPLY,action+("" if disabled else "    [A]" if pad else "    [E]"),not disabled,disabled)

func auxiliary(parts,kind):
	var total = 0
	for item in parts:
		if item and item.slot==kind:
			total += game.gear.power(item)
	return total

func _draw():
	var gear = game.gear
	var pad = game.controls.pad
	box(0,0,1440,900,INK)
	caption(54,43,Gear.Hull.NAMES[gear.airframe].to_upper()+"    /    OUTFITTING",17,ORANGE)
	label(53,101,"Shipyard",42,ICE,true)
	label(351,62,"Living strains" if growth.active else (Bio.LINES[demo]+" simulation    /    "+game.Sets.NAMES[demo]) if full else "Airframe inspection" if inspection.room else "Select a mount, then try a different part.",21,Bio.Strain.TINT[growth.option] if growth.active else Bio.COLORS[demo] if full else ICE,true)
	var help = game.Sets.EFFECTS[demo] if full else "Click a mount or use Up and Down. Compare with Left and Right."
	if inspection.room:
		help = "Right stick to orbit. Triggers to zoom. D-pad to compare." if pad else "Drag to orbit. Scroll to zoom. Click a part or use the arrow keys."
	if growth.active:
		help = "Use the D-pad to preview a strain." if pad else "Use Up and Down to preview. Three matching parts unlock a bonus."
	label(352,97,help,16,SILVER)
	var egg = Textures.fetch(Hardware.ATLAS[3])
	var cell = Vector2(egg.get_size())/Vector2(4,2)
	draw_texture_rect_region(egg,Rect2(964,47,44,49),Rect2(Vector2(3*cell.x,0),cell))
	right(1150,81,"%d  SPORES"%gear.spores,19,Bio.BIO,true)
	right(1386,81,"%d  SCRAP"%gear.scrap,19,ORANGE,true)
	line(54,124,1386,124,LINE)
	if inspection.room:
		inspection.draw(self)
	else:
		draw_model(gear,pad)
	if growth.active:
		growth.draw(self)
	else:
		details()
		footer(pad)

func draw_model(gear,pad):
	for i in PORTS.size():
		var r = tile(i)
		var hot = i==mount
		var item = candidate[i] if full else gear.at(PORTS[i])
		var y = r.position.y
		frame(r,Color("15344b") if hot else PANEL,AQUA if hot else STEEL if r.has_point(get_local_mouse_position()) else LINE)
		if item:
			icon(item,Vector2(83,y+25),42)
		if hot:
			box(54,y,4,51,AQUA)
		caption(116,y+20,mount_title(i).to_upper(),14,AQUA if hot else SILVER)
		if not full and counts[i]:
			right(320,y+20,"%d fit"%counts[i],13,AQUA,true)
		label(116,y+40,gear.title(item) if item else "Empty",16,ICE if item else DIM,true)
	if not preview or not preview.visible:
		paint_ship()
	if can_fire():
		var firing = preview and preview.visible
		button(TestFire.BUTTON,("Stop" if firing else "Test fire")+("    [RT]" if pad else "   [Space]"),firing)
	draw_sets()
	button(inspection.INSPECT,"Inspect 3D   [LB]" if pad else "Inspect 3D   [I]")

func footer(pad):
	var info = ("Click RS" if pad else "Press 1–4")+" to try a set. Six matching level 7 parts add a power to shots that spend three cells."
	if inspection.room and not pad:
		info = "Up and Down select a mount. Left and Right compare parts. Home resets the camera."
	if full:
		info = "Free trial    /    "+("X to fly, A to fire with three full cells. Click RS to cycle sets." if pad else "R to fly, then click with three full cells. Press 1–4 to change sets here.")
	elif owned:
		info = "Part %d / %d    •    C = Cargo    •    R = Reserve    •    P = Pinned    •    S = Saved build    •    Left and Right compare copies."%[mode+1,choices.size()]
	elif spares:
		info = ("Start" if pad else "C")+"    Compare every spare for this mount, including copies of the same design."
	if notice:
		info = notice
	middle(720,773,info,16,Bio.BIO if not armed else ORANGE)
	button(BACK,("Top view" if inspection.room else "Outfitting")+("   [B]" if pad else "   [Esc]"))
	button(SET,("Your ship" if full else "Try full Brood")+("    [Y]" if pad else "    [Tab]"))
	button(FLY,"Dock to test" if game.flying else "Test flight    [X]" if pad else "Test flight    [R]",false,game.flying)
