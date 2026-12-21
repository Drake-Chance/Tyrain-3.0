extends RefCounted

const Rules = preload("res://world/explore_special.gd")
const Chips = Rules.Fits
const ACTION = Rect2(1166,812,260,59)
const ICON = Vector2(1197,841)
const KEY = Rect2(1373,823,40,34)
const INK = Color("081523")

static func time_left(seconds):
	return "%.1f s"%(ceilf(seconds*10)*.1)

static func status(run):
	var power = run.special
	if power.active>=0:
		if power.active==3 and power.left>Rules.LENGTH[3]-1.3 and power.repaired>=.05:
			var amount = String.num(power.repaired,1).trim_suffix(".0")
			return "+%s hull   "%amount+time_left(power.left)
		return "Active    "+time_left(power.left)
	if power.cooldown>0:
		return "Charging    "+time_left(power.cooldown)
	return "Ready" if power.ready(run) else "Stand by"

static func fraction(power):
	if power.active>=0:
		return clampf(power.left/Rules.LENGTH[power.active],0.,1.)
	return clampf(1-power.cooldown/Rules.COOLDOWN,0.,1.)

static func controls(h):
	var run = h.a.run
	var power = run.special
	var id = power.kind
	if id<0:
		return
	var ready = power.ready(run)
	var active = power.active>=0
	var pad = h.a.controller
	var hover = ready and not pad and ACTION.has_point(h.a.mouse)
	var tint = Chips.COLOR[id]
	var bright = tint.lightened(.3)
	var text = h.GREEN if ready else bright if active else h.SILVER
	h.cut_panel(ACTION,h.ICE if hover else tint if ready or active else h.STEEL,9)
	h.cut_panel(ACTION.grow(-1),INK,8)
	h.cut_panel(ACTION.grow(-2),Color(tint,.22 if hover else .14 if active else .07 if ready else .0),7)
	h.ring(ICON.x,ICON.y,23,h.STEEL,2)
	var f = fraction(power)
	if f>.001:
		h.draw_arc(ICON,23,-PI*.5,-PI*.5+TAU*f,44,tint,3,true)
	Chips.icon(h,id,ICON,39)
	if not active and not ready:
		h.draw_circle(ICON,20,Color(INK,.55))
	h.label(1231,837,Chips.SPECIALS[id],19,h.ICE,true)
	h.label(1231,859,status(run),17,text,true)
	h.cut_panel(KEY,bright if ready else h.STEEL,6)
	if not ready:
		h.cut_panel(KEY.grow(-1),INK,5)
	h.middle(KEY.get_center().x,846,"LT" if pad else "R",17,INK if ready else h.DIM,true)
	h.caption(1173,892,"RECALL    [LB]" if pad else "RECALL    [T]",17,h.GOLD)
	h.right(1419,892,"Return to port",16,h.SILVER)
