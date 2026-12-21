extends RefCounted

# Compare the actual equipment before and after a committed change. A hovered
# alternative is never part of either snapshot.
const Gear = preload("res://gear.gd")
const Hardware = preload("res://world/hardware.gd")
const Fit = preload("res://ui/fit_preview.gd")
const DURATION = 2.2
var installed = []
var departed = []
var transfers = []
var before = []
var prior = []
var totals = []
var timer = 0.0
var mounts = []
var difference = []
var cursor = Vector2.ZERO
var still = false
var selection = -1
var frame_id = -1

func begin(g):
	transfers.clear()
	departed.clear()
	before.clear()
	installed = g.gear.equipped+g.gear.supports
	prior = installed.duplicate(true)
	totals = g.gear.stats()
	frame_id = g.gear.airframe
	timer = 0
	mounts.clear()
	difference.clear()
	still = false

func commit(g):
	var ports = g.gear.equipped+g.gear.supports
	if not prior:
		begin(g)
		return "equip"
	var changed = []
	for i in ports.size():
		if not is_same(installed[i],ports[i]) or ports[i]!=prior[i] or frame_id!=g.gear.airframe:
			changed.append(i)
			if ports[i]:
				g.field_loot.forget(ports[i])
	if not changed:
		return "equip"
	var values = totals
	var old = installed
	var snapshot = prior
	var same_frame = frame_id==g.gear.airframe
	begin(g)
	departed = snapshot
	var cue = "equip"
	for i in changed:
		if is_same(old[i],ports[i]) and same_frame:
			continue
		if same_frame and old[i]:
			before.append(i)
		if ports[i]:
			transfers.append(i)
		if Gear.Bio.alien(ports[i]):
			cue = "graft"
		elif cue=="equip":
			cue = "install"
	mounts = changed
	for i in totals.size():
		difference.append(totals[i]-values[i])
	timer = DURATION
	cursor = g.get_local_mouse_position()
	selection = g.selected
	still = true
	return cue

func tick(g,dt):
	timer = maxf(0,timer-dt)
	if still and (cursor.distance_squared_to(g.get_local_mouse_position())>9 or selection!=g.selected or g.held>=0):
		still = false

static func anchor(g,origin,i,side):
	if i in [8,9]:
		return Vector2(427+(-147 if i==8 else 147),414)
	var model = g.gear.airframe
	return origin+Hardware.port(model,i,side if Hardware.paired(i) else 1)*.79*Gear.Hull.SPAN[model]

func draw(g,origin):
	var t = 1.0-timer/DURATION
	var fade = smoothstep(0,.22,1.0-t)
	var still_frame = g.options.values.reduced_motion
	for i in mounts:
		var rect = g.slot_rect(Gear.Loadouts.MOUNTS[i])
		var part = g.gear.at(Gear.Loadouts.MOUNTS[i])
		var tint = Gear.Bio.Strain.color(part) if Gear.Bio.alien(part) else g.AQUA if part else g.ORANGE
		g.draw_rect(rect.grow(1),Color(tint,.87*fade),false,2)
		for side in [-1,1] if Hardware.paired(i) else [1]:
			var p = anchor(g,origin,i,side)
			var radius = 31 if i in [8,9] else clampf(Hardware.SIZES[i].x*.41,15,28)
			var k = 1.0 if still_frame else smoothstep(0,.18,t)
			var r = radius+(1-k)*14
			for n in 4:
				var angle = n*PI*.5+k*.79
				g.draw_arc(p,r,angle-.45,angle+.45,12,Color(g.INK,fade),4,true)
				g.draw_arc(p,r,angle-.45,angle+.45,12,Color(tint,fade),2,true)
			var sparks = (age(i)-.385 if i in transfers else age(i))/DURATION
			if not still_frame and not g.options.values.low_flash and sparks>=0 and sparks<.32:
				for n in 9:
					var u = Vector2.from_angle(n*TAU/9)
					var d = radius+4+sin(n*2.31)*6+sparks*79
					g.draw_line(p+u*d,p+u*(d+6-16*sparks),Color(tint.lightened(.42),1.0-sparks/.32),1.8,true)

# All coordinates are physical sockets on the displayed hull. Each replaced
# module first leaves its socket. Incoming modules lock in staggered pairs.
func age(i):
	return DURATION-timer-.041*maxi(0,transfers.find(i))

static func track(p,i,side):
	var delta = [Vector2(51*side,-33),Vector2(58*side,-17),Vector2(0,-41),
		Vector2(0,70),Vector2(81*side,31),Vector2(48*side,5),
		Vector2(39*side,37),Vector2(37*side,-41),
		Vector2(38,44),Vector2(-38,44),Vector2(0,54)][i]
	return (p+delta).clamp(Vector2(275,189),Vector2(579,420))

