extends RefCounted

const Grid = preload("res://ui/parts_grid.gd")
const Cards = preload("res://ui/parts_cards.gd")
const Gear = Grid.Gear
const BOUNDS = Rect2(535,178,883,622)
const FITTED = Rect2(535,178,434,179)
const CANDIDATE = Rect2(984,178,434,179)
const PREV = Rect2(1254,184,40,34)
const NEXT = Rect2(1366,184,40,34)
const WING = Rect2(730,184,100,34)
const REMOVE = Rect2(838,184,119,34)
const PIN = Rect2(535,486,123,48)
const TRANSFER = Rect2(667,486,147,48)
const SELL = Rect2(823,486,152,48)
const FIND = Rect2(984,486,201,48)
const EQUIP = Rect2(1194,486,224,48)

func enter(h):
	h.propose(h.item())

func cell(i):
	return Grid.cell(i)

func option(i):
	return Rect2(CANDIDATE.position+Vector2(9,43+43*i),Vector2(416,41))

func wing(h):
	return h.port in [Gear.SUPPORT,Gear.SUPPORT+1]

func has_recipe(h):
	return h.gear.mount_type(h.port) in [0,1,8,9]

func fresh(h):
	return h.picked() and Grid.recent(h.gear,h.item())

func remaining(h):
	return h.gear.recent.size()-int(fresh(h))

func choose(h,addr):
	if addr>=0 and h.inspect(addr):
		enter(h)
		h.g.sfx("tick")

func primary(h):
	if h.picked():
		h.equip()
	elif h.gear.alternatives(h.port):
		cycle(h,1)
	elif h.fitted():
		h.remove_part()
	elif has_recipe(h):
		h.switch("craft")
	else:
		h.notice("No matching part in Cargo or Stash.",false)

func cycle(h,step):
	var available = h.gear.alternatives(h.port)
	if not available:
		h.notice("No matching spares in Cargo or Stash.",false)
		return
	var i = available.find(h.source)
	if i<0:
		choose(h,available.front() if step>0 else available.back())
	elif available.size()>1:
		choose(h,available[posmod(i+step,available.size())])

# Horizontally the two shelves make a single 16-wide grid. Vertically
# skip empty rows, preferring the occupied slot nearest the current column.
func shelf(i):
	return int(i/8)%4*16+i%8+int(i/Gear.CAPACITY)*8

func pocket(n):
	return int(n/16)*8+n%8+int(n%16/8)*Gear.CAPACITY

func neighbor(h,code):
	var prev = code in [KEY_LEFT,KEY_UP]
	var step = -1 if prev else 1
	var i = h.index_of(h.source)
	if i<0:
		var available = h.gear.alternatives(h.port)
		if available:
			return available.back() if prev else available.front()
		for j in 64:
			var addr = h.address(63-j if prev else j)
			if h.gear.at(addr):
				return addr
		return -1
	var n = shelf(i)
	if code in [KEY_UP,KEY_DOWN]:
		for j in range(1,4):
			var row = posmod(n/16+j*step,4)
			var nearest = -1
			var distance = 16
			for x in 16:
				var addr = h.address(pocket(row*16+x))
				var drift = absi(x-n%16)
				if drift<distance and h.gear.at(addr):
					distance = drift
					nearest = addr
			if nearest>=0:
				return nearest
	for j in range(1,64):
		var addr = h.address(pocket(posmod(n+j*step,64)))
		if h.gear.at(addr):
			return addr
	return -1

func key(h,code):
	match code:
		KEY_ENTER,KEY_KP_ENTER,KEY_E:
			primary(h)
		KEY_R:
			h.remove_part()
		KEY_PAGEUP,KEY_PAGEDOWN:
			cycle(h,-1 if code==KEY_PAGEUP else 1)
		KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN:
			choose(h,neighbor(h,code))
		KEY_Q:
			if not wing(h):
				return false
			h.swap_wing()
		KEY_N,KEY_Y:
			h.next_find()
		KEY_L:
			h.pin_item()
		KEY_U,KEY_T:
			if code==KEY_U and not h.pad:
				return false
			h.transfer()
		KEY_X,KEY_SPACE:
			if code==KEY_SPACE and not h.pad:
				return false
			if h.pad and not h.picked():
				h.remove_part()
			else:
				h.sell()
		_:
			return false
	return true

