extends RefCounted

# Keep both bays in place. Selection always names a physical storage slot so
# two identical rolls can have different levels, pins or saved loadouts.
const Gear = preload("res://gear.gd")
const PORTS = Gear.Loadouts.MOUNTS
const TOGGLE = Rect2(462,115,166,52)
const PREV = Rect2(523,494,38,38)
const NEXT = Rect2(568,494,38,38)
const TITLES = ["Main gun","Missiles","Targeting","Reactor","Shield","Hull","Thrusters","Collector","Left wing","Right wing","Rear gun"]
var port = -1
var previous = 0

func reset():
	port = -1
	previous = 0

static func tile(i):
	return Rect2(160+i*85,198,81,62)

static func index_of(address):
	return address if address<Gear.CAPACITY else address-Gear.RESERVE+Gear.CAPACITY

static func location(i):
	return ("CARGO   " if i<Gear.CAPACITY else "STASH   ")+"%02d"%(1+i%Gear.CAPACITY)

static func protection(gear,part):
	if gear.protected_item(part):
		return "Pinned"
	if gear.builds.holds(part):
		return "Saved"
	return "Chip fitted" if part.has("chip") else ""

static func chip_note(gear,part,current):
	var chips = Gear.Loadouts
	var i = part.chip
	var count = chips.counts(gear.equipped+gear.supports)[i]
	var fitted = count if current and current.get("chip",-1)==i else count+1
	var detail
	if fitted<=3:
		var stat = chips.BOOST[i]
		detail = "+%d%s %s at 3"%[chips.EXTRA[i],gear.UNITS[stat],gear.STATS[stat].to_lower()]
	else:
		detail = "%s in gates at 6"%chips.SPECIALS[i]
	var tally = "%d → %d"%[count,fitted] if count!=fitted else str(count)
	return "%s    %s    /    %s"%[chips.NAMES[i],tally,detail]

static func chip_line(h,part,current):
	var line = chip_note(h.a.gear,part,current)
	var size = 17
	while size>14 and h.bold.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>421:
		size -= 1
	Gear.Loadouts.icon(h,part.chip,Vector2(172,678),25)
	h.label(191,684,line,size,Gear.Loadouts.COLOR[part.chip].lightened(.23),true)

static func lock_icon(h,p):
	h.draw_circle(p,9,h.INK)
	h.draw_arc(p+Vector2.UP,3.5,PI,TAU,12,h.GOLD,2,true)
	h.box(p.x-5,p.y-1,10,7,h.GOLD)
	h.box(p.x-1,p.y+1,2,3,h.INK)

