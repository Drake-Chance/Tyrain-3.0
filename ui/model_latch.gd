extends RefCounted

# Follow actual swaps only. A comparison, hover, inventory move, or pin
# change never starts a refit. No input delay while the clamps engage.
const Gear = preload("res://gear.gd")
const Hardware = preload("res://world/hardware.gd")
const Dock = preload("res://ui/model_dock.gd")
const DURATION = .59
const DELAY = .032
var fitted = []
var mounts = []
var serial = 0
var start = 0.

func enter(h):
	fitted = h.gear.equipped+h.gear.supports
	serial = h.serial
	mounts.clear()

func sync(h):
	if serial!=h.serial:
		var prior = fitted
		enter(h)
		start = h.clock
		for i in prior.size():
			if not is_same(prior[i],fitted[i]):
				mounts.append(i)
	if h.options.values.reduced_motion or h.clock-start>DURATION+DELAY*mounts.size():
		mounts.clear()

func paint(h):
	if not mounts or h.frame_id!=h.gear.airframe:
		return
	var reduced = h.options.values.low_flash
	for n in mounts.size():
		var t = (h.clock-start-n*DELAY)/DURATION
		var i = mounts[n]
		var item = fitted[i]
		if t<0 or t>=1 or item!=h.candidate[i]:
			continue
		var organic = Gear.Bio.alien(item)
		var tint = Gear.Bio.Strain.color(item) if organic else Dock.GOLD if item else h.SILVER
		var fade = (1.-smoothstep(.48,1.,t))*(.55 if reduced else 1.)
		var travel = smoothstep(.04,.37,t)
		var closed = travel if item else 1.-travel
		var radius = clampf(Hardware.SIZES[i].x*.44,12,23)+11.*(1.-closed)
		for side in [-1,1] if Hardware.paired(i) else [1]:
			var p = h.model.point(h.frame_id,i,side)
			Dock.light(h,p,Vector2.ONE*(radius+19),Color(tint,.45*fade))
			for j in 4:
				var angle = j*PI*.5+closed*.27
				h.draw_arc(p,radius,angle-.43,angle+.43,9,Color(Dock.DEEP,fade),4.6,true)
				h.draw_arc(p,radius,angle-.43,angle+.43,9,Color(tint,fade),2.4,true)
			# A short burst of sparks on contact with a mechanical socket.
			if not reduced and item and not organic and t>.36 and mounts.size()<=3:
				var q = (t-.36)/.64
				for j in 7:
					var v = Vector2.from_angle(j*TAU/7+.41)
					var a = p+v*(radius+3+q*(18+4*sin(j)))
					var b = a+v*(1.-q)*7.
					if Dock.GLASS.grow(-2).has_point(b):
						h.draw_line(a,b,Color(tint.lightened(.52),fade),1.65,true)