func position(p,i,side):
	var elapsed = age(i)
	var start = track(p,i,side)
	var u = smoothstep(.092,.385,elapsed)
	var lift = Vector2.UP*15*sin(u*PI)
	if Gear.Bio.alien(installed[i]):
		lift += (p-start).normalized().orthogonal()*side*sin(u*TAU)*8
	return start.lerp(p,u)+lift

func approach(g,p,i,side):
	var elapsed = age(i)
	if elapsed>.61:
		return p
	var calm = g.options.values.low_flash
	var start = track(p,i,side)
	var now = position(p,i,side)
	var living = Gear.Bio.alien(installed[i])
	var tint = Gear.Bio.Strain.color(installed[i]) if living else g.AQUA
	if elapsed<.385:
		var normal = start.direction_to(p).orthogonal()
		if living:
			for s in [-1,1]:
				Hardware.vein(g,now+normal*6*s,p,s,.93,elapsed*9,i,tint)
		else:
			for s in [-1,1]:
				var shift = normal*8*s
				g.draw_line(now+shift,p+shift,g.INK,5,true)
				g.draw_line(now+shift,p+shift,Color(g.STEEL,.95),3,true)
				g.draw_line(now+shift,p+shift,tint,1,true)
		g.ring(p.x,p.y,14,tint,1.5)
		g.halo(now,25,Color(tint,.64))
	elif not calm:
		var k = smoothstep(.385,.61,elapsed)
		g.ring(p.x,p.y,10+31*k,Color(tint,1-k),2.0)
		g.halo(p,45,Color(tint,.61*(1-k)))
	return now

func withdraw(g,origin):
	for i in before:
		var step = smoothstep(.0,.206,age(i))
		if step>=1:
			continue
		for side in [-1,1] if Hardware.paired(i) else [1]:
			var p = anchor(g,origin,i,side)
			var end = track(p,i,side)
			var outward = (end-p).normalized().orthogonal()*side
			var center = p.lerp(end,step*.72)+outward*step*24
			var d = Hardware.SIZES[i]*.79*Gear.Hull.SPAN[g.gear.airframe]*(1-.54*step)
			var rect = Rect2(center-.5*d,d)
			if i==5:
				rect.size.x *= side
			if i==10:
				rect.size.y *= -1
			Hardware.sprite(g,departed[i],rect,Color(g.SILVER,1-step))

const Powers = preload("res://world/set_powers.gd")

# The short strip prioritizes losing a full power. The larger Compare
# panel lists every concurrent change, including chip and weapon links.
static func set_changes(current,proposal):
	var report = []
	var old = Powers.full(current)
	var next = Powers.full(proposal)
	if old!=next:
		if old>=0:
			report.append([old,false,Powers.NAMES[old]])
		if next>=0:
			report.append([next,true,Powers.NAMES[next]])
	var a = Gear.Bio.counts(current)
	var b = Gear.Bio.counts(proposal)
	for tier in [1,0]:
		for i in 4:
			var needed = [2,4][tier] if i==3 else [3,5][tier]
			if (a[i]>=needed)==(b[i]>=needed):
				continue
			var benefit = Gear.Bio.BONUSES[i][tier]
			if i==3:
				benefit = ["Hatch larvae","Swarm repair"][tier]
			report.append([i,b[i]>=needed,benefit.trim_prefix("+")])
	for chip in Fit.chip_changes(Gear.Loadouts.counts(current),Gear.Loadouts.counts(proposal)):
		report.append([chip.kind,chip.gain,chip.benefit,chip.title])
	return report

func changes(g,preview,changed):
	var snapshot = departed if changed else g.gear.equipped+g.gear.supports
	var events = set_changes(snapshot,preview)
	if not events:
		return false
	var id = events[0][0]
	var chip = events[0].size()>3
	var title = events[0][3] if chip else Gear.Bio.LINES[id]
	var tint = Gear.Loadouts.COLOR[id] if chip else Gear.Bio.COLORS[id]
	var balance = events[0][1]
	var prefix = ("Gained " if balance else "Lost ") if changed else ("Gain " if balance else "Lose ")
	var text = prefix+events[0][2]
	if events.size()>1:
		text += "   ·   %d more"%(events.size()-1)
	g.box(229,596,276,36,Color(tint,.10))
	g.label(237,620,title,15,tint,true)
	var room = 251-g.bold.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
	var size = 15
	while size>12 and g.bold.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>room:
		size -= 1
	g.right(497,620,text,size,g.GREEN if balance else g.RED,true)
	return true
