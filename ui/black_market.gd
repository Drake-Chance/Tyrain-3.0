extends RefCounted

const Gear = preload("res://gear.gd")
const Fit = preload("res://ui/fit_preview.gd")
const Port = preload("res://ui/explore_fx_port.gd")
const Powers = preload("res://world/set_powers.gd")
const CARD = Rect2(855,213,429,426)
# world/rogue.gd purchase() rolls 1..100 with upper bounds 45, 80, 96, 100.
const ODDS = [45,35,16,4]
const SHORT = ["Damage","Missile","Crit","Fire rate","Shield","Hull","Speed","Range","Wing","Rear"]

# Navigation can change the inspected part without losing the latest delivery.
# Never identify a roll by its values. The pilot can own identical copies.
var delivery = -1
var part = null
var opened = 0.0

func reset():
	delivery = -1
	part = null
	opened = 0.0

func receive(h):
	delivery = h.receipt
	part = h.last_item
	opened = h.a.clock

func latest(gear):
	return delivery if delivery>=0 and part and is_same(gear.at(delivery),part) else -1

static func location(address):
	if address<0:
		return "Both bays full"
	return ("Stash %02d"%(address-Gear.RESERVE+1)) if address>=Gear.RESERVE else ("Cargo %02d"%(address+1))

static func slot_name(slot,right):
	return Gear.SUPPORT_LABELS[int(right)] if slot==8 else Gear.SLOTS[slot]

# A matching model can have a very different roll. In particular, the pilot
# already owns an Epic copy of the first main gun offered at Breakwater.
static func same_model(gear,item,target):
	var copies = []
	for address in gear.alternatives(target):
		var spare = gear.at(address)
		if spare.model==item.model and gear.title(spare)==gear.title(item):
			copies.append(address)
	return copies

# Offers, receipts and hypothetical refits are read-only. Only the real
# purchase() call rolls loot. A blind lot never samples the next result.
func offer(h):
	var gear = h.a.gear
	var state = h.a.run.record
	var gamble = h.panel=="gamble"
	var price = state.price(h.selected,gamble)
	var next = gear.free_slot()
	var receipt = latest(gear)
	var revealed = receipt>=0 and is_same(h.last_item,part) and part.slot==h.selected
	var item = part if revealed else null if gamble else state.stock(gear,h.selected)
	var target = h.destination({"slot":h.selected})
	var preview = Fit.project(gear,item,target) if item else {}
	var copies = same_model(gear,item,target) if not gamble and not revealed else []
	return {"gamble":gamble,"price":price,"next":next,"receipt":receipt,"revealed":revealed,
		"mount":slot_name(h.selected,h.right_wing),"level":state.parts_level(),"target":target,
		"item":item,"preview":preview,"left":gear.scrap-price,"copies":copies,"tint":Port.COLORS[2 if gamble else 1]}

static func fit(h,text,limit,size,bold=true):
	var face = h.bold if bold else h.font
	while size>13 and face.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>limit:
		size -= 1
	return size

static func glow(h,p,radius,tint):
	var extent = Vector2.ONE*radius
	h.draw_texture_rect(h.a.glow,Rect2(p-extent,extent*2),false,tint)

static func header(h,view):
	var gear = h.a.gear
	var color = view.tint
	var center = Vector2(447,139)
	h.draw_circle(center,29,Color(color,.09))
	h.ring(center.x,center.y,29,Color(color,.35))
	Port.glyph(h,center,2 if view.gamble else 1,color)
	for i in 2:
		var x = 502+i*163
		var occupied = Gear.CAPACITY-(gear.reserve if i else gear.cargo).count(null)
		h.caption(x,137,"STASH" if i else "CARGO",17,h.SILVER)
		h.right(x+133,136,"%d / 32"%occupied,16,h.ICE,true)
		h.meter(x,149,133,occupied/32.0,h.RED if occupied==32 else color,4)
	if gear.pending_rewards:
		h.label(822,144,"%d queued"%gear.pending_rewards.size(),16,h.GOLD,true)

