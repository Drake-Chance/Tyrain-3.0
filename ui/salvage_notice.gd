extends RefCounted

# The item itself is the receipt. Array indices and names change during
# sorting and several drops can be identical except for which one is new.
const Gear = preload("res://gear.gd")
const Fit = preload("res://ui/fit_preview.gd")
const AREA = Rect2(930,623,486,110)
const CHECK = Rect2(1292,632,114,39)
var drop = null
var queued = false
var growth = null
var from_level = 0
var trained = 0
var left = 0.0
var duration = 0.0
var obscured = 0.0

func clear():
	drop = null
	queued = false
	growth = null
	from_level = 0
	trained = 0
	left = 0
	obscured = 0

static func score(item):
	if Gear.Foundry.fitted(item): return 6
	if item.has("freight"): return 6
	if item.has("bounty"): return 6
	if Gear.Bio.alien(item): return 5
	if item.has("signature") or item.has("relic"): return 4
	return item.tier

func receive(item,waiting):
	if drop and score(drop)>score(item) and left>1:
		return
	drop = item
	queued = waiting
	duration = 4.7 if score(item)>=2 else 2.4
	left = duration
	obscured = 0

static func milestone(item,before):
	if item.level==10:
		return 3
	if item.slot<2 and (item.level-1)/3>(before-1)/3:
		return 2
	return 1 if item.slot<2 else 0

func promotion(part,before):
	trained += 1
	if not growth or milestone(part,before)>milestone(growth,from_level):
		growth = part
		from_level = before
	if not drop:
		duration = 3.4
		left = duration

func advance(a,dt):
	if left<=0:
		return
	left = maxf(0,left-dt)
	if left<=0:
		if drop and growth:
			drop = null
			queued = false
			duration = 3.4
			left = duration
		else:
			clear()
			return
	# Give an incoming projectile or charging ship the screen space.
	obscured = maxf(0,obscured-dt)
	var space = AREA.grow(22)
	var offset = a.offset()
	for b in a.run.rounds:
		if b.bad and space.has_point(b.pos+offset):
			obscured = .35
			return
	for e in a.run.enemies:
		if e.engaged and space.grow(e.radius).has_point(e.pos+offset):
			obscured = .35
			return

func inspect(gear):
	if not drop or queued or left<=0 or obscured>0:
		return -1
	var address = gear.locate(drop)
	if address<0 or gear.mounted(address):
		return -1
	return address if address<Gear.CAPACITY else address-Gear.RESERVE+Gear.CAPACITY

func training(gear):
	if not growth or drop or left<=0 or obscured>0:
		return -1
	var mounted = gear.locate(growth)
	return mounted if gear.mounted(mounted) else -1

func socket_opened():
	return growth and from_level<4 and growth.level==4

func bonus(gear):
	if growth.level==10:
		return "Choose a mastery    /    First choice free"
	if milestone(growth,from_level)==2:
		return Gear.pattern(growth)
	var previous = growth.duplicate()
	previous.level = from_level
	var stat = growth.slot
	return "%+d%s %s    /    Level %d"%[gear.power(growth)-gear.power(previous),Gear.UNITS[stat],Gear.STATS[stat],growth.level]

func detail(gear):
	if queued:
		return "Queued    /    Free a slot in either bay"
	if drop.has("affix") and not Gear.Bio.alien(drop):
		return Gear.Affix.detail(drop)
	var preview = Fit.project(gear,drop,gear.destination(drop))
	if drop.tier==3 or not preview.changes:
		return Fit.feature(preview)
	var values = []
	for change in preview.changes:
		var i = change[0]
		values.append("%+d%s %s"%[change[2]-change[1],Gear.UNITS[i],Gear.STATS[i]])
		if values.size()==2:
			break
	return "     ".join(values)

func draw(h):
	if left<=0 or obscured>0 or not (drop or growth):
		return Rect2()
	var a = h.a
	var gear = a.gear
	var part = drop if drop else growth
	var tint = Color(Gear.COLORS[part.tier]) if drop else h.GREEN
	var label = Gear.RARITY[part.tier].to_upper() if drop else "LEVEL UP"
	if drop and Gear.Foundry.fitted(part):
		tint = Gear.Foundry.TINT
		label = "FOUNDRY"
	elif drop and part.has("freight"):
		tint = h.GOLD
		label = "CONVOY"
	elif drop and part.has("bounty"):
		tint = h.GOLD
		label = "BOUNTY"
	elif drop and Gear.Bio.alien(part):
		tint = h.GREEN
		label = "LIVING"
	var kind = Gear.SLOTS[part.slot].to_upper()
	var head = label+"    /    "+kind
	if not drop and trained>1:
		head = "LEVEL UP    /    %d PARTS"%trained
	var socket = not drop and socket_opened()
	if socket:
		head = "SOCKETS OPEN" if trained>1 else "SOCKET OPEN"
		tint = h.AQUA
	var time = 1.0 if a.options.values.reduced_motion else smoothstep(0,.2,duration-left)
	var x = AREA.position.x
	var y = AREA.position.y
	var pos = Vector2(x+57,y+53)
	h.cut_panel(AREA,Color("041320ed"),12)
	h.line(x,y,x,y+86,tint,3)
	h.line(x,y,x+time*145,y,tint,2)
	h.line(x+18,y+108,x+18+(AREA.size.x-18)*left/duration,y+108,Color(tint,.48),2)
	h.draw_circle(pos,42,Color(tint,.07))
	h.draw_arc(pos,42,.36,PI*1.9*time+.36,52,Color(tint,.65),1.7,true)
	h.icon(part,pos,64+time*12)
	h.caption(x+112,y+30,head,17,tint)
	h.label(x+112,y+61,gear.title(part)+"   Lv %d"%part.level,23,h.ICE,true)
	var body = detail(gear) if drop else bonus(gear)
	if socket:
		body = "Fit two weapon colors to trigger a link."
	var size = 17
	while size>13 and h.font.get_string_size(body,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>360:
		size -= 1
	h.label(x+112,y+90,body,size,h.SILVER)
	if drop and not queued:
		h.button(CHECK,"Inspect  [Y]" if a.controller else "Inspect  [I]")
	elif not drop:
		h.button(CHECK,("Chips" if socket else "Upgrade")+("  [Y]" if a.controller else "  [I]"))
	return AREA
