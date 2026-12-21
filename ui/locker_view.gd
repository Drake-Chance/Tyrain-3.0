extends RefCounted

const Grid = preload("res://ui/parts_grid.gd")
const Gear = preload("res://gear.gd")
const REWARD = Color("ffca76")
const FILTER = ["Auto-salvage off","Salvage common","Salvage common and rare"]

static func action(h,s,r,title,enabled=true,primary=false):
	var focus = s.cursor==r
	h.action(r,title,primary,enabled,focus)
	if focus and not r.has_point(h.mouse):
		Grid.bracket(h,r.grow(-3),h.INK if primary and enabled else h.AQUA)

static func selector(h,s,r,value,active):
	action(h,s,r,"")
	var p = r.get_center()
	var ink = h.AQUA if active else h.ICE
	var size = 16
	while size>13 and h.bold.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>r.size.x-46:
		size -= 1
	h.middle(p.x,p.y+size*.35,value,size,ink,true)
	h.chevron(Vector2(r.position.x+15,p.y),h.AQUA,.7,-1)
	h.chevron(Vector2(r.end.x-15,p.y),h.AQUA,.7)

static func filters(h,s,count):
	var mount = "All mounts" if s.mount<0 else Gear.SLOTS[s.mount]
	var rarity = "All rarities" if s.tier<0 else Gear.RARITY[s.tier]
	var title = ["Both bays","Cargo","Stash"][s.bay+1]
	var amount = count if s.bay<0 else 32-(h.gear.cargo if not s.bay else h.gear.reserve).count(null)
	selector(h,s,s.MOUNT,h.short(mount,"Tab","LB"),s.mount>=0)
	selector(h,s,s.RARITY,h.short(rarity,"C","RB"),s.tier>=0)
	selector(h,s,s.BAY,"%s   %d / %d"%[title,amount,64 if s.bay<0 else 32],s.bay>=0)
	action(h,s,s.RESET,"Reset",s.mount>=0 or s.tier>=0 or s.bay>=0)
	action(h,s,s.SORT,h.short("Sort bays","S",""),count>0)

static func tile(h,s,index,i,over):
	var r = s.cell(i)
	var p = r.get_center()
	var item = h.gear.at(index)
	var active = s.focus==i
	var matched = item and item.slot==h.gear.mount_type(h.port)
	Grid.tile(h,r,item,active,over,matched,Grid.recent(h.gear,item),false)
	if not item:
		return
	if s.marked.has(index):
		h.draw_rect(r.grow(-2),Color("ff9c3828"))
		var center = r.position+Vector2(r.size.x-10,10)
		h.draw_circle(center,10,h.INK)
		h.draw_circle(center,8,h.ORANGE)
		h.draw_polyline(PackedVector2Array([center+Vector2(-4,0),center+Vector2(-1,3),center+Vector2(5,-4)]),h.INK,2.3,true)
	elif not h.gear.protected_item(item) and s.protected_reason(item)!="":
		Grid.pin(h,p+Vector2(15,-14))

static func grid(h,s,count):
	h.corner(s.HOLD)
	if not s.display:
		var center = s.HOLD.get_center()
		for j in 3:
			var rect = Rect2(center+Vector2(-29,-86+j*17),Vector2(58,12))
			h.cut_panel(rect,h.STEEL if j<2 else h.AQUA,3)
			h.box(rect.position.x+7,rect.position.y+4,14,3,h.INK)
		h.middle(center.x,center.y+8,"No matching parts" if count else "Both bays are empty",22,h.ICE,true)
		h.middle(center.x,center.y+40,"Reset the filters to show all spares." if count else "Recovered parts go to Cargo first.",17,h.SILVER)
		return -1
	var hover = -1
	for i in 64:
		var r = s.cell(i)
		if i>=s.display.size():
			Grid.tile(h,r,null,false,false,false,false)
			continue
		var index = s.display[i]
		var hot = r.has_point(h.mouse)
		if hot:
			hover = index
		tile(h,s,index,i,hot)
	return hover

static func preview(h,item):
	if not item:
		return
	if item.slot==h.gear.mount_type(h.port):
		h.propose(item)
		return
	# Hovering a different mount previews that fitting only. Selection,
	# wing preference and saved build references stay untouched.
	var items = h.gear.equipped+h.gear.supports
	h.pin = h.gear.destination(item)
	items[Gear.Loadouts.MOUNTS.find(h.pin)] = item
	h.project(items)

