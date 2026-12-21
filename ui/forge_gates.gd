extends RefCounted

const Steel = preload("res://ui/forge_steel.gd")
const Deck = preload("res://ui/explore_fx_deck.gd")
const Ash = Steel.Ash
# A divider's lamps extend 21 pixels beyond its metal casing.
const FRAME = Rect2(-25,-25,1490,950)

# Never draw a shutter across the open east chamber. Each row between
# rooms has one gap in the west and a clear opening across the pit.
static func hatches(map):
	var result = []
	var graph = map.paths
	for i in graph.get_point_ids():
		if i%5>=3:
			continue
		var p = graph.get_point_position(i)
		if graph.are_points_connected(i,i+1):
			var center = p.lerp(graph.get_point_position(i+1),.5)
			result.append({"at":center,"axis":Vector2.RIGHT,"gap":138})
		if i%5==0 and i<10 and graph.are_points_connected(i,i+5):
			var center = p.lerp(graph.get_point_position(i+5),.5)
			result.append({"at":center,"axis":Vector2.UP if i==0 else Vector2.DOWN,"gap":150})
	return result

static func border(bounds):
	var a = bounds.position
	var b = bounds.end
	var span = bounds.size
	return [Rect2(a-Vector2(54,0),Vector2(54,span.y)),Rect2(a-Vector2(54,54),Vector2(span.x+108,54)),
		Rect2(Vector2(b.x,a.y),Vector2(54,span.y)),Rect2(Vector2(a.x-54,b.y),Vector2(span.x+108,54))]

static func hatch(c,p,gate,won,t):
	var hot = gate.at.y==0
	var tint = Steel.READY if won else Steel.AMBER if hot else Steel.COLD
	var direction = -gate.axis if won else gate.axis
	c.draw_set_transform(p,direction.angle())
	var gap = gate.gap
	for side in [-1,1]:
		var anchor = Vector2(0,side*gap)
		var y = anchor.y
		c.box(-25,minf(y,y+10*side),50,10,Steel.INK)
		c.box(-17,minf(y,y+4*side),34,4,tint)
		c.halo(anchor,54,Color(tint,.49))
		var strip = y-side*21
		c.box(-68,strip-1,136,2,Color(tint,.42))
		for i in 3:
			var pos = Vector2(i*19-19,strip-side*12)
			c.chevron(pos,Color(tint,.52+.28*cos(t*3.0-i*1.55)),.75)
	c.draw_set_transform(Vector2.ZERO)

static func crop(r):
	# The outer wall can be 4000 m long. Cull whole segments to keep the
	# effect independent of camera position, even at the four corners.
	var slice = r.intersection(FRAME)
	if not slice.has_area():
		return Rect2()
	var axis = 0 if r.size.x>r.size.y else 1
	var count = maxi(1,roundi(r.size[axis]/79.))
	var pitch = r.size[axis]/count
	var start = clampi(floori((slice.position[axis]-r.position[axis])/pitch),0,count-1)
	var end = clampi(ceili((slice.end[axis]-r.position[axis])/pitch),start+1,count)
	var result = r
	result.position[axis] += start*pitch
	result.size[axis] = (end-start)*pitch
	return result

static func paint(c,d,t):
	var map = c.run.map
	for edge in border(map.bounds):
		var r = crop(Rect2(edge.position+d,edge.size))
		if r.has_area():
			Deck.divider(c,r,Color("c09869"),false)
	for wall in map.walls:
		var r = crop(Rect2(wall.position+d,wall.size))
		if not r.has_area():
			continue
		var tint = Color("5ac7ec") if absf(wall.get_center().y)>346 else Color("e39a4e")
		Deck.divider(c,r,tint,false)
	var won = Ash.won(c.run.record)
	for gate in hatches(map):
		var p = gate.at+d
		var half = gate.axis.abs()*69+gate.axis.orthogonal().abs()*(gate.gap+28)
		if Rect2(p-half,half*2).intersects(Rect2(0,0,1440,900)):
			hatch(c,p,gate,won,t)
