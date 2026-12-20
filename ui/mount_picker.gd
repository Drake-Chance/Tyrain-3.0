extends RefCounted

const Gear = preload("res://gear.gd")
const Hardware = preload("res://world/hardware.gd")
const MODEL = Rect2(245,166,362,282)
const LIST = Rect2(1070,435,118,27)
const HEADER = Rect2(850,110,539,51)
const PREV_PAGE = Rect2(850,111,45,46)
const NEXT_PAGE = Rect2(1343,111,45,46)
const ROWS = 5
const NEXT = Rect2(1193,435,100,27)
const CLEAR = Rect2(1298,435,90,27)
var port = -1
var wing = -1
var listed = false

func reset():
	port = -1
	wing = -1
	listed = false

func show_all(g):
	# Removing the highlight must not silently redirect the Equip button.
	if port in [Gear.SUPPORT,Gear.SUPPORT+1] and not g.gear.mounted(g.selected):
		wing = port
	port = -1
	listed = false

func target(g,item):
	if matches(g.gear,item):
		return port
	if wing>=0 and item.slot==8 and is_same(item,g.gear.at(g.selected)):
		return wing
	return g.gear.destination(item)

static func origin(g):
	return Vector2(427,317 if g.options.values.reduced_motion else 317+4*sin(g.clock*1.8))

# The same physical anchors drive the equipment, installation and hit targets.
# A narrow item still needs a usable target at the default window size.
func pick_model(g,p):
	if not MODEL.has_point(p):
		return -1
	var center = origin(g)
	var scale_factor = .79*Gear.Hull.SPAN[g.gear.airframe]
	var picked = -1
	var closest = INF
	for i in Gear.Loadouts.MOUNTS.size():
		var size = Hardware.SIZES[i]*scale_factor*.5+Vector2(6,5)
		size = size.max(Vector2(16,16))
		for side in [-1,1] if Hardware.paired(i) else [1]:
			var delta = p-g.refit.anchor(g,center,i,side)
			if (delta/size).length_squared()<=1.0 and delta.length_squared()<closest:
				picked = Gear.Loadouts.MOUNTS[i]
				closest = delta.length_squared()
	return picked

func matches(gear,item):
	return port>=0 and item!=null and item.slot==gear.mount_type(port)

func select(g,address):
	var wanted = address if g.gear.mounted(address) else port if matches(g.gear,g.gear.at(address)) else -1
	var keep_list = listed and port==wanted and not g.gear.mounted(address)
	g.selected = address
	port = wanted
	listed = keep_list
	if listed:
		g.bay = int(address>=Gear.RESERVE)
	g.held = -1
	g.confirm = false
	g.bulk = false
	g.toast_time = 0

# The list is a view of the two bays, ordered by storage address. Only the
# actual inventory is mutable. A row always resolves back to an exact copy.
func toggle_list(g):
	if listed:
		listed = false
		g.sfx("tick")
		return
	var items = g.gear.alternatives(port)
	if not items:
		return
	if g.selected not in items:
		cycle(g,1)
	else:
		g.sfx("tick")
	listed = true

static func page(items,selected):
	return maxi(0,items.find(selected))/ROWS

static func row(n):
	return Rect2(850,165+(n%ROWS)*54,538,50)

func row_at(g,p):
	var items = g.gear.alternatives(port)
	var start = page(items,g.selected)*ROWS
	for i in range(start,mini(start+ROWS,items.size())):
		if row(i).has_point(p):
			return items[i]
	return -1

func turn_page(g,step):
	var items = g.gear.alternatives(port)
	if items.size()<=ROWS:
		return
	var pages = ceili(float(items.size())/ROWS)
	var next = posmod(page(items,g.selected)+step,pages)
	select(g,items[next*ROWS])
	g.sfx("tick")

func list_header(g,p):
	if PREV_PAGE.has_point(p) or NEXT_PAGE.has_point(p):
		turn_page(g,-1 if PREV_PAGE.has_point(p) else 1)

func delta(g,address):
	var i = Gear.Loadouts.MOUNTS.find(port)
	var parts = g.gear.equipped+g.gear.supports
	var old = g.comparison.totals(parts)
	parts[i] = g.gear.at(address)
	var proposal = g.comparison.totals(parts)
	var changes = []
	for stat in old.size():
		changes.append(proposal[stat]-old[stat])
	return changes

