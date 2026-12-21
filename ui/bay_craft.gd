extends RefCounted

const Gear = preload("res://gear.gd")
const Relics = Gear.Relics
const PORTS = Gear.Loadouts.MOUNTS
const LIST = Rect2(535,235,388,565)
const CARD = Rect2(935,178,483,622)
const BUILD = Rect2(956,727,441,53)
const FIND = Rect2(956,727,172,53)
const REBUILD = Rect2(1139,727,258,53)
const WING = Rect2(826,691,80,40)
const GROUPS = ["Weapons","Support","Relics","Designs"]
const DESIGNS = 3
const FIRST = [0,9,15]
const COUNT = [9,6,10]
var designs = preload("res://ui/bay_designs.gd").new()
var group = 0
var row = 0
var quality = 2
var wing = Gear.SUPPORT
var last = [0,0,0]
var proposal
var mount = -1
var owned = []
var earned = []
var waiting = []
var revision = -1

func enter(h,keep_designs=false):
	var item = h.item()
	var slot = h.gear.mount_type(h.port)
	wing = h.port if slot==8 else h.gear.destination({"slot":8})
	review(h)
	last[2] = Relics.SLOTS.find(slot)
	if (keep_designs and group==DESIGNS) or Gear.Bio.alien(item):
		choose(h,DESIGNS,-1,false)
	elif item and item.has("relic"):
		choose(h,2,item.relic,false)
	elif slot in [0,1,8,9]:
		var idx = {0:0,1:6,8:0,9:3}[slot]
		choose(h,0 if slot<2 else 1,idx+(item.model if item else 0),false)
	else:
		choose(h,DESIGNS,-1,false)

# Save addresses, not copies, for the Locate action. Refresh on inventory
# changes, never search the whole manifest during every paint.
func review(h):
	revision = h.serial
	owned.clear()
	earned.clear()
	waiting.clear()
	for i in Relics.NAMES.size():
		owned.append(Relics.best(h.gear,i))
		earned.append(Relics.access(h.gear,i))
		waiting.append(Relics.awaiting(h.gear,i))

func recipe():
	return FIRST[group]+row

func icon_part(i):
	if group==2:
		return {"slot":Relics.SLOTS[i],"model":Relics.MODELS[i],"relic":i}
	var spec = Gear.RECIPES[FIRST[group]+i]
	return {"slot":spec[0],"model":spec[1]}

func choose(h,category,index,sound=true):
	group = posmod(category,GROUPS.size())
	if group==DESIGNS:
		designs.enter(h,self,index,sound)
		return
	row = posmod(index,COUNT[group])
	last[group] = row
	refresh(h,sound)

func refresh(h,sound=true):
	# The sample has the base power used by the firing range. Only the
	# actual paid craft draws random stats from the game's loot stream.
	proposal = icon_part(row)
	proposal.tier = 3 if group==2 else quality
	proposal.level = 1
	proposal.xp = 0
	proposal.mods = {}
	proposal.base = roundi(Gear.POWER[proposal.slot]*(1+.16*proposal.tier))
	mount = wing if proposal.slot==8 else h.gear.destination(proposal)
	h.cancel()
	project(h)
	if sound:
		h.g.sfx("tick")

func project(h):
	var slots = h.gear.equipped+h.gear.supports
	slots[PORTS.find(mount)] = proposal
	h.pin = mount
	h.project(slots)

func price():
	return Relics.PRICE if group==2 else Gear.COST[quality]

func problem(h):
	if group==DESIGNS:
		return designs.problem(h,self)
	if group==2 and not Relics.access(h.gear,row):
		return "Clear the route above to unlock this relic."
	if h.gear.free_slot()<0:
		return "Free a slot in Cargo or Stash before crafting."
	if h.gear.scrap<price():
		return "Earn %d more scrap to craft this part."%(price()-h.gear.scrap)
	return ""

