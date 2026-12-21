extends RefCounted

const Gear = preload("res://gear.gd")
const Dock = preload("res://ui/model_dock.gd")
const Hull = preload("res://ui/model_hull.gd")
const PORTS = Gear.Loadouts.MOUNTS
const PANEL = Rect2(22,104,499,696)
const FRAME = 11
const WIDTH = 114
const HEIGHT = 66
const AMBER = Color("ffb35a")
const ACTIVE = Color("103249")
const FACE = Color("0c1c2d")
const HOVER = Color("18344c")
const STEEL = Color("2e465e")

var viewer = preload("res://ui/model_turntable.gd").new()
var latch = preload("res://ui/model_latch.gd").new()

func enter(h):
	latch.enter(h)
	viewer.clear()
	h.Textures.request([Dock.DECK,Gear.Hull.LIVERY[h.frame_id]])

func tile(i):
	if i>=FRAME:
		return Rect2(394,718+(i-FRAME)*35,WIDTH,31)
	return Rect2(34+(i%4)*120,574+(i/4)*72,WIDTH,HEIGHT)

func point(frame,i,side=1):
	return Hull.point(frame,i,side,viewer)

func piece(frame,p):
	return Hull.piece(frame,p,viewer)

func address_at(h,p):
	if Dock.GLASS.has_point(p):
		var mount = piece(h.frame_id,p)
		if mount>=0:
			return PORTS[mount]
	for i in PORTS.size():
		if tile(i).has_point(p):
			return PORTS[i]
	return -1

func build_link(core):
	return tile(FRAME+int(core))

func click(h,p):
	if not PANEL.has_point(p):
		return false
	if viewer.click(h,p):
		return true
	var mount = address_at(h,p)
	if mount>=0:
		h.select_port(mount)
		return true
	for core in [false,true]:
		if build_link(core).has_point(p):
			h.switch("builds")
			if core:
				h.builds.computer(h)
			else:
				h.builds.airframe(h)
			return true
	return false

func key(h,code):
	if code!=KEY_V:
		return false
	viewer.cycle(h)
	return true

func counts(gear):
	var available = []
	available.resize(Gear.SLOTS.size())
	available.fill(0)
	for hold in [gear.cargo,gear.reserve]:
		for item in hold:
			if item:
				available[item.slot] += 1
	return available

func color(item):
	return Color(Gear.COLORS[item.tier])

func header(h,preview,fitted):
	var frame = h.frame_id
	var name = Gear.Hull.NAMES[frame]
	h.label(40,140,name,25,h.ICE,true)
	if not viewer.active():
		var x = 53+h.bold.get_string_size(name,HORIZONTAL_ALIGNMENT_LEFT,-1,25).x
		h.label(x,139,Gear.Hull.TYPES[frame],16,h.DIM)
	var edge = 320 if viewer.active() else 366
	if preview:
		h.cut_panel(Rect2(edge-110,118,110,29),Color("543621"),6)
		h.draw_arc(Vector2(edge-93,132),6,0,TAU,18,AMBER,1.6,true)
		h.draw_circle(Vector2(edge-93,132),2.5,AMBER,true,-1,true)
		h.caption(edge-79,138,"PREVIEW",17,AMBER)
	else:
		h.right(edge,139,"%d / 11 fitted"%fitted,16,h.SILVER,true)
	viewer.control(h)