func draw_list(g,items,hover):
	var index = page(items,g.selected)
	var pages = ceili(float(items.size())/ROWS)
	var mount = Gear.Loadouts.MOUNTS.find(port)
	var stat = g.gear.mount_type(port)
	g.frame(HEADER,g.PANEL,g.LINE)
	if pages>1:
		g.button(PREV_PAGE,"‹")
		g.button(NEXT_PAGE,"›")
	var hint = "Both bays    /    %d of %d"%[index+1,pages] if pages>1 else "Cargo + Reserve"
	g.label(912,141,hint,17,g.ICE,true)
	g.right(1325,141,Gear.STATS[stat]+" change",16,g.SILVER,true)
	g.box(850,164,538,267,Color("071321e6"))
	var start = index*ROWS
	for i in range(start,mini(start+ROWS,items.size())):
		var address = items[i]
		var part = g.gear.at(address)
		var r = row(i)
		var y = r.position.y
		var hot = address==g.selected
		var over = address==hover and not g.controls.keyboard_focus
		var color = Gear.Bio.BIO if Gear.Bio.alien(part) else Color(Gear.COLORS[part.tier])
		g.frame(r,Color("18374e") if hot or over else g.PANEL,g.ICE if over else g.AQUA if hot else g.LINE)
		g.box(850,y,4,50,color)
		g.icon(part,Vector2(880,y+25),45,color)
		g.label(910,y+21,g.gear.title(part),18,color,true)
		var where = "Reserve %02d"%(address-Gear.RESERVE+1) if address>=Gear.RESERVE else "Cargo %02d"%(address+1)
		var flags = "    •    Pinned" if g.gear.protected_item(part) else ""
		if g.gear.builds.holds(part):
			flags += "    •    Saved"
		g.label(910,y+41,where+"    •    Lv. %d"%part.level+flags,14,g.SILVER,true)
		if part.has("chip"):
			g.gear.builds.icon(g,part.chip,Vector2(1150,y+15),26)
		var changes = delta(g,address)
		var value = changes[mount]
		var ink = g.GREEN if value>0 else g.RED if value<0 else g.SILVER
		g.right(1366,y+23,("%+d"%value+Gear.UNITS[stat]) if value else "–",21,ink,true)
		var trade = -1
		for j in changes.size():
			if j!=mount and changes[j] and (trade<0 or changes[j]<0 and changes[trade]>0):
				trade = j
		if trade>=0:
			var detail = "%+d%s  %s"%[changes[trade],Gear.UNITS[trade],Gear.STATS[trade]]
			g.right(1366,y+41,detail,14,g.GREEN if changes[trade]>0 else g.RED,true)
	if items.size()-start<ROWS:
		g.middle(1119,row(items.size()).position.y+29,"Compare all changes with RB then LS" if g.controls.pad else "Press X to compare all changes",15,g.SILVER)

func switch(g,page,keyboard):
	if port>=0:
		if not keyboard:
			g.bay = page
			select(g,port)
			return
		for index in g.gear.alternatives(port):
			if int(index>=Gear.RESERVE)==page:
				g.bay = page
				select(g,index)
				return
	g.choose_bay(page)

func cycle(g,step):
	var items = g.gear.alternatives(port)
	if not items:
		return
	var index = items.find(g.selected)
	if index<0:
		# Start in the visible bay, then continue into the other one.
		var here = items.filter(func(i): return int(i>=Gear.RESERVE)==g.bay)
		if not here:
			here = items
		index = items.find(here.front() if step>0 else here.back())
	else:
		index = posmod(index+step,items.size())
	var address = items[index]
	g.bay = int(address>=Gear.RESERVE)
	select(g,address)
	g.controls.keyboard_focus = true
	g.sfx("tick")

func tab(g,index,rect,title,qty,count):
	var hot = rect.has_point(g.get_local_mouse_position())
	var color = g.AQUA if count else g.DIM
	g.frame(rect,Color("18354a") if hot or index==g.bay else g.PANEL,color if hot else g.STEEL)
	var x = rect.get_center().x
	g.middle(x,rect.position.y+17,"%s   %d/32"%[title,qty],15,g.ICE,true)
	g.middle(x,rect.position.y+34,"1 match" if count==1 else "%d matches"%count,14,color,true)

func mark(g,rect,hot):
	var color = g.ICE if hot else g.AQUA
	g.draw_rect(rect.grow(.5),g.INK,false,5)
	g.draw_rect(rect.grow(.5),color,false,2.4)
	var p = rect.get_center()
	for side in [-1,1]:
		var x = p.x+side*(rect.size.x*.5-4)
		g.draw_colored_polygon(PackedVector2Array([Vector2(x+side*4,p.y-7),Vector2(x-side*4,p.y),Vector2(x+side*4,p.y+7)]),color)

func strip(g,items):
	if port<0:
		g.caption(851,456,"SELECT A MOUNT TO HIGHLIGHT MATCHING PARTS",16,g.SILVER)
		return
	var title = g.yard.mount_title(Gear.Loadouts.MOUNTS.find(port))
	var text = "%s    /    No spares in either bay"%title
	var index = items.find(g.selected)
	if index>=0:
		text = "%s    /    %d of %d"%[title,index+1,items.size()]
	elif items:
		text = "%s    /    %d available"%[title,items.size()]
	g.box(850,435,538,27,g.INK)
	g.label(858,454,text,16,g.AQUA if items else g.SILVER,true)
	if items:
		var action = "Grid" if listed else "List"
		var pad_hint = "  [RS up]" if listed else "  [RS down]"
		g.button(LIST,action+(pad_hint if g.controls.pad else "  [Space]"),listed)
		g.button(NEXT,"Next  [RS]" if g.controls.pad else "Next fit")
	g.button(CLEAR,"Show all")
