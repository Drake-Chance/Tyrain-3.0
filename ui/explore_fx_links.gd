extends RefCounted

const Rules = preload("res://world/reactions.gd")
const Field = preload("res://ui/explore_link_field.gd")
const Signals = preload("res://ui/explore_link_signal.gd")
const INK = Signals.INK
const SIGHT = Rect2(-165,-90,1770,1060)
const IMPACT = .42

# Both chips briefly resolve into opposite halves of the contact ring.
# Effect age comes from simulation time, including the charges in flight.
static func contact(c,p,b,age,still,quiet):
	if age>=IMPACT or not SIGHT.has_point(p):
		return
	var chip_ids = Signals.order(b)
	var tint = Rules.TINT[b.pair]
	var k = clampf(age/IMPACT,0,1)
	var alpha = 1.-smoothstep(.14,1.,k)
	var light = alpha*(.45 if quiet else 1.)
	var spread = .36 if still else 1.-pow(1.-k,2.3)
	var radius = b.radius+8.+spread*40.
	c.halo(p,radius*1.66,Color(tint,.58*light))
	for side in 2:
		var color = Rules.Fits.COLOR[chip_ids[side]]
		var a = side*PI+.24+.28*spread
		c.draw_arc(p,radius,a,a+2.46,28,Color(INK,.72*alpha),5,true)
		c.draw_arc(p,radius,a,a+2.46,28,Color(color,.93*alpha),2.8,true)
		c.draw_arc(p,radius-6,a+.36,a+1.15,13,Color(color,.72*alpha),1.8,true)
		var tip = p+Vector2.from_angle(a+2.46)*radius
		c.draw_circle(tip,3.2,Color(c.ICE,light),true,-1,true)
	if still or quiet:
		return
	if b.pair==Rules.BREACH:
		# Separate two plates along each crack. These shards decelerate
		# close to the hull, unlike the far-traveling Flare rounds.
		for i in 8:
			var axis = Vector2.from_angle(i*PI/4+.34)
			var n = axis.rotated((1 if i%2 else -1)*k*2.6)
			var anchor = p+axis*(b.radius+spread*(65 if i%2 else 51))
			var side = n.orthogonal()
			var chip = PackedVector2Array([anchor-n*7,anchor+side*3.,anchor+n*7,anchor+n*2-side*3])
			c.draw_colored_polygon(chip,Color(tint,alpha*.78))
			c.draw_line(chip[1],chip[2],Color(c.ICE,alpha),1.2,true)
	elif b.pair==Rules.FLARE:
		for i in 10:
			var axis = Vector2.from_angle(b.rotation+i*TAU/10)
			var root = p+axis*(b.radius+spread*24.)
			c.draw_line(root,root+axis*(14+spread*19),Color(tint,light),2.,true)

static func arc_points(a,b,age,still):
	var line = PackedVector2Array([a])
	var count = clampi(ceili(a.distance_to(b)/18.),4,24)
	var n = a.direction_to(b).orthogonal()
	var phase = a.x*.029+b.y*.041+(0. if still else age*10.)
	var size = minf(12.,a.distance_to(b)*.1)
	for i in range(1,count):
		var f = float(i)/count
		var jitter = sin(phase+8.7*i)*.8+sin(phase*1.3+i*4.12)*.45
		line.append(a.lerp(b,f)+n*size*jitter)
	line.append(b)
	return line

static func arc(c,d,link,still,quiet):
	var a = link.start+d
	var b = link.end+d
	if not (SIGHT.has_point(a) or SIGHT.has_point(b)) or a.distance_squared_to(b)<9:
		return
	var points = arc_points(link.start,link.end,.29-link.life,still)
	var tint = Rules.TINT[Rules.ARC]
	var alpha = smoothstep(0,.21,link.life)
	var light = alpha*(.42 if quiet else 1.)
	c.draw_set_transform(d)
	c.draw_polyline(points,Color(INK,.56*alpha),8,true)
	c.draw_polyline(points,Color(tint,.26*light),12,true)
	c.draw_polyline(points,Color(tint,.93*alpha),4.6,true)
	c.draw_polyline(points,Color(c.ICE,light),1.8,true)
	if not still and not quiet:
		var n = a.direction_to(b).orthogonal()
		for j in range(2,points.size()-2,5):
			var v = n*(1. if j%2 else -1.)
			var at = points[j]
			var tip = (at+points[j+2])*.5+v*13
			var fork = PackedVector2Array([at,at.lerp(tip,.42)+v*8,tip,points[j+2]])
			c.draw_polyline(fork,Color(tint,.8*alpha),1.5,true)
	c.draw_set_transform(Vector2.ZERO)
	c.halo(b,49,Color(tint,light*.81))

