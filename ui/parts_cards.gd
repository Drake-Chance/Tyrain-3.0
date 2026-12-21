extends RefCounted

const Gear = preload("res://gear.gd")
const Grid = preload("res://ui/parts_grid.gd")
const GOLD = Grid.GOLD
const STATS = Rect2(535,367,883,111)
const SHORT = ["Damage","Missiles","Crit","Fire rate","Shield","Hull","Speed","Pickup","Wing power","Rear power"]

static func number(i,n):
	return str(n)+Gear.UNITS[i]

static func bonuses(gear,item):
	var values = gear.bonuses(item)
	var labels = PackedStringArray()
	for i in [item.slot]+range(8):
		if values[i]:
			labels.append("+"+number(i,values[i])+" "+SHORT[i].to_lower())
			values[i] = 0
	return "     ".join(labels)

static func socket(h,p,part,tint):
	h.halo(p,50,Color(tint,.36))
	h.draw_circle(p,36,Color("091523"))
	h.ring(p.x,p.y,36,Color(tint,.38),1.3)
	for j in 4:
		var angle = PI*.5*j
		h.draw_arc(p,39,angle-.20,angle+.20,8,tint,2.4,true)
	h.icon(part,p,76)
	if part.has("chip"):
		var chip = p+Vector2(29,24)
		h.draw_circle(chip,15,h.INK)
		Gear.Loadouts.icon(h,part.chip,chip,30)
	if h.gear.protected_item(part):
		Grid.pin(h,p+Vector2(-28,-24))

static func provenance(part):
	if Gear.Bio.alien(part):
		return "Organic"
	if Gear.Foundry.fitted(part):
		return "Foundry"
	if part.has("bounty"):
		return "Bounty"
	if part.has("relic"):
		return "Relic"
	if part.has("signature"):
		return "Trophy"
	if part.has("freight"):
		return "Convoy"
	return ""

