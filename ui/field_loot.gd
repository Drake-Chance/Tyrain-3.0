extends RefCounted

# Keep references, never bay numbers. Sorting, transfer and movement between
# the bays all preserve item identity. Equality is unsafe for identical rolls.
const BAR = Rect2(0,854,432,46)
const DURATION = 4.5
const Gear = preload("res://gear.gd")
var recent = []
var timer = 0.0
var featured = null
var delta = 0
var target = 0
var source = ""
var port = -1

func reset():
	recent.clear()
	timer = 0
	featured = null

static func stored(gear,item):
	var index = gear.locate(item)
	return index>=0 and not gear.mounted(index)

func forget(item):
	for i in range(recent.size()-1,-1,-1):
		if is_same(recent[i],item):
			recent.remove_at(i)
	if is_same(item,featured):
		timer = 0

func new_part(item):
	for part in recent:
		if is_same(item,part):
			return true
	return false

func preview(gear,item):
	# The same ship totals as Compare, including chip and set thresholds.
	# Auxiliary weapons have per-mount power instead of a ship-wide total.
	var current = gear.equipped+gear.supports
	var proposed = current.duplicate()
	port = Gear.Loadouts.MOUNTS.find(gear.destination(item))
	proposed[port] = item
	target = item.slot
	if port>=8:
		delta = gear.power(item)-(gear.power(current[port]) if current[port] else 0)
	if port<8 or not delta:
		var a = gear.stats_for(current)
		var b = gear.stats_for(proposed)
		delta = b[target]-a[target] if port<8 else 0
		if not delta:
			for i in 8:
				if b[i]!=a[i]:
					delta = b[i]-a[i]
					target = i
					break
	source = Gear.Affix.NAMES[item.affix] if item.has("affix") else "Living" if Gear.Bio.alien(item) else Gear.RARITY[item.tier]

func found(gear,item):
	if not stored(gear,item):
		return
	recent.append(item)
	featured = item
	timer = DURATION
	preview(gear,item)

func tick(dt):
	timer = maxf(0,timer-dt)

func latest(gear):
	while recent:
		var item = recent.back()
		if stored(gear,item):
			return item
		recent.pop_back()
	return null

func inspect(g):
	var item = latest(g.gear)
	if not item:
		g.message("No new parts in storage")
		return
	if not g.dock:
		g.change_view()
	var address = g.gear.locate(item)
	g.bay = int(address>=Gear.RESERVE)
	g.selected = address
	g.ship_ui.inspect(address)
	g.ship_ui.switch("parts")
	forget(item)

func active():
	return timer>0 and featured!=null

func draw(g):
	var item = featured
	var tint = Gear.Bio.Strain.color(item) if Gear.Bio.alien(item) else Color(Gear.COLORS[item.tier])
	var hover = BAR.has_point(g.get_local_mouse_position())
	g.draw_rect(BAR,g.PANEL)
	g.draw_rect(BAR,Color(tint,.17 if hover else .06))
	g.box(0,854,BAR.size.x*timer/DURATION,2,tint)
	g.icon(item,Vector2(31,877),42)
	g.label(61,875,g.gear.title(item),17,g.ICE,true)
	var stat = Gear.STATS[target] if target!=8 else ("Left wing" if port==8 else "Right wing")
	var change = "%+d%s %s"%[delta,Gear.UNITS[target],stat.to_lower()] if delta else "Same stats"
	var value = g.GREEN if delta>0 else g.RED if delta<0 else g.DIM
	g.label(61,893,source,14,tint,true)
	g.label(153,893,change,14,value,true)
	g.frame(Rect2(303,862,120,32),Color(tint,.22),tint if hover else Color(tint,.45))
	g.middle(363,883,"Ship  [LS]" if g.controls.pad else "Ship  [Tab]",15,g.ICE,true)
