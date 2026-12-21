extends "res://ui/canvas.gd"

const Gear = preload("res://gear.gd")
const Book = preload("res://world/recorder.gd")
const ENTRY = Rect2(907,23,136,43)
const DEFENSE = Rect2(687,789,182,57)
const BACK = Rect2(74,789,235,57)
const PIN = Rect2(882,789,179,57)
const INSPECT = Rect2(1073,783,295,69)
const COMPARE = Rect2(340,789,325,57)
const PREVIOUS = Rect2(1197,170,45,39)
const NEXT = Rect2(1320,170,45,39)
const COLS = 8
const COUNT = 24
var game
var logbook
var index = 0
var display = []
var rates = false
var guards = preload("res://ui/defense_report.gd").new()

func _ready():
	game = get_parent()
	logbook = game.recorder

func _process(_dt):
	if visible:
		queue_redraw()

func report_button():
	return Rect2(606,650,178,58) if game.gear.maps[game.sector] and not game.trip.active() else Rect2(462,650,190,58)

func count_label(value,noun):
	return "%d %s"%[value,noun+("" if value==1 else "s")]

func open():
	if logbook.session.is_empty() or (game.flying and not game.dock):
		return
	game.held = -1
	game.confirm = false
	game.bulk = false
	game.toast_time = 0
	display = logbook.parts.duplicate()
	display.sort_custom(priority)
	index = 0
	rates = false
	guards.shown = false
	show()
	game.sfx("equip")

func priority(a,b):
	var x = a.item
	var y = b.item
	var x_grade = 8*int(a.kept)+x.tier+int(x.has("relic"))+int(Gear.Bio.alien(x))
	var y_grade = 8*int(b.kept)+y.tier+int(y.has("relic"))+int(Gear.Bio.alien(y))
	return x_grade>y_grade if x_grade!=y_grade else a.order>b.order

func tile(i):
	return Rect2(798+(i%COLS)*71,237+(i/COLS)*71,64,64)

func choose(i):
	if display:
		index = posmod(i,display.size())
		game.sfx("tick")

func step_page(delta):
	var pages = ceili(display.size()/float(COUNT))
	if pages>1:
		choose(mini(display.size()-1,posmod(index/COUNT+delta,pages)*COUNT+index%COUNT))

func inspect():
	if not display:
		return
	var address = game.gear.locate(display[index].item)
	if address<0:
		game.sfx("alarm")
		return
	game.dock = true
	game.bay = int(address>=Gear.RESERVE and address<Gear.SUPPORT)
	game.selected = address
	game.controls.keyboard_focus = true
	game.toast_time = 0
	hide()
	game.sfx("equip")

func mark():
	if not display:
		return
	var gear = game.gear
	var part = display[index].item
	if gear.locate(part)<0:
		game.sfx("alarm")
		return
	part.locked = not gear.protected_item(part)
	game.persist()
	game.sfx("tick")

