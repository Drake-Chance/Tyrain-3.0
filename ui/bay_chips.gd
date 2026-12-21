extends RefCounted

# The socket always belongs to the installed part on the highlighted mount.
# Fitting a chip never equips a spare and previewing never edits an item.
const Fits = preload("res://world/loadouts.gd")
const Links = preload("res://world/reactions.gd")
const Special = preload("res://world/special.gd")
const Lab = preload("res://ui/synergies.gd")
const HEADER = Rect2(535,178,883,87)
const RETURNS = Rect2(1221,196,183,51)
const CHANGES = Rect2(535,477,426,234)
const LINKS = Rect2(972,477,446,234)
const FOOTER = Rect2(535,723,883,77)
const RECOVER = Rect2(551,736,219,51)
const APPLY = Rect2(1097,736,307,51)
const SHORT = ["Damage","Missiles","Crit","Fire rate","Shield","Hull","Speed","Range"]
var chip = 0
var demo = 0
var returned = false

func card(i):
	return Rect2(535+223*i,277,214,188)

func enter(h):
	h.cancel()
	demo = 0
	returned = false
	var item = h.fitted()
	if item and item.has("chip"):
		chip = item.chip
	project(h)

func pick(h,i):
	if returned or chip!=posmod(i,4):
		h.g.sfx("tick")
	chip = posmod(i,4)
	demo = 0
	returned = false
	h.cancel()
	project(h)

func attached(h):
	var item = h.fitted()
	return item.get("chip",-1) if item else -1

func spare(h):
	return h.picked() and h.gear.at(h.source).has("chip")

func project(h):
	var parts = h.gear.equipped+h.gear.supports
	var item = h.fitted()
	if not returned and item and item.level>=4 and attached(h)!=chip:
		var copy = item.duplicate()
		copy.chip = chip
		parts[Fits.MOUNTS.find(h.port)] = copy
	h.project(parts)
	return parts

func retrieve(h,address):
	var part = h.gear.at(address)
	if not part or not part.has("chip"):
		h.notice("No chip to return",false)
		return
	var name = Fits.NAMES[part.chip]
	if h.gear.builds.install(h.gear,address,-1):
		# Show the actual empty socket until the next selection. Otherwise
		# the model immediately previews the chip the pilot just removed.
		if address==h.port:
			returned = true
		h.changed(name+" returned to stock")
		project(h)
	else:
		h.notice("Unable to remove this chip",false)

func install(h):
	var gear = h.gear
	var part = h.fitted()
	if not part:
		h.switch("parts")
		if not h.picked() and gear.alternatives(h.port):
			h.select_port(h.port)
		return
	if part.level<4:
		h.source = -1
		h.switch("upgrade")
		return
	if returned:
		pick(h,chip)
		return
	if attached(h)==chip:
		h.notice(Fits.NAMES[chip]+" already fitted",false)
		return
	var paid = gear.builds.stock[chip]==0
	if paid:
		if gear.scrap<Fits.PRICE:
			h.notice("Need %d more scrap"%(Fits.PRICE-gear.scrap),false)
			return
		var title = "Spend %d scrap to build and fit %s?"%[Fits.PRICE,Fits.NAMES[chip]]
		if not h.ask("chip-%d-%d"%[h.port,chip],title):
			return
	var previous = attached(h)
	if not gear.builds.install(gear,h.port,chip):
		h.notice("Unable to fit this chip",false)
		return
	var msg = Fits.NAMES[chip]+" fitted"
	if previous>=0:
		msg += "    /    "+Fits.NAMES[previous]+" returned"
	if paid:
		msg += "    /    −%d scrap"%Fits.PRICE
	h.changed(msg)
	project(h)

func offer(n):
	return Rect2(802,598,141,34) if n==0 else Rect2(985,540+(n-1)*53,419,52)

func partner(n):
	return n-1 if n<=chip else n

# Use only the range's loaned hardware and scenario. Mirror and Stasis need
# incoming rounds, Recovery needs damage and drops. No equipment menu opens.
func try_effect(h,n):
	if not h.home():
		return
	h.cancel()
	var lab = Lab.new()
	lab.section = Lab.CHIP if n==0 else Lab.LINK
	lab.index = chip if n==0 else Links.pair(chip,partner(n))
	h.trial(lab.sample(h.g),-1,-2,-1,lab)

func click(h,p):
	for i in 4:
		if card(i).has_point(p):
			pick(h,i)
			return true
		if h.home() and offer(i).has_point(p):
			demo = i
			try_effect(h,i)
			return true
	if APPLY.has_point(p):
		install(h)
	elif RETURNS.has_point(p):
		retrieve(h,h.port)
	elif spare(h) and RECOVER.has_point(p):
		retrieve(h,h.source)
	else:
		return false
	return true