static func details(h,r,item,preview):
	var gear = h.gear
	var x = r.position.x+15
	var y = r.position.y
	var end = r.end.x-15
	var name_x = x+90
	var tint = Color(Gear.COLORS[item.tier])
	var ultimate = item.level==Gear.MAX_LEVEL
	var progress = 1.0 if ultimate else float(item.xp)/gear.need(item)
	var xp = "Max level" if ultimate else "%d / %d XP"%[item.xp,gear.need(item)]
	var rating = "%s   /   Lv %d"%[Gear.RARITY[item.tier],item.level]
	if item.has("mastery"):
		rating += " Max"
		xp = Gear.Mastery.name(item)
	socket(h,Vector2(x+38,y+84),item,Gear.Bio.BIO if Gear.Bio.alien(item) else tint)
	var name_width = end-name_x
	var source = provenance(item)
	if source:
		var width = h.bold.get_string_size(source,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+16
		h.cut_panel(Rect2(end-width,y+45,width,26),Color(tint,.14),5)
		h.right(end-8,y+64,source,15,tint,true)
		name_width -= width+11
	h.fit_text(name_x,y+66,gear.title(item),name_width,24,h.ICE,true)
	h.label(name_x,y+93,rating,17,tint,true)
	h.right(end,y+93,xp,16,h.SILVER)
	h.meter(name_x,y+102,end-name_x,progress,tint,5)
	h.fit_text(x,y+142,bonuses(gear,item),end-x,17,h.PEARL,true)
	var description = h.Fit.feature(preview)
	if Gear.Bio.alien(item) and item.slot==6 and not item.has("vault") and not item.has("relic"):
		description = "Half dash cooldown. Shed explosive spores."
	if item.has("chip"):
		var color = Gear.Loadouts.COLOR[item.chip]
		var chip = Gear.Loadouts.NAMES[item.chip]
		h.label(x,y+165,chip,16,color,true)
		x += h.bold.get_string_size(chip,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+13
	h.fit_text(x,y+165,description,end-x,16,h.SILVER)

static func installed(h,pane,title,available):
	var r = pane.FITTED
	var part = h.fitted()
	var hot = not h.pad and r.has_point(h.mouse)
	h.corner(r,not h.picked())
	h.caption(r.position.x+15,r.position.y+29,"FITTED   /   "+title.to_upper(),18,h.ICE if hot else h.AQUA)
	if pane.wing(h):
		h.action(pane.WING,h.short("Switch","Q","X"))
	if part:
		if available:
			var removing = h.confirmation=="remove%d"%h.port
			var key = "" if h.pad and h.picked() else "View" if h.pad else "R"
			var prompt = "Confirm" if removing else "Remove"
			h.action(pane.REMOVE,prompt+("   ["+key+"]" if key else ""),false,h.gear.free_slot()>=0,removing)
		details(h,r,part,h.Fit.project(h.gear,part,h.port))
	else:
		h.middle(r.get_center().x,266,"Empty mount",23,h.ICE,true)
		h.middle(r.get_center().x,297,"Equip a compatible part from either bay.",17,h.SILVER)

static func arrow(h,rect,side):
	var hot = rect.has_point(h.mouse)
	var tint = h.AQUA if hot else h.ICE
	h.cut_panel(rect,Color("1f4158") if hot else Color("13293c"),5)
	if h.pad:
		h.middle(rect.get_center().x,rect.get_center().y+6,"LB" if side<0 else "RB",16,tint,true)
	else:
		h.chevron(rect.get_center(),tint,.88,side)

static func location(h,address):
	var index = h.index_of(address)
	var hold = "STASH" if index>=Gear.CAPACITY else "CARGO"
	return "%s  %02d"%[hold,1+index%Gear.CAPACITY]

static func spares(h,pane,available):
	for i in mini(3,available.size()):
		var r = pane.option(i)
		var item = h.gear.at(available[i])
		var x = r.position.x
		var y = r.get_center().y
		var hot = r.has_point(h.mouse)
		h.cut_panel(r,Color("18394e") if hot else Color("101f30"),6)
		h.icon(item,Vector2(x+24,y),39)
		h.fit_text(x+52,y+6,h.gear.title(item),173,18,Color(Gear.COLORS[item.tier]),true)
		h.label(x+230,y+6,"Lv "+str(item.level),16,h.SILVER)
		h.caption(x+293,y+6,location(h,available[i]),17,h.ICE)
		h.chevron(Vector2(x+397,y),h.AQUA,.82)
	if available.size()<3:
		var guide = "Choose a highlighted part to preview the swap."
		if available.size()==1 and not h.fitted():
			guide = "Choose a highlighted part to preview the fit."
		h.middle(pane.CANDIDATE.get_center().x,332,guide,17,h.SILVER)

static func comparison(h,pane,available,title,preview):
	var r = pane.CANDIDATE
	var x = r.position.x+15
	var y = r.position.y
	var at = available.find(h.source)
	var active = at>=0
	var count = available.size()
	h.corner(r,active)
	var head = "SPARES    /    "+title.to_upper()
	if active:
		head = "PREVIEW    /    "+location(h,h.source)
	h.caption(x,y+29,head,18,h.AQUA if active else h.SILVER)
	if active and pane.fresh(h):
		h.caption(1191,y+29,"NEW",17,GOLD)
	if count>1:
		arrow(h,pane.PREV,-1)
		arrow(h,pane.NEXT,1)
		h.middle(1330,y+29,"%d / %d"%[at+1,count] if active else str(count),16,h.ICE,true)
	if active:
		details(h,r,preview.new,preview)
		return
	var center = r.get_center().x
	if count:
		spares(h,pane,available)
	else:
		h.middle(center,y+86,"No matching spares",23,h.ICE,true)
		var empty = h.gear.cargo.count(null)+h.gear.reserve.count(null)==Gear.CAPACITY*2
		var advice = "Look for new parts in the field." if empty else "Choose another mount or inspect any stored part."
		h.middle(center,y+117,advice,17,h.SILVER)

static func totals(h,values):
	for i in 8:
		var x = STATS.position.x+61+108*i
		h.middle(x,423,SHORT[i],16,h.SILVER)
		h.middle(x,458,number(i,values[i]),23,h.ICE,true)

static func badge(h,p,size,ink,text,points):
	h.cut_panel(Rect2(p-size*.5,size),Color(ink,.13),minf(7,size.y*.2))
	h.middle(p.x,p.y+points*.34,text,points,ink,true)

static func delta(h,p,item,width,rows):
	var i = item[0]
	var diff = item[2]-item[1]
	var tint = h.GREEN if diff>0 else h.RED
	var edge = p.x+width-28
	var amount = "%+d%s"%[diff,Gear.UNITS[i]]
	var was = number(i,item[1])
	var now = number(i,item[2])
	if width==870:
		h.label(p.x,445,Gear.STATS[i],22,h.PEARL,true)
		h.right(918,445,was,23,h.SILVER)
		h.chevron(Vector2(976,437),h.SILVER)
		h.label(1034,445,now,26,h.ICE,true)
		badge(h,Vector2(edge-53,437),Vector2(106,38),tint,amount,22)
	elif rows==1:
		h.label(p.x,p.y-14,Gear.STATS[i],19,h.PEARL,true)
		h.label(p.x,p.y+18,was,21,h.SILVER)
		h.chevron(p+Vector2(70,11),h.SILVER,.77)
		h.label(p.x+90,p.y+18,now,24,h.ICE,true)
		badge(h,Vector2(edge-53,p.y-6),Vector2(78,34),tint,amount,20)
	else:
		var caption = SHORT[i] if width<350 and i in [1,7] else Gear.STATS[i]
		h.fit_text(p.x,p.y,caption,width-202,17,h.PEARL)
		h.right(edge-129,p.y,was,17,h.SILVER)
		h.chevron(Vector2(edge-116,p.y-6),h.SILVER,.64)
		h.right(edge-64,p.y,now,18,h.ICE,true)
		badge(h,Vector2(edge-28,p.y-6),Vector2(56,22),tint,amount,16)

static func changes(h,preview):
	h.corner(STATS)
	var title = "SHIP TOTALS"
	var note = ""
	if preview:
		title += "    /    IF EQUIPPED"
		note = h.Fit.breakpoint_note(preview)
		if not note and not preview.changes:
			note = "No change to ship stats"
	h.caption(550,390,title,18,h.AQUA)
	if note:
		var hue = GOLD
		if note.begins_with("Gain") and not "Lose" in note:
			hue = h.GREEN
		if note.begins_with("Lose") and not "Gain" in note:
			hue = h.RED
		h.fit_text(805,390,note,598,17,hue,true)
	if not preview or not preview.changes:
		totals(h,h.gear.stats() if not preview else preview.before)
		return
	var n = preview.changes.size()
	var cols = 1 if n==1 else 2 if n in [2,4] else 3
	var rows = ceili(float(n)/cols)
	var width = 870/cols
	var step = 25 if rows==3 else 32
	var y = 441-(rows-1)*step*.5
	for col in range(1,mini(cols,n)):
		h.box(542+width*col,403,2,63,h.STEEL)
	for i in n:
		var p = Vector2(556+(i%cols)*width,y+(i/cols)*step)
		delta(h,p,preview.changes[i],width,rows)

static func draw(h,pane,available):
	var title = h.NAMES[h.PORTS.find(h.port)]
	var preview = h.Fit.project(h.gear,h.item(),h.port) if h.picked() else {}
	installed(h,pane,title,available)
	comparison(h,pane,available,title,preview)
	changes(h,preview)