static func cards(h,view):
	var gear = h.a.gear
	var state = h.a.run.record
	for i in h.count():
		var rect = h.row(i)
		var x = rect.position.x
		var y = rect.position.y
		var chosen = h.selected==i
		var over = not h.a.controller and rect.has_point(h.a.mouse)
		var tint = view.tint
		var current = gear.at(h.destination({"slot":i}))
		var display = current if view.gamble else state.stock(gear,i)
		var mount = slot_name(i,h.right_wing)
		var title = mount if view.gamble else gear.title(display)
		var subtitle = ("Fitted   /   "+gear.title(current) if current else "Empty mount") if view.gamble else mount
		var bg = Color("171933") if view.gamble else Color("0f1d2d")
		h.cut_panel(rect,tint if chosen else h.SILVER if over else bg.lightened(.12),9)
		h.cut_panel(rect.grow(-2 if chosen else -1),bg.lerp(tint,.15 if chosen else .07 if over else 0),8)
		if chosen:
			h.poly([x+294,y,x+325,y,x+332,y+7,x+301,y+7],tint)
			h.box(x,y+3,4,64,tint)
		var p = Vector2(x+40,y+39)
		h.draw_circle(p,30,Color("07111fd9"))
		if display:
			glow(h,p,32,Color(tint,.30 if chosen else .13))
			h.icon(display,p,53)
		else:
			h.middle(p.x,p.y+8,"+",25,h.DIM)
		h.label(x+82,y+34,title,fit(h,title,176,20),h.ICE,true)
		h.label(x+82,y+58,subtitle,fit(h,subtitle,184,16),tint if chosen else h.SILVER)
		if view.gamble:
			if current:
				h.right(x+313,y+46,"Lv %d"%current.level,16,h.SILVER,true)
		else:
			var cost = state.price(i,false)
			h.right(x+313,y+46,str(cost),20,h.GOLD if gear.scrap>=cost else h.DIM,true)

# Faceted cargo seal. Its five lights echo the broker's die at the port.
static func seal(h,p,tint,clock):
	glow(h,p,168,Color(tint,.37))
	for k in 3:
		var radius = 92+k*10
		var angle = k*1.3+clock*(.21 if k%2 else -.16)
		for n in 3:
			var start = angle+n*TAU/3
			h.draw_arc(p,radius,start,start+1.45-k*.24,35,Color(tint,.55-.13*k),1.7,true)
			h.draw_circle(p+Vector2.from_angle(start)*radius,2.2,Color(tint,.84))
	p.y += 3.0*sin(clock*1.8)
	h.draw_set_transform(p)
	h.poly([-67,-38,0,-75,67,-38,67,38,0,77,-67,38],Color("11132e"))
	h.poly([-65,-37,0,-73,65,-37,0,-1],Color("68539c"))
	h.poly([-62,-37,0,-70,62,-37,0,-4],Color("2e2858"))
	h.poly([-65,-34,-2,1,-2,73,-65,36],Color("413571"))
	h.poly([2,1,65,-34,65,36,2,73],Color("261e4d"))
	for side in [-1,1]:
		h.line(0,-73,66*side,-37,Color(tint,.83),1.5)
		h.line(66*side,-37,66*side,37,Color(tint,.45),1.5)
		h.line(66*side,37,0,75,Color(tint,.68),1.5)
		for i in [0,1]:
			var x = (18+i*27)*side
			var y = -absf(x)*.56
			h.poly([x,y,x+6*side,y-3,x+6*side,y+67,x,y+71],Color("191937"))
			h.line(x,y,x,y+69,Color(tint,.40),1.3)
			h.line(x,y,x-65*side,y-36,Color(tint,.34),2.3)
		h.line(66*side,-37,0,0,tint,3)
		h.line(66*side,-23,0,14,Color(tint,.57),1.4)
		for y in [-31,33]:
			h.draw_circle(Vector2(60*side,y),2.2,Color(tint,.84))
		h.line(65*side,29,42*side,42,Color(tint,.63),2.3)
		h.line(63*side,-6,56*side,-2,Color(tint,.72),2.5)
		for i in 3:
			var x = (27+5*i)*side
			h.line(x,47-i*3,x,54-i*3,tint,2)
	h.line(0,0,0,74,tint,2)
	h.draw_circle(Vector2(0,3),25,Color("0e0c24"))
	h.ring(0,3,24,tint,2)
	h.draw_set_transform(Vector2.ZERO)
	Port.glyph(h,p+Vector2(0,3),2,tint)