func request():
	if group==DESIGNS:
		return designs.request(self)
	return "craft/%d/%d/%d/%d"%[group,row,quality,mount]

func locate(h):
	var address = Relics.best(h.gear,row)
	if address<0:
		h.notice("Free a slot in Cargo or Stash to receive this relic." if Relics.awaiting(h.gear,row) else "You don't own a copy yet.",false)
		return
	h.inspect(address,mount)
	h.switch("parts")

func build(h):
	if group==DESIGNS:
		designs.build(h,self)
		return
	var reason = problem(h)
	if reason:
		h.notice(reason,false)
		return
	var nameplate = h.gear.title(proposal)
	if not h.ask(request(),"Spend %d scrap on %s?   Confirm to craft."%[price(),nameplate]):
		return
	var address = h.gear.reproduce(row) if group==2 else h.gear.craft(recipe(),quality)
	if address<0:
		h.notice("Unable to craft this part.",false)
		return
	h.inspect(address,mount)
	h.switch("parts")
	var bay = "Cargo" if address<Gear.CAPACITY else "Stash"
	h.changed("%s ready in %s. Review the bonuses before fitting."%[nameplate,bay])

func choose_group(h,i):
	var category = posmod(i,GROUPS.size())
	choose(h,category,-1 if category==DESIGNS else last[category])

func choose_tier(h,n):
	quality = 1+posmod(n-1,3)
	refresh(h)

func switch_wing(h):
	if proposal.slot==8:
		wing = Gear.SUPPORT+int(wing==Gear.SUPPORT)
		refresh(h)

func category_rect(i):
	return Rect2(535+i*98,178,94,47)

func entry(i):
	if group==DESIGNS:
		return designs.entry(i)
	var spacing = [60,71,54][group]
	return Rect2(548,249+i*spacing,362,spacing-5)

func tier(i):
	return Rect2(956+150*(i-1),542,141,74)

func click(h,p):
	for i in GROUPS.size():
		if category_rect(i).has_point(p):
			choose_group(h,i)
			return true
	if group==DESIGNS:
		return designs.click(h,self,p)
	for i in COUNT[group]:
		if entry(i).has_point(p):
			choose(h,group,i)
			return true
	if group==2:
		if FIND.has_point(p):
			locate(h)
			return true
		if REBUILD.has_point(p):
			build(h)
			return true
	else:
		for i in range(1,4):
			if tier(i).has_point(p):
				choose_tier(h,i)
				return true
		if BUILD.has_point(p):
			build(h)
			return true
		if group==1 and WING.has_point(p):
			switch_wing(h)
			return true
	return false

func key(h,code):
	if group==DESIGNS and code not in [KEY_PAGEUP,KEY_PAGEDOWN,KEY_J]:
		return designs.key(h,self,code)
	match code:
		KEY_ENTER,KEY_KP_ENTER:
			build(h)
		KEY_PAGEUP,KEY_PAGEDOWN:
			choose_group(h,group+(-1 if code==KEY_PAGEUP else 1))
		KEY_UP,KEY_DOWN:
			choose(h,group,row+(-1 if code==KEY_UP else 1))
		KEY_LEFT,KEY_RIGHT:
			var step = -1 if code==KEY_LEFT else 1
			if group==2:
				choose(h,group,row+step)
			else:
				choose_tier(h,quality+step)
		KEY_Q:
			if group==2:
				locate(h)
			else:
				switch_wing(h)
		KEY_J:
			choose_group(h,2)
		_:
			return false
	return true

func state(h,i):
	if owned[i]>=0:
		return "Fitted" if h.gear.mounted(owned[i]) else "Lv %d"%h.gear.at(owned[i]).level
	if waiting[i]:
		return "Queued"
	return "Won" if earned[i] else "Locked"