func key(h,code):
	match code:
		KEY_LEFT,KEY_RIGHT:
			pick(h,chip+(1 if code==KEY_RIGHT else -1))
		KEY_UP,KEY_DOWN,KEY_PAGEUP,KEY_PAGEDOWN:
			var step = 1 if code in [KEY_DOWN,KEY_PAGEDOWN] else -1
			if h.home() and code in [KEY_PAGEUP,KEY_PAGEDOWN]:
				demo = posmod(demo+step,4)
				h.cancel()
				h.g.sfx("tick")
			else:
				h.select_port(Fits.MOUNTS[posmod(Fits.MOUNTS.find(h.port)+step,Fits.MOUNTS.size())])
		KEY_1,KEY_2,KEY_3,KEY_4:
			pick(h,code-KEY_1)
		KEY_ENTER,KEY_KP_ENTER:
			install(h)
		KEY_Q,KEY_R:
			retrieve(h,h.port)
		KEY_Y:
			if spare(h):
				retrieve(h,h.source)
		KEY_SPACE:
			try_effect(h,demo)
		_:
			return false
	return true

func header(h):
	var part = h.fitted()
	var n = Fits.MOUNTS.find(h.port)
	var role = h.gear.SLOTS[n] if n<8 else h.gear.SUPPORT_LABELS[n-8]
	var current = attached(h)
	h.corner(HEADER)
	if part:
		h.icon(part,Vector2(583,221),65)
	else:
		h.ring(583,221,25,h.STEEL,1.5)
		h.middle(583,229,"+",24,h.DIM,true)
	var tag = "ON SHIP    /    "+role.to_upper()
	if part:
		tag += "    /    LV %d"%part.level
	h.caption(631,208,tag,17,h.AQUA)
	h.fit_text(631,241,h.gear.title(part) if part else "Empty mount",354,23,h.ICE,true)
	h.line(996,195,996,248,h.LINE)
	var state = "Empty" if part and part.level>=4 else "Opens at Lv 4"
	if current>=0:
		Fits.icon(h,current,Vector2(1045,221),57)
		state = Fits.NAMES[current]
	var x = 1081 if current>=0 else 1020
	h.caption(x,210,"SOCKET",16,h.SILVER)
	h.label(x,239,state,19,Fits.COLOR[current] if current>=0 else h.ICE,true)
	h.action(RETURNS,h.short("Return chip","R","X"),false,current>=0)

func bonus(gear,k,n):
	return "+%d%s %s"%[n,gear.UNITS[k],gear.STATS[k].to_lower()]

func option(h,i,before,after):
	var r = card(i)
	var x = r.position.x
	var y = r.position.y
	var stock = h.gear.builds.stock[i]
	var hot = not h.pad and r.has_point(h.mouse)
	var tint = Fits.COLOR[i]
	var selected = chip==i and not returned
	h.corner(r,selected)
	if hot or selected:
		h.draw_rect(r.grow(-4),Color(tint,.09 if selected else .05))
		h.box(x+6,y+1,r.size.x-12,3,tint if selected else h.STEEL)
	Fits.icon(h,i,Vector2(x+36,y+38),61)
	h.label(x+71,y+34,Fits.NAMES[i],22,tint,true)
	h.label(x+72,y+57,"%d in stock"%stock if stock else "%d scrap"%Fits.PRICE,16,h.SILVER)
	h.fit_text(x+14,y+87,bonus(h.gear,Fits.BASIC[i],Fits.AMOUNT[i])+" each",186,17,h.ICE)
	h.line(x+14,y+99,x+199,y+99,h.LINE)
	for j in 2:
		var limit = 3 if j==0 else 6
		var text = bonus(h.gear,Fits.BOOST[i],Fits.EXTRA[i]) if j==0 else Fits.SPECIALS[i]
		var ink = tint if after>=limit else h.SILVER
		h.label(x+14,y+122+j*23,str(limit)+"×",16,ink,true)
		h.fit_text(x+43,y+122+j*23,text,157,16,ink,after>=limit)
	for j in 6:
		var paint = tint if j<after else h.LINE
		if j>=after and j<before:
			paint = h.RED
		h.box(x+14+j*20,y+165,16,6,paint)
	var count = "%d fitted"%before if before==after else "%d → %d"%[before,after]
	h.right(x+200,y+174,count,16,tint if after else h.SILVER,true)

