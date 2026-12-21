extends RefCounted

# The lights of the city fall away along the planet's curved horizon.
# Cache the two curved strips in GPU memory across all return visits.
const WORLD = "res://assets/canals.png"
const CENTER = Vector2(-578,1408)
const RADIUS = 1338.0
const DAWN = -1.024
const START = -1.25
const ARC = .98
const HORIZON = 56
static var land:ArrayMesh
static var air:ArrayMesh

static func band_mesh(vertices,colors,uvs):
	var indices = PackedInt32Array()
	var stride = HORIZON+1
	for row in range(1,vertices.size()/stride):
		for col in HORIZON:
			var a = row*stride+col
			indices.append_array([a-stride,a,a+1,a-stride,a+1,a+1-stride])
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	if uvs:
		arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

static func city():
	if land:
		return land
	var points = PackedVector2Array()
	var colors = PackedColorArray()
	var uv = PackedVector2Array()
	for i in 24:
		var depth = i/23.0
		for j in HORIZON+1:
			var k = j/float(HORIZON)
			var a = START+ARC*k
			var sun = 1.0-smoothstep(.0,.27,absf(a-DAWN)+depth*.32)
			var base = Color("7dbaed").lerp(Color("daecf7"),sun*.91)
			var brightness = .96-.32*depth
			points.append(Vector2.from_angle(a)*(RADIUS*cos(depth*1.086)))
			colors.append(Color(base.r*brightness,base.g*brightness,base.b*brightness))
			uv.append(Vector2(.02+depth*.96,.02+k*.96))
	land = band_mesh(points,colors,uv)
	return land

static func atmosphere():
	if air:
		return air
	var points = PackedVector2Array()
	var colors = PackedColorArray()
	for zone in [[-285,.0],[-125,.06],[-61,.13],[-28,.23],[-9,.49],[-3,.85],
			[0,1.0],[3,.86],[9,.49],[25,.25],[62,.095],[123,.0]]:
		var width = absf(zone[0])
		var cold = Color("a8faff").lerp(Color("1778ff"),smoothstep(.0,10,width))
		var hot = Color("fff7d5").lerp(Color("ff9b5e"),smoothstep(0,21,width))
		for j in HORIZON+1:
			var a = START+ARC*j/HORIZON
			var shine = 1.0-smoothstep(.0,.124,absf(a-DAWN))
			var tint = cold.lerp(hot,shine)
			points.append(Vector2.from_angle(a)*(RADIUS+zone[0]))
			colors.append(Color(tint,zone[1]))
	air = band_mesh(points,colors,null)
	return air

static func paint(c,t):
	var origin = CENTER
	if not c.options.values.reduced_motion:
		origin += Vector2(7*cos(t*.04),5*sin(t*.04))-c.run.pos*.016
	var pose = Transform2D(0,origin)
	c.draw_mesh(city(),c.Textures.fetch(WORLD),pose)
	c.draw_mesh(atmosphere(),null,pose)
	var sun = origin+Vector2.from_angle(DAWN)*RADIUS
	c.halo(sun,181,Color("ffa85b9e"))
	c.halo(sun,66,Color("fff4bdc7"))
	c.halo(sun,23,Color("fff7de"))
	for r in [14,4]:
		c.draw_texture_rect(c.glow,Rect2(sun-Vector2(185,r),Vector2(370,2*r)),false,Color("ffdfaaab"))
	# The opposite rim holds a second port, most of it in shadow.
	var b = Vector2(1460,467)
	c.halo(b,371,Color("377fa248"))
	c.outpost(b,1.47,-1,0,t*.25)
	c.outpost(Vector2(1218,133),.32,1,0,t*1.36)
	c.rock(Vector2(1346,169),.41,t*.013,0)
	c.rock(Vector2(88,151),.57,-.33-t*.02,0)
