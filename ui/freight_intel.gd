extends RefCounted

const Freight = preload("res://world/freight.gd")
const Art = preload("res://ui/convoy_art.gd")
const TURN_STEP = .68

static func tint(convoy):
	return Art.MINT if convoy.disabled==2 else Art.GOLD

# Both patrols stay in open space. When meeting one head-on, lead the
# turn around its hull in short arcs instead of cutting across its bow.
# Once both drives stop, close within tether range for the transfer.
static func intercept(run):
	var convoy = run.convoy
	var e = convoy.hauler
	var area = run.map.bounds.grow(-27)
	var delta = run.pos-e.pos
	var turn = delta.angle_to(-e.aim)
	var axis = -e.aim if absf(turn)<=TURN_STEP else delta.normalized().rotated(signf(turn)*TURN_STEP)
	var target = e.pos+axis*(convoy.tether*.72 if convoy.disabled==2 else 150.0)
	target += e.motion*.27*smoothstep(.2,.92,absf(turn))
	return target.clamp(area.position,area.end)

static func tactics(convoy):
	if convoy.disabled==2:
		var transfer = "Stay within %d m for %.1f seconds to transfer the cargo."%[convoy.tether,convoy.BOARD_TIME]
		return transfer+(" Watch for surviving escorts." if convoy.escorts else "")
	var begin = "Fire from behind to disable "+("the last drive." if convoy.disabled else "both drives.")
	return begin+(" Dash across the marked wake." if convoy.armed else " Close in to board.")

static func card(h):
	var run = h.a.run
	var zone = run.map.area
	var convoy = run.convoy
	var ink = tint(convoy)
	var p = Vector2(1219,280)
	h.draw_circle(p,60,Color(ink,.075),true,-1,true)
	for i in 4:
		var angle = i*PI*.5
		h.draw_arc(p,60,angle-.54,angle+.54,24,Color(ink,.57),2,true)
	Art.model(h,p,42,zone,0.0,convoy.hauler.drives,1.0 if convoy.disabled==2 else 0.0)
	h.caption(902,243,"CONVOY    /    OPTIONAL",18,ink)
	h.label(902,282,Freight.name_of(zone),27,h.ICE,true)
	if convoy.disabled==2:
		h.label(902,317,"Cargo transfer    %d%%"%floori(convoy.progress*100),18,ink,true)
	else:
		h.label(902,317,"Drives",17,h.SILVER)
		for i in 2:
			var slot = Rect2(968+i*84,305,77,12)
			h.draw_rect(slot,h.LINE)
			slot.size.x *= convoy.hauler.drives[i]
			h.draw_rect(slot,ink)
	h.line(902,352,1280,352,h.LINE)
	h.caption(902,383,"BOARD" if convoy.disabled==2 else "INTERCEPT",17,ink)
	var lines = h.Radio.wrap_lines(h,tactics(convoy),376,18)
	for i in lines.size():
		h.label(902,411+i*24,lines[i],18,h.ICE)
	var part = Freight.preview(h.a.gear,zone)
	h.frame(Rect2(902,457,378,151),Color("101e30"),h.LINE)
	h.caption(917,484,"CARGO    /    +%d SCRAP"%Freight.credits(zone),17,ink)
	h.right(1264,484,"LV %d"%part.level,16,h.SILVER,true)
	h.icon(part,Vector2(947,534),56)
	h.label(989,530,Freight.prize(zone),22,h.ICE,true)
	h.label(989,555,"Legendary "+h.a.gear.SLOTS[part.slot].to_lower(),17,h.SILVER)
	h.label(916,589,Freight.effect(zone),17,h.ICE)
