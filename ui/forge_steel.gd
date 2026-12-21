extends RefCounted

# The plant, smelter and freighter share the same deck hardware. Small
# crops become rails, cooling ducts and moving pieces at ship scale.
const Heat = preload("res://ui/forge_heat.gd")
const Ash = Heat.Ash
const SCREEN = Rect2(-120,-45,1680,1010)
const INK = Color("08101ce6")
const STEEL = Color("3b4b58")
const BRASS = Color("916742")
const AMBER = Color("ffb55c")
const COLD = Color("79dcff")
const READY = Color("85f3c1")
const BRACE = Rect2(198,484,179,51)
const DUCT = Rect2(191,478,114,310)
const GRILL = Rect2(160,88,90,86)
const TREAD = Rect2(384,252,630,466)
const SILL = Rect2(65,12,129,239)
const KILN = Rect2(72,1118,196,174)
const ORE = Rect2(19,35,559,530)
const FAN = Vector2(762,320)
const PLANT_SIZE = Vector2(940,1672)
const DECK_SIZE = Vector2(1402,1122)
const ROCK_SIZE = Vector2(941,1672)
static var rotor:ArrayMesh
static var casing:ArrayMesh

static func tile(c,src,dest,ink,texture=Heat.DECK):
	var atlas = c.Textures.fetch(texture)
	# The imported deck is smaller than the original. Crops and mesh UVs
	# both use the coordinates of the full-size paintings.
	if texture==Heat.DECK:
		var ratio = atlas.get_size()/DECK_SIZE
		src = Rect2(src.position*ratio,src.size*ratio)
	c.draw_texture_rect_region(atlas,dest,src,ink)

static func disc(radius):
	# Map the blades separately from their outer race. Shared geometry
	# keeps the large coolers and their smaller repeaters inexpensive.
	var points = PackedVector2Array([Vector2.ZERO])
	var uv = PackedVector2Array([FAN/PLANT_SIZE])
	var tris = PackedInt32Array()
	for i in 56:
		var v = Vector2.from_angle(i*TAU/56.)
		points.append(v)
		uv.append((FAN+v*radius)/PLANT_SIZE)
		tris.append_array([0,i+1,(i+1)%56+1])
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = tris
	var mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

static func cooler(c,p,r,t,ink,shade):
	if not SCREEN.grow(r).has_point(p):
		return
	if not rotor:
		rotor = disc(113.)
		casing = disc(155.)
	var atlas = c.Textures.fetch(Heat.PLANT)
	var body = Transform2D(0,p).scaled_local(Vector2.ONE*r)
	var spin = Transform2D(t,p).scaled_local(Vector2.ONE*r*.735)
	c.draw_mesh(casing,atlas,body.translated(Vector2(6,10)),Color("050818d8"))
	c.draw_mesh(casing,atlas,body,shade)
	c.draw_mesh(rotor,atlas,spin,shade)
	for i in 3:
		var angle = i*TAU/3+.14
		c.draw_arc(p,r*.87,angle,angle+.35,9,Color(ink,.68),2.3,true)
	c.halo(p,r*.7,Color(ink,.23))

static func flare(c,p,ink,t):
	# Directional light and a small plume of floating scale.
	if not SCREEN.has_point(p):
		return
	c.halo(p,129,Color(ink,.31+.06*cos(t*1.42)))
	c.halo(p,47,Color(ink,.42))
	var sparks = PackedVector2Array()
	var colors = PackedColorArray()
	for i in 9:
		var k = fposmod(.157*i+t*(.32+.042*(i%4)),1.)
		var offset = Vector2(17*sin(i*7.1)*k+28*sin(i*7.3),-k*(76+28*sin(i*6.1)))
		var q = p+offset
		sparks.append(q)
		sparks.append(q+Vector2(-1,4*k))
		colors.append(Color(ink,.64*sin(k*PI)))
	c.draw_multiline_colors(sparks,colors,1.7)

static func chevrons(c,p,axis,tint,t):
	# Direction reverses after recovery. No repeated arrow floats on
	# the pilot or competes with the plotter's solid tracking line.
	var side = axis.orthogonal()
	for i in 3:
		var v = p+axis*(i-1)*19
		var color = Color(tint,.39+.21*cos(t*2.82-i*1.56))
		c.draw_polyline(PackedVector2Array([v-5*axis-12*side,v+5*axis,v-5*axis+12*side]),color,3.7,true)

static func warning(c,p,axis,n,ink):
	var v = axis.orthogonal()
	c.draw_line(p,p+axis*n*16,INK,11)
	for i in n:
		var shift = p+axis*(i+.5)*16
		c.draw_line(shift-v*4-axis*3,shift+v*4+axis*3,ink,6)

static func light_strip(c,p,axis,half,ink):
	c.draw_line(p-axis*half,p+axis*half,INK,8)
	c.draw_line(p-axis*(half-3),p+axis*(half-3),Color(ink,.74),3)
	c.halo(p,half*2.,Color(ink,.28))

static func stencil(c,p,words,tint,size=22):
	c.middle(p.x,p.y+8,words,size,Color(tint,.37),true)