func handle(event):
	if guards.shown:
		guards.handle(self,event)
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_V:
		guards.open(self)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_LEFT: choose(index-1)
			KEY_RIGHT: choose(index+1)
			KEY_DOWN: choose(index+COLS if index+COLS<display.size() else index%COLS)
			KEY_UP:
				var target = index-COLS
				if target<0:
					while target+COLS<display.size():
						target += COLS
				choose(target)
			KEY_PAGEUP: step_page(-1)
			KEY_PAGEDOWN: step_page(1)
			KEY_TAB: rates = not rates
			KEY_L: mark()
			KEY_ENTER,KEY_KP_ENTER,KEY_E: inspect()
			KEY_D,KEY_ESCAPE,KEY_I:
				hide()
				game.sfx("tick")
		return
	if event is not InputEventMouseButton or not event.pressed:
		return
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		step_page(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
		return
	if event.button_index!=MOUSE_BUTTON_LEFT:
		return
	var p = event.position
	if BACK.has_point(p):
		hide()
		game.sfx("tick")
	elif DEFENSE.has_point(p):
		guards.open(self)
	elif COMPARE.has_point(p):
		rates = not rates
	elif INSPECT.has_point(p):
		inspect()
	elif PIN.has_point(p):
		mark()
	elif PREVIOUS.has_point(p):
		step_page(-1)
	elif NEXT.has_point(p):
		step_page(1)
	else:
		for i in COUNT:
			var chosen = index/COUNT*COUNT+i
			if tile(i).has_point(p) and chosen<display.size():
				choose(chosen)
				if event.double_click:
					inspect()
				break

func units(value):
	if value>=1000000:
		return "%.2fM"%(value/1000000)
	return "%d"%roundi(value)

func rate(n,t):
	return n/maxf(t,1)

func damage_panel(s):
	var prior = logbook.last
	var paired = rates and not prior.is_empty()
	frame(Rect2(73,161,690,578),PANEL,LINE)
	caption(102,200,"DAMAGE PER SECOND" if rates else "DAMAGE DEALT",19,SILVER)
	right(737,201,"%.1f DPS"%rate(s.total,s.duration) if rates else units(s.total),23,AQUA,true)
	line(101,218,736,218,LINE)
	var best = maxf(1,s.damage.max())
	for i in Book.LABELS.size():
		var y = 245+i*42
		var raw = s.damage[i]
		var shade = Book.TINT[i]
		var val = rate(raw,s.duration) if rates else raw
		box(101,y-14,3,15,shade if raw else LINE)
		label(116,y,Book.LABELS[i],16,ICE if raw else DIM,true)
		label(259,y,s.source[i],15,SILVER if raw else DIM)
		meter(412,y-10,147,raw/best,shade,7)
		right(651,y,("%.1f"%val if rates else units(val)) if val>0 else "–",16,ICE if raw else DIM,true)
		if paired:
			var delta = val-rate(prior.damage[i],prior.duration)
			right(736,y,"%+.1f"%delta if absf(delta)>=.05 else "–",15,GREEN if delta>0 else RED if delta<0 else DIM)
		else:
			right(736,y,"%.1f%%"%(raw*100/maxf(1,s.total)) if raw else "–",15,DIM)
	line(101,649,736,649,LINE)
	var hint = "Direct and splash damage after armor. Excess damage is excluded."
	if rates:
		hint = "Compared with your previous %02d:%02d flight here on %s."%[int(prior.duration+.00001)/60,int(prior.duration+.00001)%60,s.difficulty] if paired else "Fly this route again on %s to compare DPS. Minimum 10 seconds."%s.difficulty
	if not rates and s.has("links") and s.links.max()>0:
		var names = []
		for i in 6:
			if s.links[i]:
				names.append(game.Reactions.NAMES[i]+" ×"+str(s.links[i]))
		hint = "     ".join(names)
	label(101,680,hint,15,SILVER)
	label(101,705,"%s taken     /     %d shield lost     /     %d hull lost     /     %s"%[count_label(s.hits,"hit"),roundi(s.shield),roundi(s.hull),count_label(s.wrecks,"shield break")],16,ICE,true)

	var fragments = s.get("fragments",[game.fractures.caught,game.fractures.sent,game.fractures.recovered])
	if fragments[1]:
		label(101,728,"Shield fragments caught    %d / %d    •    %d capacity restored"%fragments,16,AQUA,true)

func where(part):
	var gear = game.gear
	var id = gear.locate(part)
	if id<0:
		for item in gear.pending_rewards:
			if is_same(part,item):
				return "Queued"
		return "Salvaged"
	if gear.mounted(id):
		return "Equipped"
	return "Reserve %d"%(1+id-Gear.RESERVE) if id>=Gear.RESERVE else "Cargo %d"%(1+id)

func parts_panel(s):
	var gear = game.gear
	var page = index/COUNT
	var pages = maxi(1,ceili(display.size()/float(COUNT)))
	caption(799,200,"PARTS RECOVERED    /    %d"%s.accepted,21,ICE)
	button(PREVIOUS,"‹",false,pages==1)
	button(NEXT,"›",false,pages==1)
	middle(1282,196,"%d / %d"%[page+1,pages],16,SILVER,true)
	for i in COUNT:
		var n = page*COUNT+i
		var r = tile(i)
		frame(r,Color("061122bb"),LINE)
		if n>=display.size():
			continue
		var part = display[n].item
		var color = Gear.Bio.BIO if Gear.Bio.alien(part) else Color(Gear.COLORS[part.tier])
		var center = r.get_center()
		var selected = n==index
		var hover = r.has_point(get_local_mouse_position())
		frame(r,Color(color,.16 if selected else .07),ICE if selected else SILVER if hover else LINE)
		icon(part,center,52)
		box(center.x-21,center.y+27,42,3,color)
		if where(part)=="Salvaged":
			draw_rect(r,Color("041324af"))
			middle(center.x,center.y+6,"Sold",14,DIM,true)
		elif gear.protected_item(part):
			box(center.x-30,center.y-30,17,17,INK)
			middle(center.x-22,center.y-16,"P",13,ORANGE,true)
		if selected:
			draw_rect(r.grow(1),ICE,false,2)
	frame(Rect2(798,464,568,275),PANEL,LINE)
	if display.is_empty():
		middle(1081,589,"No parts collected",23,ICE,true)
		middle(1081,624,"Fly over drops to bring them aboard.",17,DIM)
		return
	var entry = display[index]
	var part = entry.item
	var id = gear.locate(part)
	var color = Gear.Bio.BIO if Gear.Bio.alien(part) else Color(Gear.COLORS[part.tier])
	var status = where(part)
	icon(part,Vector2(863,531),86)
	label(927,520,gear.title(part),25,color,true)
	label(928,551,gear.SLOTS[part.slot]+"    /    Lv. %d"%part.level,16,SILVER)
	right(1341,520,status,16,GREEN if id>=0 else ORANGE,true)
	right(1341,549,"Living" if Gear.Bio.alien(part) else Gear.RARITY[part.tier],15,color,true)
	if part.has("affix"):
		label(927,576,gear.Affix.label(part),14,gear.Affix.COLORS[part.affix],true)
	line(825,588,1337,588,LINE)
	var dest = gear.destination(part)
	var old = gear.at(dest)
	if id<0:
		var reason = "Waiting for a cargo or reserve slot." if status!="Salvaged" else "This item has already been salvaged." if entry.kept else "Full inventory. This part became %d scrap."%gear.price(part)
		if entry.get("filtered",false):
			reason = "Loot rules converted this part into %d scrap."%gear.price(part)
		label(826,632,reason,17,ORANGE)
	elif gear.mounted(id):
		label(826,632,"Currently fitted    /    "+gear.SLOTS[part.slot],17,GREEN)
	else:
		label(826,624,"Compared to "+(gear.title(old) if old else "empty mount"),17,ICE,true)
		var row = gear.equipped+gear.supports
		row[gear.builds.MOUNTS.find(dest)] = part
		var projected = gear.stats_for(row)
		var a = gear.bonuses(part)
		var b = gear.bonuses(old)
		var k = 0
		for i in 10:
			var delta = projected[i]-game.stats[i] if i<8 else a[i]-b[i]
			if delta!=0:
				label(826+(k%3)*171,654+(k/3)*23,"%+d%s %s"%[delta,Gear.UNITS[i],Gear.STATS[i]],15,GREEN if delta>0 else RED)
				k += 1
		if not k:
			label(826,655,"Same numeric stats",16,DIM)

func _draw():
	var s = logbook.session
	var pad = game.controls.pad
	draw_texture_rect(Textures.fetch(game.SKY),Rect2(0,0,1440,900),false,Color(.29,.41,.62))
	box(0,0,1440,900,Color("02122698"))
	caption(75,54,s.difficulty.to_upper()+"    /    "+s.ship.to_upper(),18,ORANGE)
	if s.has("specialists") and s.specialists[1]:
		label(349,54,"Specialists    %d / %d    •    %d interrupts"%s.specialists,16,game.GREEN,true)
	if s.has("squads") and s.squads[1]:
		label(735,54,"Formations broken    %d / %d"%s.squads,16,game.AQUA,true)
	label(72,109,"Flight log",43,ICE,true)
	label(332,106,s.name+"    /    "+s.outcome,24,SILVER,true)
	right(1366,57,"%02d:%02d      •      %s      •      %s"%[int(s.duration+.00001)/60,int(s.duration+.00001)%60,count_label(s.kills,"kill"),count_label(s.ground,"ground target")],17,ICE,true)
	var summary = "Collected parts    •    %d"%s.accepted if s.accepted else ""
	if s.overflow or s.get("filtered",0):
		summary = "%d overflow    /    +%d scrap"%[s.overflow,s.scrap]
		if s.get("filtered",0):
			summary = "%d filtered    /    "%s.filtered+summary
	right(1366,104,summary,16,SILVER)
	line(74,136,1366,136,STEEL)
	if guards.shown:
		guards.draw(self,s,pad)
		return
	damage_panel(s)
	parts_panel(s)
	button(DEFENSE,"Defense  [LT]" if pad else "Defense   [V]")
	button(BACK,"‹    Back    [B]" if pad else "‹    Back    [Esc]")
	button(COMPARE,("Show totals" if rates else "Compare DPS")+("   [Y]" if pad else "   [Tab]"),rates)
	var item = display[index].item if display else null
	var present = game.gear.locate(item)>=0
	button(PIN,("Unpin" if game.gear.protected_item(item) else "Pin")+("   [X]" if pad else "   [L]"),false,not present)
	button(INSPECT,"Inspect   [A]" if pad else "Inspect in bay   [Enter]",present,not present)