func catalogue(h):
	h.corner(LIST)
	for i in GROUPS.size():
		h.action(category_rect(i),GROUPS[i],false,true,i==group)
	if group==DESIGNS:
		return
	for i in COUNT[group]:
		var part = icon_part(i)
		var r = entry(i)
		var selected = i==row
		var hover = not h.pad and r.has_point(h.mouse)
		var c = Relics.HUE if group==2 else h.AQUA
		var tint = c if selected else h.SILVER if hover else h.LINE
		h.frame(r,h.PANEL.lerp(c,.12 if selected else .07 if hover else .0),tint)
		if selected:
			h.box(r.position.x,r.position.y,4,r.size.y,c)
		var y = r.get_center().y
		var title = Relics.NAMES[i] if group==2 else Gear.NAMES[part.slot][part.model]
		var status = state(h,i) if group==2 else Gear.SLOTS[part.slot]
		h.icon(part,Vector2(581,y),r.size.y-5)
		h.fit_text(620,y+7,title,188,19,h.ICE,true)
		h.right(893,y+6,status,16,c if selected else h.SILVER)
	if group==1:
		h.line(556,681,901,681,h.LINE)
		var sidekick = proposal.slot==8
		h.caption(559,717,"SIDEKICK   /   "+("LEFT WING" if wing==Gear.SUPPORT else "RIGHT WING") if sidekick else "REAR GUN",17,h.AQUA)
		if sidekick:
			h.action(WING,h.short("Flip","Q","X"))
		h.label(558,751,"Both wings can carry a sidekick." if sidekick else "Tracks nearby targets in Explore.",17,h.ICE)
		h.label(558,776,"Pulse commands both in Explore." if sidekick else "Toggle aim during gate flights.",16,h.SILVER)

func hero(h,c,fixed_role=""):
	var p = Vector2(1043,272)
	h.halo(p,90,Color(c,.27))
	for radius in [69,82]:
		h.ring(p.x,p.y,radius,Color(c,.2))
	for i in 32:
		var d = Vector2.from_angle(i*TAU/32)
		h.draw_line(p+d*76,p+d*82,Color(c,.64 if i%4==0 else .25),1.5,true)
	h.icon(proposal,p,133)
	var title = h.gear.title(proposal)
	var kind = Gear.SLOTS[proposal.slot]
	if proposal.slot==8:
		kind = "Left wing" if mount==Gear.SUPPORT else "Right wing"
	var rarity = Color(Gear.COLORS[proposal.tier]) if fixed_role else c
	h.caption(1145,226,(Gear.RARITY[proposal.tier]+"   /   "+kind).to_upper(),17,rarity)
	h.fit_text(1144,263,title,249,26,h.ICE,true)
	var role = fixed_role if fixed_role else Relics.HOOKS[row] if group==2 else Gear.RECIPES[recipe()][2]
	h.fit_text(1145,292,role,248,18,c,true)
	var power = Gear.POWER[proposal.slot]*(1+.16*proposal.tier)
	var stat = Gear.STATS[proposal.slot]
	var suffix = Gear.UNITS[proposal.slot]
	var amount = str(h.gear.power(proposal)) if fixed_role else "%d–%d"%[roundi(power*.95),roundi(power*1.1)]
	h.fit_text(1145,324,"%s   %s%s"%[stat,amount,suffix],248,17,h.SILVER)
	h.line(956,363,1396,363,h.LINE)