static func mystery(h,view,clock):
	var gear = h.a.gear
	var fitted = gear.at(view.target)
	var x = CARD.get_center().x
	var tint = view.tint
	h.caption(878,246,"SEALED LOT",18,tint)
	h.right(1261,246,"LEVEL %d"%view.level,15,h.SILVER,true)
	seal(h,Vector2(x,365),tint,clock)
	h.middle(x,518,view.mount,30,h.ICE,true)
	h.middle(x,551,"Random model and rarity",18,h.SILVER)
	h.line(881,572,1258,572,Color(tint,.3))
	var title = "Empty mount"
	if fitted:
		title = gear.title(fitted)+"    /    Lv %d"%fitted.level
	h.caption(879,609,"FITTED",17,h.DIM)
	h.right(1260,609,title,18,h.ICE,true)

static func bonuses(gear,item):
	var values = gear.bonuses(item)
	var result = []
	for stat in [item.slot]+range(8):
		if values[stat]:
			result.append("+%d%s %s"%[values[stat],Gear.UNITS[stat],SHORT[stat]])
			values[stat] = 0
	return result

static func receipt_plate(h,tint,tier):
	# This stays behind the part and all its text, including when the pilot
	# opts out of motion. A high roll is still identifiable after the reveal.
	h.cut_panel(Rect2(857,215,425,169),Color(tint,.04+.025*tier),10)
	if tier>=2:
		for i in 6:
			var x = 1109+i*21
			h.poly([x,384,x+58,289,x+66,289,x+8,384],Color(tint,.055))
	var x = 1259-h.bold.get_string_size(Gear.RARITY[tier].to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
	for i in tier+1:
		x -= 14
		h.poly([x-5,239,x,233,x+5,239,x,245],tint)

static func reveal(h,point,item,tint,age,still):
	var progress = clampf(age/.72,0,1)
	var scale = 1.0
	var flare = 0.0
	if not still and progress<1:
		scale += sin(progress*PI)*pow(1.0-progress,2)*.45
		flare = (1-progress)*.42
		var sparks = 9+item.tier*4
		for i in sparks:
			var u = Vector2.from_angle(TAU*i/sparks+.2)
			var p = point+u*(35+progress*(19+3*(i%4)))
			h.draw_line(p,p+u*(4+9*(1-progress)),Color(tint,1-progress),1.7,true)
		h.draw_arc(point,33+progress*32,0,TAU,48,Color(tint,1-progress),1.8,true)
	if item.tier>=2:
		var arc = .16 if item.tier==2 else .26
		for i in 6:
			var angle = i*TAU/6+(0 if still else age*.32)
			h.draw_arc(point,63,angle-arc,angle+arc,12,Color(tint,.62),1.5,true)
			var jewel = point+64*Vector2.from_angle(angle)
			glow(h,jewel,12,Color(tint,.46))
			h.draw_circle(jewel,2.1,h.ICE)
	glow(h,point,86,Color(tint,.28+flare))
	h.ring(point.x,point.y,58,Color(tint,.42))
	for i in 4:
		var angle = i*PI*.5
		h.draw_arc(point,58,angle-.26,angle+.26,10,tint,2.1,true)
	h.icon(item,point,105*scale)

static func breakpoints(preview,gear):
	var notes = []
	var parts = gear.equipped+gear.supports
	var power = Powers.full(parts)
	var special = Gear.Loadouts.special(parts)
	parts[preview.mount] = preview.new
	var next = Powers.full(parts)
	if next!=power:
		if power>=0:
			notes.append("Lose "+Powers.NAMES[power])
		if next>=0:
			notes.append("Gain "+Powers.NAMES[next])
	if special>=0 and special!=Gear.Loadouts.special(parts):
		notes.append("Lose "+Gear.Loadouts.SPECIALS[special])
	for i in preview.families.size():
		var levels = [2,4] if i==3 else [3,5]
		for n in levels:
			if (preview.was[i]>=n)!=(preview.families[i]>=n):
				notes.append(("Gain " if preview.families[i]>=n else "Lose ")+Gear.Bio.LINES[i]+" "+str(n))
	return "    /    ".join(notes)

static func totals(h,preview):
	if preview.changes.size()<=5:
		Fit.table(h,preview,879,445,396,1,5,25)
		return
	# A chip or set breakpoint can change up to nine stats. Keep both
	# absolute values in the compact layout, including sidekick power.
	for i in preview.changes.size():
		var change = preview.changes[i]
		var suffix = Gear.UNITS[change[0]]
		var delta = change[2]-change[1]
		var x = 873+202*(i/5)
		var y = 445+25*(i%5)
		var title = ["DMG","Missile","Crit","Rate","Shield","Hull","Speed","Range","Wing","Rear"][change[0]]
		h.label(x,y,title,14,h.SILVER,true)
		h.right(x+85,y,str(change[1])+suffix,14,h.SILVER)
		h.chevron(Vector2(x+94,y-5),h.STEEL,.54)
		h.right(x+137,y,str(change[2])+suffix,14,h.ICE,true)
		h.right(x+188,y,"%+d"%delta+suffix,14,h.GREEN if delta>0 else h.RED,true)

static func detail(h,view,age,still):
	var gear = h.a.gear
	var item = view.item
	var preview = view.preview
	var tint = Color(gear.COLORS[item.tier])
	var title = gear.title(item)
	var stamp = "RECEIVED    /    "+location(view.receipt).to_upper() if view.revealed else "IN STOCK    /    "+view.mount.to_upper()
	if view.revealed:
		receipt_plate(h,tint,item.tier)
	h.caption(878,245,stamp,18,h.GREEN if view.revealed else view.tint)
	h.right(1261,245,Gear.RARITY[item.tier].to_upper(),16,tint,true)
	reveal(h,Vector2(937,314),item,tint,age,still)
	h.label(1012,286,title,fit(h,title,249,27),h.ICE,true)
	h.label(1013,313,view.mount+"   /   Lv %d"%item.level,17,tint,true)
	var attributes = bonuses(gear,item)
	var line = "     ".join(attributes.slice(0,2))
	h.label(1013,341,line,fit(h,line,246,16),h.ICE)
	if attributes.size()>2:
		h.label(1013,363,attributes[2],16,h.ICE)
	h.line(877,386,1261,386,h.LINE)
	h.caption(878,414,"IF FITTED",17,h.AQUA)
	var previous = "Empty mount"
	if preview.old:
		previous = "Replaces  "+gear.title(preview.old)+"   /   Lv %d"%preview.old.level
	h.right(1262,414,previous,fit(h,previous,272,16),h.SILVER,true)
	totals(h,preview)
	if item.slot in Gear.Bio.TUNING and item.model>0:
		h.label(879,573,"Model    /    "+Gear.Bio.describe(item),16,h.SILVER)
	var hint = Fit.feature(preview)
	var threshold = breakpoints(preview,gear)
	if item.tier==3 and item.slot in [0,1]:
		threshold = Gear.PERKS[item.slot]+("    /    "+threshold if threshold else "")
	h.label(879,599,hint,fit(h,hint,381,17,false),h.GOLD)
	if threshold:
		h.label(879,622,threshold,fit(h,threshold,381,16),h.AQUA,true)

static func odds(h,received):
	var x = 157
	h.caption(x,680,"ODDS",18,h.SILVER)
	x += 70
	for i in 4:
		var color = Color(Gear.COLORS[i])
		if received==i:
			h.cut_panel(Rect2(x-8,651,151,47),Color(color,.18),6)
		h.label(x,680,Gear.RARITY[i],16,color,true)
		h.right(x+135,680,"%d%%"%ODDS[i],17,h.ICE,true)
		h.meter(x,689,135,ODDS[i]/100.0,color,3)
		x += 157

static func action(h,rect,title,tint,primary,blocked=false):
	var over = not h.a.controller and rect.has_point(h.a.mouse) and not blocked
	var color = h.STEEL if blocked else tint.lightened(.2) if over else tint
	var bg = Color("10192a") if blocked else color if primary else Color("1b324a") if over else Color("112438")
	h.cut_panel(rect,color if primary or over or blocked else h.STEEL,10)
	h.cut_panel(rect.grow(-1.5),bg,9)
	h.middle(rect.get_center().x,rect.get_center().y+7,title,fit(h,title,rect.size.x-29,19),h.DIM if blocked else h.INK if primary else h.ICE,true)

func footer(h,view):
	var pad = h.a.controller
	var gear = h.a.gear
	var occupied = view.next<0
	var blocked = occupied or view.left<0
	if view.gamble:
		odds(h,view.item.tier if view.revealed else -1)
	elif view.copies:
		var same = gear.at(view.copies.front())
		var count = view.copies.size()
		h.caption(157,681,"SAME MODEL",18,view.tint)
		if count==1:
			var title = "%s %s   /   Lv %d    •    %s"%[Gear.RARITY[same.tier],gear.title(same),same.level,location(view.copies.front())]
			h.label(288,681,title,17,Color(Gear.COLORS[same.tier]),true)
		else:
			h.label(288,681,"%d copies of %s in storage"%[count,gear.title(same)],17,h.SILVER,true)
	else:
		h.caption(157,681,"SHIP TOTALS",18,view.tint)
		h.label(288,681,"Set bonuses included",17,h.SILVER)
	var status = "%d scrap after purchase"%view.left
	var color = h.SILVER
	if occupied:
		status = "Both bays full. Free a slot in Cargo."
		color = h.SILVER if view.revealed and h.success else h.RED
	elif view.left<0:
		status = "Need %d more scrap"%(-view.left)
		if view.revealed:
			status += " to roll again" if view.gamble else " to buy again"
		color = h.SILVER if view.revealed and h.success else h.RED
	elif view.revealed:
		status = "Delivered to "+location(view.receipt)
		color = h.GREEN
	h.right(1283,682,status,18,color,true)
	if h.selected==8:
		action(h,h.EXTRA,("Right wing" if h.right_wing else "Left wing")+("    /    Switch   [X]" if pad else "    /    Switch   [Q]"),view.tint,false)
	else:
		var hint = "D-pad   Choose a mount" if pad else "Arrows or number keys   Choose a mount"
		h.label(158,739,hint,17,h.ICE,true)
		var info = "Each roll spends %d scrap."%view.price if view.gamble else "Next delivery    /    "+location(view.next)
		if occupied:
			info = "Queued gear takes the next free slot." if gear.pending_rewards else "Sell a spare from your inventory."
		h.label(158,766,info,16,h.SILVER)
	var buy = "Roll" if view.gamble else "Buy"
	if view.revealed:
		buy += " again"
	buy += "   /   %d scrap"%view.price+("   [A]" if pad else "   [Enter]")
	var review = "Inspect "+gear.title(part) if view.receipt>=0 else "View inventory"
	var tint = Color(Gear.COLORS[part.tier]) if view.gamble and view.revealed else view.tint
	action(h,h.OTHER,review+("   [Y]" if pad else "   [I]"),tint,view.revealed or blocked)
	action(h,h.GO,buy,view.tint,not view.revealed and not blocked,blocked)

func draw(h):
	var view = offer(h)
	var still = h.a.options.values.reduced_motion or h.a.options.values.low_flash
	var clock = h.a.clock if not still else 0.0
	var age = h.a.clock-opened if view.revealed else 1.0
	header(h,view)
	cards(h,view)
	var line = Color(Gear.COLORS[view.item.tier]) if view.revealed else view.tint
	h.cut_panel(CARD,Color(line,.56),12)
	h.cut_panel(CARD.grow(-1.5),Color("15142c") if view.gamble else Color("0c1c2d"),11)
	h.box(CARD.position.x,CARD.position.y,130,3,line)
	if view.item:
		detail(h,view,age,still)
	else:
		mystery(h,view,clock)
	footer(h,view)