static func progress(h,part):
	var gear = h.a.gear
	var xp = "MAX" if part.level==gear.MAX_LEVEL else "%d/%d XP"%[part.xp,gear.need(part)]
	var text = "%s   /   Lv %d   /   %s"%[gear.RARITY[part.tier],part.level,xp]
	var reason = protection(gear,part)
	if reason=="Chip fitted":
		reason = Gear.Loadouts.NAMES[part.chip]+" chip"
	var end = 606
	if reason!="":
		h.right(end,591,reason,16,h.GOLD,true)
		end -= ceili(h.bold.get_string_size(reason,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x)+15
		lock_icon(h,Vector2(end,585))
		end -= 16
	var size = 17
	while size>13 and h.font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>end-268:
		size -= 1
	h.label(268,591,text,size,h.SILVER)

func empty(h):
	return port>=0 and h.selected<0

func select(h,i):
	# Direct selection, including a jump to a new find, takes priority.
	if port>=0 and i>=0:
		var part = h.a.gear.at(h.address(i))
		if not part or part.slot!=h.a.gear.mount_type(port):
			port = -1

func sync(h):
	if port<0:
		return
	var available = h.a.gear.alternatives(port)
	if h.address(h.selected) in available:
		return
	# A sale can cause a queued reward to land in the vacated slot. Move
	# forward to another match without wiping the sale/delivery message.
	var next = index_of(available.front()) if available else -1
	for address in available:
		if index_of(address)>h.selected:
			next = index_of(address)
			break
	h.selected = next
	h.selling = false

func focus(h,target):
	var gear = h.a.gear
	if h.selected>=0:
		previous = h.selected
	port = target
	if port in [Gear.SUPPORT,Gear.SUPPORT+1]:
		h.right_wing = port==Gear.SUPPORT+1
	var available = gear.alternatives(port)
	if not available:
		h.choose(-1)
	elif h.address(h.selected) in available:
		h.choose(h.selected)
	else:
		h.choose(index_of(available.front()))

func toggle(h):
	var gear = h.a.gear
	if port>=0:
		port = -1
		h.choose(h.selected if h.selected>=0 else previous)
	else:
		var part = gear.at(h.address(h.selected))
		focus(h,h.destination(part) if part else PORTS[0])

func cycle(h,step):
	var available = h.a.gear.alternatives(port)
	if available.size()>1:
		var index = available.find(h.address(h.selected))
		h.choose(index_of(available[posmod(index+step,available.size())]))

func key(h,code):
	if code==KEY_F:
		toggle(h)
	elif port<0:
		return false
	elif code in [KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D]:
		var step = -1 if code in [KEY_LEFT,KEY_A] else 1
		focus(h,PORTS[posmod(PORTS.find(port)+step,PORTS.size())])
	elif code in [KEY_UP,KEY_W,KEY_DOWN,KEY_S]:
		cycle(h,-1 if code in [KEY_UP,KEY_W] else 1)
	elif code==KEY_Q and port in [Gear.SUPPORT,Gear.SUPPORT+1]:
		focus(h,Gear.SUPPORT+int(port==Gear.SUPPORT))
	else:
		return false
	return true

func click(h,p):
	if TOGGLE.has_point(p):
		toggle(h)
		return true
	if port>=0 and (PREV.has_point(p) or NEXT.has_point(p)):
		cycle(h,-1 if PREV.has_point(p) else 1)
		return true
	for i in PORTS.size():
		if tile(i).has_point(p):
			if PORTS[i]==port:
				cycle(h,1)
			else:
				focus(h,PORTS[i])
			return true
	return false

func header(h,hover,counts):
	var pad = h.a.controller
	h.button(TOGGLE,("All parts" if port>=0 else "Mounts")+("    [RT]" if pad else "    [F]"))
	if port>=0:
		h.draw_rect(TOGGLE,h.AQUA,false,1.5)
	var first = "Choose a fitted part"
	var second = "Numbers show spares in both bays"
	if hover>=0:
		var address = PORTS[hover]
		var part = h.a.gear.at(address)
		var count = counts[h.a.gear.mount_type(address)]
		first = h.a.gear.title(part) if part else "Empty "+TITLES[hover].to_lower()
		second = ("Lv %d    /    "%part.level if part else "")+("%d replacement"%count)+("s" if count!=1 else "")
		if part and part.has("chip"):
			var tally = Gear.Loadouts.counts(h.a.gear.equipped+h.a.gear.supports)[part.chip]
			second += "   /   %s ×%d"%[Gear.Loadouts.NAMES[part.chip],tally]
	elif port>=0:
		first = "D-pad left / right    Switch mount" if pad else "A / D    Switch mount"
		second = "D-pad up / down    Compare parts" if pad else "W / S    Compare parts"
	elif pad:
		first = "RT    Focus a ship mount"
	if not pad and hover<0:
		for i in 64:
			var rect = h.row(i)
			if not rect.has_point(h.a.mouse):
				continue
			var part = h.a.gear.at(h.address(i))
			if part:
				var reason = protection(h.a.gear,part)
				if reason!="":
					first = h.a.gear.title(part)
					if part.has("chip"):
						reason = Gear.Loadouts.NAMES[part.chip]+" chip"
					second = reason+"    /    Protected from sale"
			break
	h.label(650,136,first,17,h.ICE,true)
	h.label(650,158,second,16,h.SILVER)

func installed(h,i,count,hot,related):
	var rect = tile(i)
	var active = port==PORTS[i]
	var item = h.a.gear.at(PORTS[i])
	var bg = Color("133a4d") if active else Color("1a344a") if hot else h.PANEL
	var edge = h.ICE if hot else h.AQUA if active else h.STEEL if count else h.LINE
	h.cut_panel(rect,edge,6)
	h.cut_panel(rect.grow(-2 if active else -1),bg,5)
	var p = rect.position
	if item:
		h.icon(item,p+Vector2(33,21),36)
		if item.has("chip"):
			Gear.Loadouts.icon(h,item.chip,p+Vector2(13,29),21)
	else:
		h.ring(p.x+33,p.y+21,12,h.STEEL,1.5)
		h.middle(p.x+33,p.y+27,"+",18,h.SILVER)
	h.right(rect.end.x-8,p.y+22,count,16,h.AQUA if count else h.DIM,true)
	var size = 14 if h.bold.get_string_size(TITLES[i],HORIZONTAL_ALIGNMENT_LEFT,-1,15).x>72 else 15
	h.middle(rect.get_center().x,p.y+54,TITLES[i],size,h.ICE if count or active or hot else h.SILVER,true)
	if active or related:
		h.box(p.x+9,rect.end.y-3,63,3,h.AQUA)

func highlight(h,items):
	var wanted = h.a.gear.mount_type(port)
	for i in items.size():
		var part = items[i]
		if not part:
			continue
		var r = h.row(i)
		if part.slot!=wanted:
			h.draw_rect(r,Color("04101dbb"))
		else:
			if i==h.selected:
				h.draw_rect(r.grow(2),h.GOLD,false,3)
			else:
				h.draw_rect(r.grow(-1),h.AQUA,false,2)
			var rarity = Gear.Bio.BIO if Gear.Bio.alien(part) else Color(Gear.COLORS[part.tier])
			h.box(r.position.x+6,r.end.y-5,r.size.x-12,4,rarity)

func summary(h,current):
	var gear = h.a.gear
	if port<0:
		if current:
			h.caption(160,519,TITLES[PORTS.find(h.destination(current))].to_upper(),18,h.AQUA)
			h.caption(316,519,location(h.selected),18,h.SILVER)
		return
	var available = gear.alternatives(port)
	var count = available.size()
	h.caption(160,519,TITLES[PORTS.find(port)].to_upper(),18,h.AQUA)
	if count:
		h.label(293,519,"%d / %d"%[available.find(h.address(h.selected))+1,count],17,h.ICE,true)
		h.caption(396,519,location(h.selected),18,h.GOLD)
	else:
		h.label(293,519,"No replacements",17,h.SILVER)
	for arrow in [PREV,NEXT]:
		var hot = not h.a.controller and arrow.has_point(h.a.mouse) and count>1
		h.frame(arrow,Color("1b3549") if hot else h.PANEL,h.AQUA if hot else h.LINE)
		h.chevron(arrow.get_center(),h.ICE if count>1 else h.STEEL,.93,-1 if arrow==PREV else 1)
	if not count:
		var fitted = gear.at(port)
		if fitted:
			h.icon(fitted,Vector2(208,579),80)
			if fitted.has("chip"):
				Gear.Loadouts.icon(h,fitted.chip,Vector2(233,603),28)
			h.label(268,564,gear.title(fitted),23,Color(gear.COLORS[fitted.tier]),true)
			h.label(268,597,"Fitted    /    Lv %d"%fitted.level,17,h.SILVER)
		else:
			h.label(160,576,"Empty mount",22,h.ICE,true)
		h.caption(628,511,"CURRENT EFFECT" if fitted else "FIND A REPLACEMENT",18,h.AQUA)
		var hint = "Choose a mount with spare parts to compare them."
		if fitted:
			hint = h.Fit.feature(h.Fit.project(gear,fitted,port))
		h.label(628,549,hint,18,h.GOLD if fitted else h.ICE)
		h.label(628,582,"The Outfitter at Breakwater sells parts for every mount.",17,h.SILVER)
		if fitted:
			var shortcut = "[RS]" if h.a.controller else "[O]"
			h.label(628,616,"Inspect the fitted part in Outfit    "+shortcut,17,h.AQUA,true)

func draw(h):
	var gear = h.a.gear
	var items = gear.cargo+gear.reserve
	var counts = []
	counts.resize(Gear.SLOTS.size())
	counts.fill(0)
	for part in items:
		if part:
			counts[part.slot] += 1
	var current = gear.at(h.address(h.selected))
	var related = h.destination(current) if current and port<0 else -1
	var hover = -1
	for i in PORTS.size():
		if not h.a.controller and tile(i).has_point(h.a.mouse):
			hover = i
		installed(h,i,counts[gear.mount_type(PORTS[i])],i==hover,PORTS[i]==related)
	header(h,hover,counts)
	if port>=0:
		highlight(h,items)
	summary(h,current)
