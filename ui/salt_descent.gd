extends RefCounted

const Coast = preload("res://ui/salt_coast.gd")
const Textures = preload("res://world/textures.gd")
const REEF = "res://assets/wreck.png"
const AIR = Color("65fff0")
const SEA = Color("2896dd")
static var globe:ArrayMesh

# The chart and the sky use the same curved, lit patch of the archipelago.
# Moving from pole to limb in spherical steps gives the horizon more detail.
static func hemisphere():
	if globe:
		return globe
	var positions = PackedVector2Array()
	var colors = PackedColorArray()
	var tex = PackedVector2Array()
	var index = PackedInt32Array()
	var steps = 64
	var bands = 16
	for j in bands+1:
		var a = j*PI*.5/bands
		for i in steps:
			var unit = Vector2.from_angle(TAU*i/steps)
			var q = unit*sin(a)
			var sun = smoothstep(-.25,.75,-q.dot(Vector2(.61,.69))+.39*cos(a))
			var tint = Color("1d3160").lerp(Color("fff5d6"),sun)
			positions.append(q)
			colors.append(tint)
			tex.append(Vector2(.51,.52)+unit.rotated(-.15)*j/float(bands)*Vector2(.485,.27))
			if not j:
				continue
			var u = j*steps+i
			var v = j*steps+(i+1)%steps
			index.append_array([u-steps,u,v])
			if j>1:
				index.append_array([v,u-steps,v-steps])
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = tex
	arrays[Mesh.ARRAY_INDEX] = index
	globe = ArrayMesh.new()
	globe.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return globe

static func planet(c,p,r,t=0.0):
	var basis = Transform2D(0,p).scaled_local(Vector2.ONE*r)
	c.halo(p,r*1.79,Color(SEA,.81))
	c.draw_mesh(hemisphere(),Textures.fetch(REEF),basis)
	c.draw_arc(p,r*.91,0,TAU,80,Color(SEA,.18),r*.19,true)
	c.draw_arc(p,r*.984,0,TAU,80,Color(SEA,.73),r*.052,true)
	c.draw_arc(p,r*.975,2.77,5.22,48,Color(AIR,.47),r*.05,true)
	c.draw_arc(p,r,3.13,5.66,48,Color(AIR,.87),r*.025,true)
	c.draw_arc(p,r,3.58,4.26,25,Color("fff7df"),r*.027,true)
	var flare = p+Vector2(-.731,-.682)*r
	c.halo(flare,r*.51,Color(AIR,.61))
	c.halo(flare,r*.18,Color("fff1d0ef"))
	for i in 24:
		var u = Vector2.from_angle(1.78*i)
		var k = .63+.27*sin(i*2.3)
		if (u.x+u.y)*k<.27:
			continue
		var point = p+u*k*r
		var warm = Color(1,.8,.37,.7+.27*sin(t*1.83+i))
		c.halo(point,r*.063,warm)
		c.draw_circle(point,r*.009,warm)

static func draw_site(c,site,p,rect,hot):
	var t = 0.0 if c.options.values.reduced_motion else c.clock
	var tint = c.ICE if hot else Coast.FOAM
	planet(c,p,67,t)
	for i in 2:
		var a = t*.32+i*PI
		c.draw_arc(p,76,a,a+2.55,42,Color(tint,.76),1.9,true)
		c.draw_arc(p,83,a+.5,a+1.48,24,Color(tint,.66),1.3,true)
		var pin = p+Vector2.from_angle(a)*76
		c.draw_circle(pin,3.4,tint,true,-1,true)
		c.halo(pin,17,tint)
	for i in 3:
		var k = fposmod(i/3.0+t*.47,1.0)
		var tip = p+Vector2(0,26+56*k)
		var pts = PackedVector2Array([tip-Vector2(16,8),tip,tip+Vector2(16,-8)])
		c.draw_polyline(pts,Color(c.INK,1-k),7,true)
		c.draw_polyline(pts,Color(tint,1-k*k),3.5,true)
	c.cut_panel(rect.grow(2),c.INK)
	c.cut_panel(rect,tint,6)
	c.cut_panel(rect.grow(-1.4),Color("123331") if hot else Color("071720f7"),6)
	var x = rect.position.x
	var y = rect.position.y
	c.halo(Vector2(x+29,y+28),29,Color(tint,.31))
	Coast.icon(c,Vector2(x+29,y+28),13,tint)
	c.caption(x+56,y+21,"PLANETFALL",16,tint)
	c.label(x+55,y+44,site.title,20,c.ICE,true)