func click(h,p):
	if not BOUNDS.has_point(p):
		return false
	var i = Grid.hit(p)
	if i>=0 and h.gear.at(h.address(i)):
		choose(h,h.address(i))
	elif wing(h) and WING.has_point(p):
		h.swap_wing()
	elif REMOVE.has_point(p) and h.fitted() and h.gear.alternatives(h.port):
		h.remove_part()
	elif FITTED.has_point(p):
		h.select_port(h.port,true)
	elif (PREV.has_point(p) or NEXT.has_point(p)) and h.gear.alternatives(h.port).size()>1:
		cycle(h,-1 if PREV.has_point(p) else 1)
	elif CANDIDATE.has_point(p) and not h.picked() and h.gear.alternatives(h.port):
		var choices = h.gear.alternatives(h.port)
		for n in mini(3,choices.size()):
			if option(n).has_point(p):
				choose(h,choices[n])
				return true
		cycle(h,1)
	elif PIN.has_point(p) and h.item():
		h.pin_item()
	elif TRANSFER.has_point(p) and h.picked():
		h.transfer()
	elif SELL.has_point(p) and h.picked():
		h.sell()
	elif FIND.has_point(p) and remaining(h)>0:
		h.next_find()
	elif FIND.has_point(p) and h.picked() and h.gear.alternatives(h.port).size()>1:
		cycle(h,1)
	elif EQUIP.has_point(p):
		primary(h)
	return true

func protection(gear,part):
	if gear.protected_item(part):
		return "Pinned"
	if gear.builds.holds(part):
		return "Saved build"
	if part.has("chip"):
		return "Chip fitted"
	return ""

func sell_label(h,part):
	if not h.home():
		return "Sell at port"
	var reason = protection(h.gear,part)
	if reason:
		return reason
	if h.confirmation=="sell%d"%h.source:
		return h.short("Confirm","X","View")
	return h.short("Sell +"+str(h.gear.price(part)),"X","View")

func actions(h,available):
	var gear = h.gear
	var part = h.item()
	if part:
		h.action(PIN,h.short("Unpin" if gear.protected_item(part) else "Pin","L","LS"))
	var count = remaining(h)
	if count>0:
		h.action(FIND,h.short("1 new part" if count==1 else "%d new parts"%count,"N","Y"))
	if h.picked():
		var from_stash = h.source>=Gear.RESERVE
		var full = not (gear.cargo if from_stash else gear.reserve).has(null)
		var bay = "Cargo" if from_stash else "Stash"
		var move = bay+" full" if full else h.short("To "+bay.to_lower(),"T","RS")
		h.action(TRANSFER,move,false,not full)
		h.action(SELL,sell_label(h,part),false,h.home() and gear.can_recycle(part),h.confirmation=="sell%d"%h.source)
		if count==0 and available.size()>1:
			h.action(FIND,h.short("Next spare","PgDn","RB"))
		h.action(EQUIP,h.short("Equip","Enter","A"),true)
	elif available:
		if part:
			h.fit_text(677,516,"Fitted    /    "+gear.title(part),285,17,h.SILVER)
		h.action(EQUIP,h.short("Compare","Enter","A"),true)
	elif h.fitted():
		var dest = gear.free_slot()
		var hint = "Free a slot before removing" if dest<0 else "Removal sends it to "+("Stash" if dest>=Gear.RESERVE else "Cargo")
		h.label(677,516,hint,17,h.SILVER)
		var removing = h.confirmation=="remove%d"%h.port
		var title = "Confirm removal" if removing else "Remove"
		h.action(EQUIP,h.short(title,"Enter","A"),true,dest>=0)
	elif has_recipe(h):
		h.label(550,516,"Choose a design to see its cost.",17,h.SILVER)
		h.action(EQUIP,h.short("View recipes","Enter","A"),true)
	else:
		h.fit_text(550,516,"Look for a replacement at the Outfitter in Breakwater.",415,17,h.SILVER)
		h.action(EQUIP,"Equip",false,false)

func draw(h):
	var available = h.gear.alternatives(h.port)
	h.propose(h.item())
	var hover = Grid.hit(h.mouse) if not h.pad else -1
	var pointed = h.gear.at(h.address(hover))
	# Keep the model and numbers on the actual selection. Moving over a
	# spare lights its socket and names it without changing the Equip target.
	h.pin = h.port
	if pointed and pointed.slot!=h.gear.mount_type(h.port):
		h.pin = h.gear.destination(pointed)
	Cards.draw(h,self,available)
	actions(h,available)
	Grid.draw(h,hover)
