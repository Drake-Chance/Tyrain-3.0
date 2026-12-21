extends RefCounted

# The paused case file shares the squadron's actual silhouettes, fixed
# prototype rolls and pilot IDs. It never creates loot or spawns a patrol.
const Intel = preload("res://world/pursuit_intel.gd")
const Art = preload("res://ui/pursuit_art.gd")
const Rewards = preload("res://world/wanted_rewards.gd")
const Sector = preload("res://world/rogue_map.gd")
const Pursuit = preload("res://world/pursuit.gd")
const TACTICS = ["",
	"Pike charges twice. Dash sideways and fire as she turns for another pass.",
	"Rusk lays mines along your escape route. Pulse to disarm them before they burst.",
	"Vela draws shields from her escorts. Dash across the links to cut her supply.",
	"Sable fires a ring of shots. Find the gap or dash through the ring.",
	"Tern paints a crosshair on your ship. Once it locks, move off both firing lines."]
const LOGS = ["",
	"Pike's recorder picked up your rescue signal before the first shot.",
	"Rusk signed for two recorders. Both had the same serial number.",
	"Vela ordered the wards emptied before the inspectors came aboard.",
	"Sable had orders to destroy both flight logs before the hearing.",
	"Tern's file dates your warrant two days before the attack."]

static func badge_pos(zone):
	return Vector2(578+55*(zone-1),141)

static func badge_at(p):
	for zone in Intel.AREAS:
		if p.distance_squared_to(badge_pos(zone))<24*24:
			return zone
	return 0

static func blip(h,e,p,full):
	if e.get("ace",-1)<0:
		return false
	if not full and h.a.run.map.area==Sector.DRIFT and not Intel.roster(h.a) and not e.engaged:
		h.draw_circle(p,2,h.RED)
	else:
		Art.badge(h,p,12 if full else 6)
	return true

static func strip(h,focus,hunt):
	var record = h.a.run.record
	h.caption(379,138,"BOUNTIES    %d / 5"%Intel.count(record),18,Art.GOLD)
	h.label(378,165,"Inspect    [LS]" if h.a.controller else "Inspect    [L]",17,h.SILVER)
	for zone in Intel.AREAS:
		var p = badge_pos(zone)
		var known = Intel.known(record,zone)
		var paid = Intel.paid(record,zone)
		var col = h.GREEN if paid else Art.GOLD if known else h.DIM
		var hot = zone==focus or (not h.a.controller and h.a.mouse.distance_to(p)<24)
		h.draw_circle(p,20,Color(col,.24 if hot else .09),true,-1,true)
		h.ring(p.x,p.y,20,h.ICE if hot else col if known else h.LINE,2 if hot else 1)
		if zone==hunt:
			h.line(p.x-10,p.y+25,p.x+10,p.y+25,Art.GOLD,3)
		if paid:
			h.draw_polyline(PackedVector2Array([p+Vector2(-9,0),p+Vector2(-2,7),p+Vector2(10,-7)]),h.GREEN,3,true)
		elif known:
			Art.badge(h,p,12)
		else:
			h.middle(p.x,p.y+6,"?",17,h.SILVER,true)

static func card(h,zone):
	var record = h.a.run.record
	var paid = Intel.paid(record,zone)
	var ink = h.GREEN if paid else Art.GOLD
	var sig = Art.COLORS[zone-1]
	var p = Vector2(1219,280)
	h.draw_circle(p,61,Color(sig,.085),true,-1,true)
	for i in 4:
		var angle = PI*i*.5
		h.draw_arc(p,61,angle-.53,angle+.53,24,Color(sig,.55),2,true)
	Art.model(h,p,53,zone-1)
	h.caption(902,243,"MINISTRY ACE    /    "+("PAID" if paid else "WANTED"),18,ink)
	h.label(902,285,Pursuit.NAMES[zone],27,h.ICE,true)
	h.label(902,317,Sector.NAMES[zone],19,h.SILVER)
	h.line(902,352,1280,352,h.LINE)
	h.caption(902,383,"RECOVERED LOG" if paid else "FLIGHT TACTICS",17,ink)
	var lines = h.Radio.wrap_lines(h,LOGS[zone] if paid else TACTICS[zone],376,18)
	for i in lines.size():
		h.label(902,411+i*24,lines[i],18,h.ICE)
	# After payment, the pilot may have modified or sold the original.
	# Only a pending bounty can quote an exact drop level and its stats.
	var part = Rewards.icon(zone) if paid else Rewards.preview(zone,record.cycle,h.a.gear)
	h.frame(Rect2(902,457,378,151),Color("101e30"),h.LINE)
	h.caption(917,484,("PAID" if paid else "BOUNTY")+"    /    +%d SCRAP"%Rewards.pay(zone),17,ink)
	if not paid:
		h.right(1264,484,"LV %d"%part.level,16,h.SILVER,true)
	h.icon(part,Vector2(947,534),56)
	h.label(989,530,Rewards.NAMES[zone],22,h.ICE,true)
	h.label(989,555,Rewards.SLOTS[zone]+"    /    "+Rewards.Traits.NAMES[part.affix],17,h.SILVER)
	var rule = "One payout per warrant." if paid else Rewards.Traits.detail(part)
	var size = 16
	while size>13 and h.font.get_string_size(rule,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>350:
		size -= 1
	h.label(916,589,rule,size,h.ICE)
