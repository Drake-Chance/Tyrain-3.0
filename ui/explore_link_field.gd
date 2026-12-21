extends RefCounted

# Stasis follows the same line of sight as enemy shots. Reuse the deck's
# wall intersections so a field beside a hatch never paints through it.
const Rules = preload("res://world/reactions.gd")
const Floor = preload("res://ui/explore_fx_props.gd")
const RADIUS = Rules.RADIUS
const INK = Color("071728")
static var outlines = {}

static func geometry(map,origin):
	var key = [map.bounds,hash(map.walls),origin]
	if outlines.has(key):
		return outlines[key]
	var area = {"id":0,"pos":origin,"reach":RADIUS}
	var border = Floor.new().footprint(map,area)
	var rim = border.duplicate()
	rim.append(border[0])
	var ticks = PackedVector2Array()
	var pauses = PackedVector2Array()
	for j in 32:
		var v = Vector2.from_angle(j*TAU/32.)
		var edge = origin+v*RADIUS
		if not map.bounds.has_point(edge) or not map.clear_ray(origin,edge):
			continue
		ticks.append(v*(RADIUS-4))
		ticks.append(v*(RADIUS-(17 if j%4==0 else 10)))
		if j%8==0:
			# Four pairs of parallel bars mark the time field even without color.
			for side in [-1,1]:
				var p = v*(RADIUS-34)+Vector2.RIGHT*side*3.7
				if map.clear_ray(origin,origin+p+Vector2.DOWN*7) and map.clear_ray(origin,origin+p-Vector2.DOWN*7):
					pauses.append(p+Vector2.UP*7)
					pauses.append(p+Vector2.DOWN*7)
	# At most two fields overlap with a two-second lifetime and 1.4s rearm.
	if outlines.size()>=2:
		outlines.erase(outlines.keys()[0])
	var result = {"shape":border,"rim":rim,"ticks":ticks,"pauses":pauses}
	outlines[key] = result
	return result

static func paint(c,d,zone,still,quiet):
	var p = zone.pos+d
	if not Rect2(0,80,1440,726).grow(RADIUS+6).has_point(p):
		return
	var art = geometry(c.run.map,zone.pos)
	var tint = Rules.TINT[Rules.STASIS]
	var fade = smoothstep(0,.25,zone.life)
	var light = fade*(.62 if quiet else 1.)
	c.draw_set_transform(p)
	c.draw_colored_polygon(art.shape,Color(tint,.072*light))
	c.draw_polyline(art.rim,Color(INK,.81*fade),4.7,true)
	c.draw_polyline(art.rim,Color(tint,.50*fade),1.45,true)
	if not still:
		var cut = ceili(clampf(zone.life/2.,0,1)*art.shape.size())+1
		if cut>1:
			var active = art.rim.slice(0,cut)
			c.draw_polyline(active,Color(tint,.22*light),7,true)
			c.draw_polyline(active,Color(tint,.93*fade),2.1,true)
	if art.ticks:
		c.draw_multiline(art.ticks,Color(tint,.74*fade),2.1,true)
	if art.pauses:
		c.draw_multiline(art.pauses,Color(INK,.86*fade),6,true)
		c.draw_multiline(art.pauses,Color(tint,.95*fade),3.2,true)
	c.draw_set_transform(Vector2.ZERO)

static func slowed(c,p,v,quiet):
	# Keep the hostile projectile and its damage colors frontmost.
	var dir = v.normalized()
	var normal = dir.orthogonal()
	var tint = Rules.TINT[Rules.STASIS]
	if not quiet:
		c.halo(p-dir*13,26,Color(tint,.33))
	for i in 2:
		var q = p-dir*(19+i*6)
		var extension = normal*(7-i)
		c.draw_line(q-extension,q+extension,Color(tint,.88-i*.23),1.8,true)