static func fragment(c,p,v,quiet):
	# The pellet in the weapons pass remains the bright leading point.
	var axis = v.normalized()
	var n = axis.orthogonal()
	var ember = Rules.TINT[Rules.FLARE]
	var tail = p-axis*31
	var shape = PackedVector2Array([p+n*4,p-n*4,tail])
	var color = Color(ember,.40 if quiet else .79)
	c.draw_polygon(shape,PackedColorArray([color,color,Color(ember,0.)]))
	c.draw_line(p,p-axis*21,Color(ember,.88),1.8,true)
	if not quiet:
		c.halo(p-axis*9,21,Color(ember,.42))

static func current(c,p,hero,age,b,quiet):
	# Shield ribbons travel together. A charge splits into two strands
	# which meet again as they enter the pilot's reserve.
	var delta = hero-p
	if age>.47 or delta.length()<125.:
		return
	var n = delta.normalized().orthogonal()
	var phase = clampf(age/.36,0,1.32)
	var alpha = (1.-smoothstep(1.,1.32,phase))*(.56 if quiet else 1.)
	var split = b.pair==Rules.SURGE
	var hue = Rules.TINT[b.pair]
	var end = hero-delta.normalized()*47
	for sign_x in [-1,1]:
		var points = PackedVector2Array()
		var colors = PackedColorArray()
		var span = 34. if split else 18.
		var lead = minf(phase,1.)
		if lead<.004:
			continue
		for j in 15:
			var step = j/14.
			var t = lerpf(maxf(0.,lead-.44),lead,step)
			var bend = sin(t*PI)*span*sign_x
			if split:
				bend *= cos(PI*t*2.2)
			points.append(p.lerp(end,t)+n*bend)
			colors.append(Color(hue,step*alpha))
		c.draw_polyline_colors(points,colors,3.1,true)
		var head = points[-1]
		c.halo(head,26,Color(hue,.72*alpha))
		c.draw_circle(head,3,Color(c.ICE,alpha),true,-1,true)

static func receive(c,hero,b,age,still,quiet):
	if b.amount<=0 or age>.82:
		return
	var k = (age-.24)/.58
	if k<=0:
		return
	var fade = smoothstep(0,.22,k)*(1.-smoothstep(.42,1.,k))
	var light = fade*(.48 if quiet else 1.)
	var tint = Rules.TINT[b.pair]
	var wide = 103. if still else 99.+12.*(1.-smoothstep(0.,.62,k))
	for side in [-1,1]:
		if b.pair==Rules.TRANSFER:
			# A pair of protective facets, outside the special-power meter.
			var p = hero+Vector2(side*wide,0)
			var outline = PackedVector2Array([p+Vector2(-11*side,-38),p+Vector2(3*side,-17),
				p+Vector2(3*side,17),p+Vector2(-11*side,38)])
			c.draw_polyline(outline,Color(tint,.35*light),10,true)
			c.draw_polyline(outline,Color(tint,fade),2.7,true)
			c.draw_line(p-Vector2(side*4,12),p+Vector2(-side*4,12),Color(c.ICE,light),2,true)
		else:
			# A split cell lights to the actual fraction that was stored.
			var p = hero+Vector2(side*wide,0)
			c.draw_rect(Rect2(p-Vector2(6,18),Vector2(12,36)),Color(INK,.75*fade))
			c.draw_rect(Rect2(p-Vector2(6,18),Vector2(12,36)),Color(tint,fade),false,1.7)
			c.draw_line(p-Vector2(3,21),p+Vector2(3,-21),Color(tint,fade),3)
			var height = 30.*clampf(b.amount,0,1)
			c.draw_rect(Rect2(p+Vector2(-3,15-height),Vector2(6,height)),Color(tint,fade))
			c.halo(p,24,Color(tint,.48*light))

static func floor_pass(c,d):
	var links = c.run.links
	if not links.bursts and not links.zones and not links.arcs:
		return
	var still = c.options.values.reduced_motion
	var quiet = c.options.values.low_flash
	var hero = c.run.pos+d
	for zone in links.zones:
		Field.paint(c,d,zone,still,quiet)
	for arc_hit in links.arcs:
		arc(c,d,arc_hit,still,quiet)
	for b in links.bursts:
		var age = b.duration-b.life
		contact(c,b.pos+d,b,age,still,quiet)
		if b.pair in [Rules.TRANSFER,Rules.SURGE] and b.amount>0:
			if not still:
				current(c,b.pos+d,hero,age,b,quiet)
			receive(c,hero,b,age,still,quiet)
		Signals.announce(c,d,b)
	for shot in c.run.rounds:
		var p = shot.pos+d
		if not SIGHT.has_point(p):
			continue
		if shot.get("link_flare",false):
			fragment(c,p,shot.v,quiet)
		elif shot.bad and links.zones and links.speed(c.run,shot.pos)<1.:
			Field.slowed(c,p,shot.v,quiet)

static func paint(c,d):
	var links = c.run.links
	if not links.enabled and not links.counts[Rules.BREACH]:
		return
	for e in c.run.enemies:
		var p = e.pos+d
		if e.hp<=0 or e.dormant or not SIGHT.has_point(p):
			continue
		if links.breached(e):
			Signals.breach(c,e,p)
		if e.has("link_until"):
			Signals.primer(c,e,p,c.run.pos+d)
