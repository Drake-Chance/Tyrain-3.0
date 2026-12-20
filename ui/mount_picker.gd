extends RefCounted

const Gear = preload("res://gear.gd")
const Hardware = preload("res://world/hardware.gd")
const MODEL = Rect2(245,166,362,282)
const NEXT = Rect2(1193,435,100,27)
const CLEAR = Rect2(1298,435,90,27)
var port = -1
var wing = -1

func reset():
	port = -1
	wing = -1

func show_all(g):
	# Removing the highlight must not silently redirect the Equip button.
	if port in [Gear.SUPPORT,Gear.SUPPORT+1] and not g.gear.mounted(g.selected):
		wing = port
	port = -1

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
	g.selected = address
	port = wanted
	g.held = -1
	g.confirm = false
	g.bulk = false
	g.toast_time = 0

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
		text = "%s    /    Match %d of %d"%[title,index+1,items.size()]
	elif items:
		text = "%s    /    %d available"%[title,items.size()]
	g.box(850,435,538,27,g.INK)
	g.label(858,454,text,16,g.AQUA if items else g.SILVER,true)
	if items:
		g.button(NEXT,"Next  [RS]" if g.controls.pad else "Next fit")
	g.button(CLEAR,"Show all")
