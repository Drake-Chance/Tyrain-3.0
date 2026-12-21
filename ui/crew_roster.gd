extends RefCounted

const Record = preload("res://world/rogue.gd")
const Sector = preload("res://world/rogue_map.gd")
const Radio = preload("res://ui/radio.gd")
const Art = preload("res://ui/wing_art.gd")
const Formation = preload("res://world/wing_formation.gd")
const PASSIVES = ["Fast twin cannon","Repairs hull every 6s in combat","Heavy triple volley"]
const ACTIONS = ["Fires crossing salvos at a target.","Repairs you and clears nearby fire.","Pierces a line of ships with one shot."]
const RANK_COLOR = Color("ffce79")

static func badge(h,p,rank,tint,k=1.0):
	for i in 3:
		var center = p+Vector2(0,5-5*i)*k
		var ink = tint if i<=rank else h.STEEL
		h.draw_polyline(PackedVector2Array([center+Vector2(-8,3)*k,center,center+Vector2(8,3)*k]),ink,2.5*k,true)

static func contract_label(state,i):
	if state.lost(i):
		return "FALLEN"
	if state.escort==i:
		return "BERTHED" if state.berthed else "ON WING"
	return "%d SCRAP"%Record.ROSTER[i][2]

static func card(h,state,i):
	var pilot = Record.ROSTER[i]
	var r = h.row(i)
	var x = r.position.x
	var selected = i==h.selected
	var lost = state.lost(i)
	var rank = state.service.rank(i)
	var tint = h.RED if lost else Art.COLORS[i]
	var hovered = not h.a.controller and r.has_point(h.a.mouse)
	h.cut_panel(r,tint if selected else Color(tint,.58) if hovered else h.STEEL,13)
	h.cut_panel(r.grow(-2 if selected else -1),Color("112639") if selected else Color("0c1d2c") if hovered else h.PANEL,12)
	if selected:
		h.box(x,230,r.size.x-13,4,tint)
	var face = Rect2(x+15,245,202,202)
	Radio.portrait(h,Radio.ROOK+i,face,lost)
	h.draw_rect(face,tint if selected else h.STEEL,false,1)
	for edge in [0,1]:
		var y = 245+200*edge
		h.box(x+15,y,26,2,tint)
		h.box(x+191,y,26,2,tint)
	var p = Vector2(x+289,353)
	var quiet = h.a.options.values.reduced_motion or not selected or lost
	var t = 0.0 if quiet else h.a.clock
	h.draw_texture_rect(h.a.glow,Rect2(p-Vector2(70,70),Vector2(140,140)),false,Color(tint,.2))
	h.ring(p.x,p.y,54,Color(tint,.35))
	for j in 3:
		var start = t*.26+TAU*j/3
		h.draw_arc(p,56,start,start+.46,10,Color(tint,.74 if selected else .35),2.0,true)
	Art.model(h,p+Vector2(0,2*sin(t*2.0)),85,i,rank,.06*sin(t*1.8),Color("7c9bb3") if lost else Color.WHITE)
	h.middle(p.x,274,contract_label(state,i),16,tint,true)
	h.middle(p.x,438,"Offline" if lost else "%d hull"%pilot[3],16,h.SILVER)
	h.label(x+16,483,pilot[0],24,h.ICE,true)
	h.right(x+345,482,pilot[1],16,tint,true)
	h.line(x+16,497,x+345,497,h.STEEL)
	if lost:
		var rows = Radio.wrap_lines(h,"“"+Radio.LAST[i]+"”",325,17)
		for j in rows.size():
			h.label(x+17,527+23*j,rows[j],17,h.SILVER)
		var area = state.service.loss[i]
		h.label(x+17,578,"Lost over "+Sector.NAMES[area] if area else "Lost in action",16,h.RED,true)
		return
	h.label(x+17,523,PASSIVES[i],16,h.SILVER)
	h.caption(x+17,553,"PERFECT DODGE    /    "+state.service.SKILLS[i].to_upper(),17,tint)
	h.label(x+17,577,ACTIONS[i],16,h.ICE)

static func progress_text(logbook,i):
	var grade = logbook.rank(i)
	if grade==2:
		return "Veteran    /    %d XP"%logbook.xp[i]
	return "%s    /    %d of %d XP"%[logbook.GRADES[grade],logbook.xp[i],logbook.NEED[grade+1]]

static func field_stats(state,i):
	var rank = state.service.rank(i)
	var cooldown = int(Formation.PERIOD[rank])
	var scale = 1+.08*state.cycle
	match i:
		0:
			var count = Formation.VOLLEYS[rank]*Formation.BOLTS
			return "%d bolts × %d damage    /    %ds"%[count,roundi(Formation.STRIKE[rank]*scale),cooldown]
		1:
			return "+%d shield   +%d hull    /    %ds"%[Formation.SHIELD[rank],Formation.PATCH[rank],cooldown]
		_:
			return "%d damage    /    %d m    /    %ds"%[roundi(Formation.RAIL[rank]*scale),Formation.REACH[rank],cooldown]

static func record_text(logbook,i):
	var kills = logbook.kills[i]
	var wins = logbook.flights[i]
	return "%d %s    /    %d gate %s"%[kills,"kill" if kills==1 else "kills",wins,"win" if wins==1 else "wins"]

static func service(h,state,i):
	var logbook = state.service
	var rank = logbook.rank(i)
	var inactive = state.escort!=i
	var lost = state.lost(i)
	var ink = h.SILVER if lost else Art.COLORS[i]
	if not lost:
		h.right(1281,638,logbook.SKILLS[i]+"    /    "+field_stats(state,i),17,ink,true)
	if inactive and not lost:
		h.label(159,639,"Each pilot has one life. Keep them safe at port for free.",19,h.GOLD,true)
		h.label(159,677,"Kills and gate wins earn XP toward faster, stronger support.",17,h.ICE)
		return
	badge(h,Vector2(175,633),rank,ink,1.26)
	h.label(200,639,progress_text(logbook,i),18,ink,true)
	h.label(490,639,record_text(logbook,i),17,h.ICE)
	if lost:
		h.label(159,677,"Their service record stays here across warrants.",17,h.SILVER)
	elif state.berthed:
		h.label(159,677,"Safe at Breakwater. Return them to your wing to earn XP.",17,h.SILVER)
	else:
		h.label(159,677,"One life. Gate support is safe. Victories earn 12 XP.",17,h.GOLD)
	if not lost:
		var goal = logbook.NEED[rank+1] if rank<2 else logbook.NEED[2]
		h.meter(200,651,246,logbook.xp[i]/float(goal),ink,3)

static func draw(h):
	var state = h.a.run.record
	var i = h.selected
	for j in 3:
		card(h,state,j)
	service(h,state,i)
	h.label(159,735,"On attack, dash through enemy fire to trigger their ability.",17,h.ICE,true)
	h.label(159,764,"Call for cover [LS] and heal your wing with Pulse [X]." if h.a.controller else "Call for cover [C] and heal your wing with Pulse [Q].",17,h.SILVER)
	var title = "Hire" if state.escort!=i else "Return to wing" if state.berthed else "Stay at port"
	var disabled = true
	if state.lost(i):
		title = "Lost in action"
	elif state.escort>=0 and state.escort!=i:
		title = "Already under contract"
	else:
		title += "    [A]" if h.a.controller else "    [Enter]"
		disabled = state.escort<0 and h.a.gear.scrap<Record.ROSTER[i][2]
	h.button(h.GO,title,true,disabled)