func blueprints(h):
	var spec = Gear.RECIPES[recipe()]
	var tint = Color(Gear.COLORS[quality])
	hero(h,tint)
	h.fit_text(957,394,spec[3],437,18,h.ICE,true)
	h.fit_text(957,420,spec[4],437,17,h.SILVER)
	h.caption(957,459,"BASE VOLLEY",16,h.SILVER)
	h.caption(1190,459,"INTERVAL",16,h.SILVER)
	h.label(957,488,spec[5],21,h.ICE,true)
	h.label(1190,488,spec[6],21,h.ICE,true)
	h.label(956,527,"Rarity",20,h.ICE,true)
	h.right(1396,526,"D-pad left / right" if h.pad else "Left / right",16,h.SILVER)
	for i in range(1,4):
		var r = tier(i)
		var c = Color(Gear.COLORS[i])
		var highlight = quality==i
		var hot = not h.pad and r.has_point(h.mouse)
		h.frame(r,h.PANEL.lerp(c,.14 if highlight else .07 if hot else .0),c if highlight else h.SILVER if hot else h.STEEL)
		if highlight:
			h.box(r.position.x,r.end.y-4,r.size.x,4,c)
		h.middle(r.get_center().x,572,Gear.RARITY[i],18,c,true)
		h.middle(r.get_center().x,599,"%d scrap"%Gear.COST[i],16,h.ICE)
	var perks = "One random bonus" if quality==1 else "Two random bonuses"
	if quality==3:
		perks += "   /   "+Gear.PERKS[proposal.slot]
	h.fit_text(957,649,perks,437,17,tint,true)
	var roll = "Test fire uses base stats before bonus rolls." if h.home() else "Rolls bonuses on delivery to Cargo or Stash."
	h.fit_text(957,677,"Level 1. "+roll,437,16,h.SILVER)
	var reason = problem(h)
	if reason:
		h.fit_text(957,707,reason,437,17,h.ORANGE)
	var title = "Confirm" if h.confirmation==request() else "Craft"
	h.action(BUILD,h.short("%s   /   %d scrap"%[title,price()],"Enter","A"),not reason,not reason)

func relics(h):
	hero(h,Relics.HUE)
	var address = owned[row]
	var current = h.gear.at(address)
	var level = current.level if current else 0
	var variant = Gear.Bio.alien(current)
	for i in 2:
		h.fit_text(957,394+i*26,Relics.RULES[row][i],437,17,h.ICE)
	h.caption(957,458,"RECOVER FROM",16,h.SILVER)
	h.fit_text(957,486,Relics.SOURCES[row],437,20,h.ICE,true)
	h.right(1396,458,"%d / %d won"%[earned.count(true),Relics.NAMES.size()],16,Relics.HUE,true)
	for i in 4:
		var r = Rect2(956+i%2*225,502+i/2*49,216,43)
		var live = level>0 and Gear.rank(current)==i
		h.frame(r,Color("25323e") if live else h.PANEL,Relics.HUE if live else h.LINE)
		h.label(r.position.x+9,r.position.y+27,"Lv %d"%(1+i*3),15,Relics.HUE if live else h.SILVER,true)
		h.fit_text(r.position.x+55,r.position.y+27,Relics.detail(row,i),157,16,h.ICE,true)
	var title = Gear.NAMES[proposal.slot][proposal.model]+"   /   "+Gear.PERKS[proposal.slot]
	h.fit_text(957,626,title,438,17,Relics.HUE,true)
	var info = "Every clear awards another copy."
	if current:
		var kind = "Living variant" if variant else "Fitted" if h.gear.mounted(address) else "In storage"
		info = "%s    /    %s   Lv %d"%[kind,h.gear.title(current),level]
	elif waiting[row]:
		info = "Queued until a storage slot opens."
	h.fit_text(957,655,info,438,16,Gear.Bio.BIO if variant else h.SILVER)
	var reason = problem(h)
	var text = reason if reason else "Rebuild at level 1 with two fresh bonuses."
	h.fit_text(957,697,text,438,17,h.ORANGE if reason else h.ICE)
	h.action(FIND,h.short("Locate","Q","X"),false,current!=null)
	var action = "Confirm" if h.confirmation==request() else "Rebuild"
	if not earned[row]:
		action = "Blueprint locked"
	else:
		action = h.short("%s   /   %d scrap"%[action,price()],"Enter","A")
	h.action(REBUILD,action,not reason,not reason)

func draw(h):
	if revision!=h.serial:
		review(h)
	project(h)
	catalogue(h)
	h.corner(CARD)
	if group==DESIGNS:
		designs.draw(h,self)
	elif group==2:
		relics(h)
	else:
		blueprints(h)
