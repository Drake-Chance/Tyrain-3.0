extends RefCounted

# Compare the actual equipment before and after a committed change. A hovered
# alternative is never part of either snapshot.
const Gear = preload("res://gear.gd")
const Hardware = preload("res://world/hardware.gd")
const DURATION = 2.2
var installed = []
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
		return
	var changed = []
	for i in ports.size():
		if not is_same(installed[i],ports[i]) or ports[i]!=prior[i] or frame_id!=g.gear.airframe:
			changed.append(i)
			if ports[i]:
				g.field_loot.forget(ports[i])
	if not changed:
		return
	var values = totals
	begin(g)
	mounts = changed
	for i in totals.size():
		difference.append(totals[i]-values[i])
	timer = DURATION
	cursor = g.get_local_mouse_position()
	selection = g.selected
	still = true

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
			if not still_frame and not g.options.values.low_flash and t<.32:
				for n in 9:
					var u = Vector2.from_angle(n*TAU/9)
					var d = radius+4+sin(n*2.31)*6+t*79
					g.draw_line(p+u*d,p+u*(d+6-16*t),Color(tint.lightened(.42),1.0-t/.32),1.8,true)