static func details(h,s,hover):
	var id = s.address()
	var index = hover if hover>=0 else id
	var item = h.gear.at(index)
	h.corner(s.DETAIL)
	if item:
		preview(h,item)
		var tint = Color(Gear.COLORS[item.tier])
		var p = Vector2(1042,296)
		h.halo(p,52,Color(tint,.35))
		h.ring(p.x,p.y,43,Color(tint,.42),1.5)
		for edge in 4:
			var a = edge*PI*.5
			h.draw_arc(p,46,a-.18,a+.18,12,tint,2,true)
		h.icon(item,p,84)
		if item.has("chip"):
			Gear.Loadouts.icon(h,item.chip,p+Vector2(31,32),27)
		var bay = "Stash" if index>=Gear.RESERVE else "Cargo"
		var slot = h.index_of(index)%32+1
		h.fit_text(1102,265,h.gear.title(item),300,23,tint,true)
		h.fit_text(1102,290,"%s %02d   /   %s   /   Lv %d"%[bay,slot,Gear.SLOTS[item.slot],item.level],300,17,h.ICE)
		h.fit_text(1102,314,"%s    +%d%s %s"%[Gear.RARITY[item.tier],h.gear.power(item),Gear.UNITS[item.slot],Gear.STATS[item.slot]],300,16,h.SILVER)
		var reason = s.protected_reason(item)
		var marked = s.marked.has(index)
		var verb = "Marked" if marked else "Salvage"
		if hover>=0:
			verb = "Right-click to unmark" if marked else "Right-click to mark"
		var text = reason+"   /   Protected" if reason else verb+"   +%d scrap"%h.gear.price(item)
		h.fit_text(1102,338,text,300,16,h.AQUA if reason else REWARD,true)
	else:
		h.middle(1200,286,"No spare selected",20,h.ICE,true)
		h.middle(1200,316,"Select a part to see its value and protection.",16,h.SILVER)
	if hover>=0 and hover!=id:
		# A different hold or protection state may be under the pointer.
		# Never show the picked roll's transfer or recovery action here.
		h.line(997,354,1403,354,h.STEEL)
		h.caption(997,384,"PREVIEW",16,h.AQUA)
		h.fit_text(1094,384,"Click the tile to select this part.",302,17,h.SILVER)
		return
	var selected = h.gear.at(id)
	var transfer = "To Cargo" if id>=Gear.RESERVE else "To Stash"
	action(h,s,s.OPEN,h.short("Review","E","X"),selected!=null)
	action(h,s,s.MOVE,h.short(transfer,"T",""),selected!=null)
	if s.may_recover(selected):
		action(h,s,s.RECOVER,h.short("Recover","U","RS"))
	else:
		var title = "Unmark" if s.marked.has(id) else "Mark"
		if not s.cursor or s.cursor==s.MARK:
			title = h.short(title,"Enter","A")
		action(h,s,s.MARK,title,selected!=null and not s.protected_reason(selected))

static func salvage(h,s):
	h.corner(s.BULK)
	var n = s.marked.size()
	var hidden = s.hidden()
	var waiting = h.gear.pending_rewards.size()
	var confirming = h.confirmation.begins_with("storage/")
	h.label(997,454,"Salvage",21,h.ICE,true)
	if waiting:
		h.right(1403,454,"%d queued for delivery"%waiting,16,REWARD,true)
	else:
		h.right(1403,454,"%d shown"%s.display.size(),16,h.SILVER)
	h.fit_text(997,478,"Pinned, socketed, saved and legendary parts stay safe.",406,16,h.SILVER)
	h.fit_text(997,501,"Mark Lv 1 selects visible common and rare parts.",406,16,h.SILVER)
	var ready = s.groupable().size()
	var group = "Mark Lv 1"+("  (%d)"%ready if ready else "")
	action(h,s,s.GROUP,h.short(group,"G","Y"),ready>0)
	action(h,s,s.CLEAR,h.short("Cancel" if confirming else "Clear marks","X",""),n>0)
	var count = "%d marked"%n
	if hidden:
		count += "    /    %d hidden"%hidden
	h.label(997,582,count,17,REWARD if hidden else h.ICE,true)
	h.right(1403,582,"+%d scrap"%s.total(),18,REWARD if n else h.SILVER,true)
	var label = "Confirm salvage" if confirming else "Salvage marked"
	if not h.home():
		label = "Return to port to salvage"
	else:
		label = h.short(label,"Del","")
	action(h,s,s.ACTION,label,h.home() and n>0,true)

static func orders(h,s):
	var dirty = s.dirty()
	var armed = h.confirmation.begins_with("orders/")
	h.corner(s.RULES)
	h.label(551,698,"Pickup rules",21,h.ICE,true)
	h.label(708,697,"Priority gives one mount more drops and skips auto-salvage.",16,h.SILVER)
	if dirty:
		h.right(1403,697,"Apply to confirm" if armed else "Unsaved changes",16,REWARD,true)
	var title = "No priority" if s.choice<0 else "Priority   "+Gear.SLOTS[s.choice]
	selector(h,s,s.PRIORITY,h.short(title,"L","LS"),s.choice>=0)
	selector(h,s,s.AUTO,h.short(FILTER[s.rule],"1–3",""),s.rule>0)
	action(h,s,s.UNDO,"Revert",dirty)
	action(h,s,s.APPLY,h.short("Confirm" if armed else "Apply","Space","View"),dirty,dirty)
	var info = ["Drops fill Cargo, then Stash. Full bays sell overflow or queue special rewards.",
		"New Lv 1 commons with no XP earn 12 scrap each. Stored parts stay put.",
		"New Lv 1 drops with no XP earn 12 scrap for common, 24 for rare. Stored parts stay put."][s.rule]
	h.fit_text(551,783,info,851,17,h.SILVER)

static func paint(h,s):
	var count = 64-h.gear.cargo.count(null)-h.gear.reserve.count(null)
	filters(h,s,count)
	var hover = grid(h,s,count)
	details(h,s,hover)
	salvage(h,s)
	orders(h,s)