func changes(h,parts,before,tally):
	h.corner(CHANGES)
	h.label(553,508,"Ship changes",20,h.ICE,true)
	h.right(943,508,Fits.NAMES[chip],18,Fits.COLOR[chip],true)
	var old = h.gear.stats()
	var trial = h.gear.stats_for(parts)
	var n = 0
	for k in old.size():
		if trial[k]==old[k]:
			continue
		var x = 553+198*(n%2)
		var y = 543+28*(n/2)
		var suffix = h.gear.UNITS[k]
		h.label(x,y,SHORT[k],16,h.SILVER)
		h.right(x+183,y,"%d%s → %d%s"%[old[k],suffix,trial[k],suffix],16,h.GREEN if trial[k]>old[k] else h.RED,true)
		n += 1
	if not n:
		var text = "Ship totals are unchanged."
		if not h.fitted():
			text = "Equip a part here to open its socket."
		elif h.fitted().level<4:
			text = "Train this part to level 4 to fit a chip."
		elif returned:
			text = "The fitted part now has an empty socket."
		elif attached(h)==chip:
			text = "This chip is already fitted."
		h.fit_text(553,552,text,388,18,h.SILVER)
	h.line(553,590,943,590,h.LINE)
	h.label(553,620,Fits.SPECIALS[chip],19,Fits.COLOR[chip],true)
	h.right(788,620,"%d / 6 fitted"%mini(6,tally[chip]),16,h.SILVER)
	if h.home():
		h.action(offer(0),h.short("Try","Space","View") if not demo else "Try power",false,true,not demo and h.pad)
	h.fit_text(553,649,Fits.NOTES[chip],390,17,h.ICE)
	var button = "Y" if h.pad else h.g.keys.name(10)
	var guide = "In gate flights    /    [%s]    /    %d s recharge"%[button,Special.COOLDOWN]
	var color = h.SILVER
	var old_chip = attached(h)
	if old_chip>=0 and before[old_chip]>=6 and tally[old_chip]<6:
		guide = "Fitting this chip disables "+Fits.SPECIALS[old_chip]+"."
		if tally[chip]>=6:
			guide = Fits.SPECIALS[chip]+" replaces "+Fits.SPECIALS[old_chip]+"."
		color = h.ORANGE
	elif tally[chip]>=6:
		color = Fits.COLOR[chip]
	h.fit_text(553,686,guide,389,16,color,true)

func pairs(h,parts):
	var colors = Links.read(parts)
	h.corner(LINKS)
	h.label(989,508,"Gate weapon links",20,h.ICE,true)
	if h.home():
		h.right(1401,508,h.short("Trials","PgUp / PgDn","LB / RB"),16,h.SILVER)
	var tip = "Hit one target with two weapon colors within %.2f s."%Links.WINDOW
	if Fits.MOUNTS.find(h.port) not in Links.MOUNTS:
		tip = "Link chips on guns, missiles or wings to trigger these."
	h.fit_text(989,533,tip,412,16,h.SILVER)
	for n in range(1,4):
		var i = partner(n)
		var id = Links.pair(chip,i)
		var on = Links.matches(colors,id)
		var y = offer(n).position.y+23
		var color = Fits.COLOR[i]
		if h.home():
			var selected = demo==n
			if selected or (not h.pad and offer(n).has_point(h.mouse)):
				h.cut_panel(offer(n),Color(h.AQUA,.11))
			var text = h.short("Try","Space","View") if selected else "Try"
			h.right(1395,y,text,16,h.AQUA,true)
		Fits.icon(h,i,Vector2(1007,y+5),39)
		var title = Fits.NAMES[i]+"   /   "+Links.NAMES[id]+("    •    Linked" if on else "")
		h.fit_text(1034,y,title,258,17,color,true)
		h.fit_text(1034,y+21,Links.EFFECT[id],367,16,h.ICE)

func footer(h,before):
	var item = h.fitted()
	var ready = item and item.level>=4
	var can_pay = h.gear.builds.stock[chip]>0 or h.gear.scrap>=Fits.PRICE
	var enabled = not ready or (attached(h)!=chip and can_pay)
	var action = "Fit "+Fits.NAMES[chip]
	var hint = "Replacing a chip returns the old one to stock."
	if not item:
		action = "Choose a part"
		hint = "Only fitted parts can receive chips."
	elif not ready:
		action = "Upgrade part"
		hint = "Earn XP in combat or spend scrap to train this part."
	elif returned:
		enabled = true
		action = "Preview "+Fits.NAMES[chip]
		hint = "Choose a chip above to see its effect."
	elif attached(h)==chip:
		action = "Fitted"
		hint = "Return a chip for free to use it on another part."
		if before[chip]==6:
			hint = "Returning this chip disables "+Fits.SPECIALS[chip]+"."
	elif h.gear.builds.stock[chip]==0:
		var confirm = h.confirmation=="chip-%d-%d"%[h.port,chip]
		action = ("Confirm" if confirm else "Build and fit")+"   /   %d scrap"%Fits.PRICE
		if not can_pay:
			hint = "Return a chip or collect %d more scrap."%(Fits.PRICE-h.gear.scrap)
	h.corner(FOOTER)
	if spare(h):
		var other = h.gear.at(h.source)
		h.action(RECOVER,h.short("Return spare chip","Y","Y"))
		h.fit_text(786,754,h.gear.title(other),292,17,h.ICE,true)
		h.label(786,777,Fits.NAMES[other.chip]+" on spare",16,h.SILVER)
	else:
		h.fit_text(553,768,hint,522,17,h.SILVER)
	h.action(APPLY,h.short(action,"Enter","A") if enabled else action,true,enabled)

func draw(h):
	var parts = project(h)
	var before = Fits.counts(h.gear.equipped+h.gear.supports)
	var after = Fits.counts(parts)
	header(h)
	for i in 4:
		option(h,i,before[i],after[i])
	changes(h,parts,before,after)
	pairs(h,parts)
	footer(h,before)