func readout(h,i,spares):
	var item = h.candidate[i]
	var count = spares[h.gear.mount_type(PORTS[i])]
	var status = "%d spare"%count+("s" if count!=1 else "") if count else "No spares"
	var end = 502
	h.right(end,553,status,16,h.AQUA if count else h.DIM,true)
	end -= 100
	if item:
		if item.has("chip"):
			var name = Gear.Loadouts.NAMES[item.chip]
			var ink = Gear.Loadouts.COLOR[item.chip].lightened(.3)
			h.right(end,553,name,16,ink,true)
			end -= h.bold.get_string_size(name,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+14
			Gear.Loadouts.icon(h,item.chip,Vector2(end,547),23)
			end -= 24
		var next_level = h.page=="upgrade" and h.port==PORTS[i] and h.item() and h.item().level<item.level
		var text = ("Next Lv %d" if next_level else "Lv %d")%item.level
		h.right(end,553,text,16,AMBER if next_level else h.SILVER,true)
		h.fit_text(40,554,h.gear.title(item),end-(146 if next_level else 105),19,color(item),true)
	else:
		h.label(40,554,"Empty "+h.NAMES[i].to_lower(),18,h.SILVER,true)
	h.box(35,564,473,1,STEEL)

func mount_tile(h,i,count,selected,hot,proposed):
	# Tiles always show the installed hardware. The hull and its readout
	# above show the live projection from whichever tool is in use.
	var r = tile(i)
	var p = r.position
	var item = h.gear.at(PORTS[i])
	var ink = h.ICE if hot else h.AQUA if selected else STEEL
	var base = HOVER if hot else ACTIVE if selected else FACE
	h.cut_panel(r,ink,6)
	h.cut_panel(r.grow(-2 if hot or selected else -1),base,5)
	if selected:
		h.box(p.x,p.y+8,4,48,h.AQUA)
	if proposed:
		h.box(p.x+12,p.y+63,90,3,AMBER)
	var label_color = h.ICE if hot else h.AQUA if selected else h.SILVER
	h.fit_text(p.x+10,p.y+21,h.NAMES[i],96,16,label_color,true)
	var q = p+Vector2(24 if item else 22,43)
	if item:
		h.icon(item,q,37)
		if item.has("chip"):
			Gear.Loadouts.icon(h,item.chip,q+Vector2(13,10),16)
		h.label(p.x+49,p.y+49,"Lv %d"%item.level,15,color(item),true)
	else:
		Hull.socket(h,q)
		h.label(p.x+40,p.y+48,"Empty",14,h.DIM)
	if count:
		var rect = Rect2(p+Vector2(87,32),Vector2(22,23))
		h.cut_panel(rect,Color("1c4d68"),4)
		h.middle(rect.get_center().x,p.y+49,count,15,h.AQUA,true)

func build_tiles(h):
	for core in [false,true]:
		var r = build_link(core)
		var p = r.position
		var over = not h.pad and r.has_point(h.mouse)
		var preview = h.core_id!=h.gear.core if core else h.frame_id!=h.gear.airframe
		h.cut_panel(r,h.ICE if over else AMBER if preview else STEEL,5)
		h.cut_panel(r.grow(-1),HOVER if over else FACE,4)
		h.label(p.x+9,p.y+21,"Flight core" if core else "Airframe",15,h.ICE if over else h.SILVER,true)
		h.chevron(p+Vector2(101,15),AMBER if preview else h.AQUA,.65)

func proposed(h,i):
	var part = h.gear.at(PORTS[i])
	# Distinct spare items can have identical rolls. Upgrade forecasts, by
	# contrast, are copies and only change when their values differ.
	if h.page in ["parts","builds","craft"]:
		return not is_same(part,h.candidate[i])
	return part!=h.candidate[i]

func draw(h):
	viewer.sync(h)
	latch.sync(h)
	var index = PORTS.find(h.port)
	var cursor = -1 if h.pad else PORTS.find(address_at(h,h.mouse))
	if cursor<0 and h.pin!=h.port:
		cursor = PORTS.find(h.pin)
	var t = 0. if h.options.values.reduced_motion else h.clock
	h.corner(PANEL)
	Hull.paint(h,index,cursor,t)
	latch.paint(h)
	var spares = counts(h.gear)
	readout(h,index if cursor<0 else cursor,spares)
	var installed = 0
	var preview = h.frame_id!=h.gear.airframe or h.core_id!=h.gear.core
	for i in PORTS.size():
		var mount = PORTS[i]
		var item = h.gear.at(mount)
		if item:
			installed += 1
		var changed = proposed(h,i)
		preview = preview or changed
		mount_tile(h,i,spares[h.gear.mount_type(mount)],i==index,i==cursor,changed)
	build_tiles(h)
	header(h,preview,installed)
