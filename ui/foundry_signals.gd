extends RefCounted

const INK = Color("070b1c")
const PALE = Color("fff7d5")
const WARM = Color("ffcc61")
const LIVE = Color("ff4760")
const MINT = Color("75ffd3")

# Commit to the real contact radius, including glancing the round ends.
static func capsule(a,b,r):
	var normal = a.direction_to(b).orthogonal()*r
	var shape = PackedVector2Array()
	for j in 17:
		shape.append(a-normal.rotated(j*PI/16.))
	for j in 17:
		shape.append(b+normal.rotated(j*PI/16.))
	return shape

static func chevron(c,p,axis,size,ink):
	var n = axis.orthogonal()*size
	var q = p-axis*size*.52
	var ticks = PackedVector2Array([q-n,p+axis*size*.52,q+n])
	c.draw_polyline(ticks,INK,6,true)
	c.draw_polyline(ticks,ink,2.9,true)

static func stamp(c,e,d):
	if e.touch>0:
		return
	var p = e.pos+d
	var q = e.tip+d
	if p.distance_squared_to(q)<1:
		return
	var live = e.rush>0
	var k = 1.0 if live else clampf(1-e.windup/e.duration,0,1)
	var r = e.radius+14
	var axis = p.direction_to(q)
	var ink = LIVE if live else WARM
	var outline = capsule(p,q,r)
	c.draw_colored_polygon(outline,Color(LIVE,.28 if live else .08+.09*k))
	outline.append(outline[0])
	c.draw_polyline(outline,Color(INK,.87),5,true)
	c.draw_polyline(outline,ink,2.5,true)
	var count = maxi(1,ceili(p.distance_to(q)/70))
	for j in count:
		var u = float(j+1)/count
		if p.distance_to(q)*u<63:
			continue
		chevron(c,p.lerp(q,u),axis,15,PALE if u<=k else ink)
	# Hinged teeth on the end of the charge close up as the ram fires.
	var extent = .29 if c.options.values.reduced_motion else k*.56
	var angle = axis.angle()
	for side in [-1,1]:
		var a = angle+side*.62
		c.draw_arc(q,r-7,a-extent,a+extent,14,Color(ink,.82),4,true)

static func spark_line(c,a,b,ink,t,power):
	var axis = a.direction_to(b)
	var side = axis.orthogonal()
	var n = clampi(ceili(a.distance_to(b)/11.),4,80)
	var bolt = PackedVector2Array([a])
	for i in range(1,n):
		var wiggle = sin(t*13+i*2.1)*4.0+sin(t*8-i*1.73)*2.7
		bolt.append(a.lerp(b,float(i)/n)+side*wiggle)
	bolt.append(b)
	c.draw_polyline(bolt,Color(ink,power*.58),12,true)
	c.draw_polyline(bolt,Color(ink,power),6,true)
	c.draw_polyline(bolt,Color(PALE,power),2.2,true)

static func torn(c,forge,d,still,quiet):
	# The contact point is the crossing, not the pilot's post-dash location.
	var p = forge.contact+d
	var elapsed = (forge.solo_time if forge.solo>=0 else forge.break_time)-forge.stun
	var f = clampf(1-elapsed/.53,0,1)
	if f<=0:
		return
	var power = f*(.56 if quiet else 1.)
	c.halo(p,93,Color(MINT,.56*power))
	c.draw_arc(p,45 if still else 24+74*(1-f),0,TAU,44,Color(MINT,power),3,true)
	if still:
		return
	for e in forge.twins:
		if not e:
			continue
		var a = e.pos+d
		if a.distance_squared_to(p)<96*96:
			continue
		var tip = a.lerp(p,.12+.81*f)
		spark_line(c,a,tip,MINT,elapsed,power)
		c.halo(tip,29,Color(MINT,power))
	for i in 9:
		var axis = Vector2.from_angle(i*2.3999)
		var point = p+axis*(9+sqrt(1-f)*(57+15*sin(i)))
		c.draw_line(point,point+axis*13,Color(PALE,power),2.3,true)

static func opening(c,a,b,r,d):
	if c.run.dash>0:
		return
	var v = a.direction_to(b)
	var pilot = c.run.pos+d
	var gap = a.distance_to(b)
	var limit = .32*maxf(0,1-154/gap)
	var t = clampf((pilot-a).dot(v)/gap,.5-limit,.5+limit)
	var mid = a.lerp(b,t)
	var n = v.orthogonal()
	if n.dot(pilot-mid)>0:
		n = -n
	for side in [-1,1]:
		var point = mid+n*side*(r+17)
		if point.distance_squared_to(pilot)>55*55:
			chevron(c,point,n,10,WARM)

static func wire(c,d):
	var forge = c.run.forge
	if not forge.active or forge.solo>=0 or forge.twins.has(null):
		return
	var still = c.options.values.reduced_motion
	var quiet = c.options.values.low_flash
	if forge.stun>0:
		torn(c,forge,d,still,quiet)
		return
	var p = forge.twins[0].pos+d
	var q = forge.twins[1].pos+d
	if p.distance_squared_to(q)<1:
		return
	var axis = p.direction_to(q)
	var wing = axis.orthogonal()*forge.band
	var t = 0.0 if still else c.clock
	if not forge.link:
		var k = clampf(1-forge.warm/forge.delay,0,1)
		c.draw_dashed_line(p,q,INK,5,12,true,true)
		c.draw_dashed_line(p,q,WARM,2,12,true,true)
		for edge in [wing,-wing]:
			c.draw_dashed_line(p+edge,q+edge,Color(WARM,.62),1.7,7,true,true)
		for source in [p,q]:
			var tip = source.lerp((p+q)*.5,k)
			c.draw_line(source,tip,Color(WARM,.53),8,true)
			c.draw_line(source,tip,PALE,2,true)
			c.halo(tip,24,Color(WARM,.66))
		return
	var power = .67 if quiet else 1.
	c.draw_colored_polygon(capsule(p,q,forge.band),Color(LIVE,.36*power))
	for edge in [wing,-wing]:
		c.draw_line(p+edge,q+edge,Color(INK,.92),5,true)
		c.draw_line(p+edge,q+edge,LIVE,2.4,true)
	spark_line(c,p,q,LIVE,t,power)
	if not still:
		for i in 4:
			var point = p.lerp(q,fposmod(t*.59+i*.25,1.))
			c.halo(point,24,Color(LIVE,.87*power))
			c.draw_line(point-axis*8,point+axis*8,Color(PALE,power),3,true)
	opening(c,p,q,forge.band,d)
