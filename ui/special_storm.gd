extends RefCounted

const Rules = preload("res://world/explore_special.gd")
const GLOW = Color("9d51ff")
const HOT = Color("e5b6ff")
const CORE = Color("fef3ff")
const INK = Color("160c2e")

# Kinks and forks must stay inside the clear corridor between two targets.
# Keep the line straight when a chain squeezes through the lip of a hatch.
static func clearance(map,a,b):
	for margin in [13.,5.]:
		var box = map.bounds.grow(-margin)
		if box.has_point(a) and box.has_point(b) and map.clear_ray(a,b,margin):
			return margin
	return 0.

static func strand(a,b,scale,seed):
	var path = PackedVector2Array([a])
	var n = clampi(ceili(a.distance_to(b)/13.),2,48)
	var normal = a.direction_to(b).orthogonal()
	for i in range(1,n):
		var u = float(i)/n
		var jitter = .62*sin(seed+2.63*i)+.34*sin(seed*1.7+i*4.29)
		var kink = normal*(scale*jitter*minf(1.,minf(u,1.-u)*7))
		path.append(a.lerp(b,u)+kink)
	path.append(b)
	return path

static func strike(c,d,ray,still,quiet):
	var age = Rules.ARC_LIFE-ray.left
	var delay = 0. if still else .010*mini(6,ray.order)
	if age<delay or ray.a.distance_squared_to(ray.b)<1.:
		return
	var reach = 1. if still else minf(1.,(age-delay+.012)/.055)
	var f = smoothstep(0.,.16,ray.left)
	var energy = (.68 if quiet else 1.)*f
	var map = c.run.map
	if not map.clear_ray(ray.a,ray.b):
		return
	var seed = ray.order*3.21+ray.a.y*.12+ray.b.x*.011
	var t = 0. if still else age
	var width = clearance(map,ray.a,ray.b)
	var a = ray.a+d
	var b = ray.a.lerp(ray.b,reach)+d
	var path = strand(a,b,width,seed+t*13.)
	c.draw_polyline(path,Color(INK,.85*f),7,true)
	c.draw_polyline(path,Color(GLOW,.42*energy),15)
	c.draw_polyline(path,Color(GLOW,.91*energy),6,true)
	c.draw_polyline(path,Color(CORE,energy),2.3,true)
	if width>=5 and a.distance_to(b)>65:
		var fork = strand(a,b,width,seed*2.44-t*10.)
		c.draw_polyline(fork,Color(HOT,.72*energy),1.6,true)
	c.halo(b,49,Color(GLOW,energy*.85))
	if reach>=1:
		# Discharge around the real impact, visible just outside the hull.
		for i in 5:
			var axis = Vector2.from_angle(seed+i*TAU/5.)
			var p = b+axis*(26 if still else 17+t*86)
			c.draw_line(p,p+axis*11,Color(HOT,energy),2.5,true)

static func paint(c,d,h,elapsed,fade,still,quiet):
	var p = c.run.pos+d
	var t = 0.0 if still else elapsed
	var bright = fade*(.56 if quiet else 1.)
	# Coil pairs wind up between volleys. A pilot without a clear target
	# sees the charge on the ship but no fictitious arcs into the scenery.
	for i in 3:
		var angle = i*TAU/3.+t*1.47
		var radius = 71 if still else 66+6.5*cos(t*TAU/Rules.STORM_INTERVAL)
		var a = p+Vector2.from_angle(angle-.23)*radius
		var b = p+Vector2.from_angle(angle+.23)*radius
		var wire = strand(a,b,7,i*2.43+t*17.)
		c.draw_polyline(wire,Color(GLOW,.75*bright),5,true)
		c.draw_polyline(wire,Color(CORE,bright),1.7,true)
		c.halo(b,17,Color(GLOW,bright))
	for ray in h.arcs:
		strike(c,d,ray,still,quiet)
