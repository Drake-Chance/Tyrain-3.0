extends SubViewport

# The inspection rig uses the flight geometry and the same socket coordinates
# as the HUD. Build its separate equipment meshes only while the rig is open.
const Hardware = preload("res://world/hardware.gd")
const Hull = preload("res://world/kestrel.gd")
const Bio = preload("res://world/biology.gd")
const Textures = preload("res://world/textures.gd")
const HEIGHTS = [10,13,9,13,9,7,13,9,15,15,10]
const OFFSETS = [Vector3(20,28,30),Vector3(45,-12,35),Vector3(0,53,20),Vector3(0,0,87),
	Vector3(28,3,66),Vector3(52,-34,14),Vector3(19,-47,27),Vector3(70,23,33),
	Vector3(34,-30,0),Vector3(34,-30,0),Vector3(0,-41,82)]
const DIMENSIONS = Vector2i(1120,784)
var stage = Node3D.new()
var camera = Camera3D.new()
var variant = 0
var hull
var pieces = []
var fins = MeshInstance3D.new()
var vines = Node3D.new()
var samples = {}
var shape_cache = {}
var lamp_cache = {}
var shell = Shader.new()
var focused = 0
var side_focus = 1
var core = -1

func _ready():
	size = DIMENSIONS
	transparent_bg = true
	own_world_3d = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.14
	camera.position.z = 3.0
	add_child(camera)
	camera.make_current()
	add_child(stage)
	var generator = Hull.new()
	generator.model = variant
	hull = MeshInstance3D.new()
	hull.mesh = generator.airframe()
	generator.free()
	stage.add_child(hull)
	stage.add_child(vines)
	stage.add_child(fins)
	shell.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D paint : source_color, filter_linear_mipmap;
uniform vec3 finish : source_color = vec3(1.);
uniform float glow = 0.0;
void fragment() {
	vec4 texel = texture(paint, UV);
	vec3 n = normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	if(n.z<0.0) n=-n;
	float warm = max(0.,dot(n,normalize(vec3(-.7,.56,.85))));
	float back = max(0.,dot(n,normalize(vec3(.83,-.41,.32))));
	float rim = pow(1.-max(0.,n.z),2.7);
	float gloss = pow(max(0.,dot(n,normalize(vec3(-.16,.34,1.)))),24.);
	vec3 metal = mix(vec3(.05,.067,.11),texel.rgb,texel.a)*COLOR.rgb*finish;
	vec3 light = vec3(.40,.46,.56) + vec3(.83,.77,.71)*warm + vec3(.28,.42,.69)*back;
	ALBEDO = metal*light + vec3(.12,.28,.44)*rim + vec3(.05,.09,.12)*gloss + glow*vec3(.07,.26,.31);
}
"""
	var skin = ShaderMaterial.new()
	skin.shader = shell
	skin.set_shader_parameter("paint",Textures.fetch(Hull.Hull.LIVERY[variant]))
	hull.material_override = skin
	if core>=0:
		add_core()

func coordinates(n,side):
	var socket = Hardware.port(variant,n,side)
	var level = Hardware.SOCKETS[variant][n].z if n<8 else 25
	if n==2:
		level += [4,7,27,8][variant]
	if n in [0,1,4,6] and variant==2:
		level += 13
	if n==3:
		level += [2,2,14,3][variant]
	return Vector3(socket.x,-socket.y,level)/336.0

func install(candidates,selected):
	focused = selected
	fins.mesh = Hardware.Wings.build(candidates,Hardware.SOCKETS[variant][0])
	for group in pieces:
		for part in group:
			part.node.free()
	pieces.clear()
	for vine in vines.get_children():
		vine.free()
	hull.material_override.set_shader_parameter("finish",Hardware.skin(candidates))
	for i in candidates.size():
		var group = []
		pieces.append(group)
		var item = candidates[i]
		for side in [-1,1] if Hardware.paired(i) else [1]:
			var node = Node3D.new()
			stage.add_child(node)
			var dock = coordinates(i,side)
			var delta = OFFSETS[i]/336.0
			delta.x *= -1 if (i==8 or side<0) else 1
			group.append({"node":node,"dock":dock,"delta":delta,"side":side})
			if not item:
				continue
			if Bio.alien(item) and i not in [8,9]:
				connect_vein(i,side,Bio.Strain.color(item))
			var tile = Hardware.tile(item)
			var mesh = MeshInstance3D.new()
			mesh.mesh = hardware_mesh(i,tile)
			if i==5 and side<0:
				mesh.scale.x = -1
			if i==10:
				mesh.rotation.z = PI
			var coating = ShaderMaterial.new()
			coating.shader = shell
			coating.set_shader_parameter("paint",Textures.fetch(Hardware.ATLAS[tile.z]))
			if item.has("strain"):
				growth(node,i,item.strain)
				coating.set_shader_parameter("finish",Bio.Strain.FINISH[item.strain])
			elif item.has("relic"):
				coating.set_shader_parameter("finish",Color("ffdc98"))
			if i==selected:
				coating.set_shader_parameter("glow",.38)
			mesh.material_override = coating
			node.add_child(mesh)
			var tint = Bio.Strain.color(item) if Bio.alien(item) else [Color("a5c4de"),Color("46d5ff"),Color("ce90ff"),Color("ff942b")][item.tier]
			if item.has("affix"):
				tint = Hardware.Affix.COLORS[item.affix]
			if item.has("chip"):
				tint = [Color("ff864f"),Color("46bcff"),Color("ce82ff"),Color("67ef9d")][item.chip]
			if item.has("razor"):
				for s in [-1,1]:
					var d = Hardware.SIZES[i]
					var base = Vector3(.27*d.x*s,-.23*d.y,5)
					var bone = Vector3(.54*d.x*s,.06*d.y,11)
					var tip = Vector3(.38*d.x*s,.39*d.y,16)
					ribbon(node,base,bone,Bio.Razor.COLOR)
					ribbon(node,bone,tip,Bio.Razor.COLOR)
			if item.has("crown"):
				diadem(node,i)
			if item.has("signature"):
				for signum in [-1,1]:
					var accent = Hardware.Signature.TINT[item.signature]
					var shoulder = Vector3(signum*Hardware.SIZES[i].x*.36,1,2)
					ribbon(node,shoulder+Vector3(-signum*4,-10,1),shoulder,accent)
					ribbon(node,shoulder,shoulder+Vector3(-signum*2,12,1),accent)
			if item.tier>0:
				beacon(node,Vector3(0,0,HEIGHTS[i]*.92),1.15,tint)
			for pip in 1+(item.level-4)/3 if item.level>=4 else 0:
				beacon(node,Vector3(-3+3.0*pip,-5,HEIGHTS[i]*.96),1.0,Color("ffdb83"))
			if item.has("tune"):
				for pip in (item.tune.grade+1):
					beacon(node,Vector3(4,-3+pip*2.3,HEIGHTS[i]*.9),.96,Color("55f9ff"))
			if i==6:
				var jets = Hardware.exhaust(item,variant)
				for v in range(-1,2):
					beacon(node,Vector3(5*v,-Hardware.SIZES[i].y*.375,3),3.1,jets)

func beacon(parent,point,radius,tint):
	if not lamp_cache.has(tint):
		var orb = SphereMesh.new()
		orb.radial_segments = 10
		orb.rings = 5
		orb.radius = 1
		orb.height = 2
		var material = StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = tint
		orb.material = material
		lamp_cache[tint] = orb
	var lens = MeshInstance3D.new()
	lens.mesh = lamp_cache[tint]
	lens.scale = Vector3.ONE*radius/336.0
	lens.position = point/336.0
	parent.add_child(lens)

func pose(yaw,tilt,scale_factor,spread):
	var rotation = Basis(Vector3.RIGHT,-tilt)*Basis(Vector3.BACK,yaw)
	stage.basis = rotation
	vines.visible = spread<.12
	var height = 1.18+.31*spread
	for group in pieces:
		for part in group:
			part.node.position = part.dock+spread*part.delta
			height = maxf(height,absf((rotation*part.node.position).y)*2+.235)
	var center = pieces[focused][0].node.position
	if pieces[focused].size()==2 and side_focus>0:
		center = pieces[focused][1].node.position
	stage.position = -(rotation*center)*clampf((scale_factor-1)*.97,0,1)
	camera.size = height/scale_factor
	render_target_update_mode = SubViewport.UPDATE_ONCE

func project(part,anchor=false):
	var local = part.dock if anchor else part.node.position
	return camera.unproject_position(stage.global_transform*local)/Vector2(size)

# Loft successive cross sections from the silhouette of the variant. The
# dorsal surface follows the texture coordinates. A bevel and closed keel give
# each mount a profile when the viewer pitches down to the side of the ship.
func hardware_mesh(n,tile):
	if shape_cache.has(tile):
		return shape_cache[tile]
	if not samples.has(tile.z):
		var texture = Textures.fetch(Hardware.ATLAS[tile.z])
		var image = texture.get_image()
		if image.is_compressed():
			image.decompress()
		samples[tile.z] = image
	var sheet = samples[tile.z]
	var extent = Vector2(sheet.get_size())
	var size_px = extent/Vector2(4,2 if tile.z==3 else 3)
	var origin = Vector2(tile.x,tile.y)*size_px+Vector2(3,4)
	size_px -= Vector2(6,8)
	var dims = Hardware.SIZES[n]
	var positions = PackedVector3Array()
	var uv_map = PackedVector2Array()
	var colors = PackedColorArray()
	var indices = PackedInt32Array()
	var rows = []
	for i in 49:
		var v = i/48.0
		var y = int(origin.y+size_px.y*v)
		var left = 1.0
		var right = 0.0
		for j in 65:
			var u = j/64.0
			if sheet.get_pixel(int(origin.x+size_px.x*u),y).a>.56:
				left = minf(u,left)
				right = u
		if right-left>.02:
			rows.append(Vector3(left,v,right))
	if rows.is_empty():
		rows = [Vector3(.1,.1,.9),Vector3(.1,.9,.9)]
	for j in range(-1,rows.size()+1):
		var end = j<0 or j>=rows.size()
		var section = rows[clampi(j,0,rows.size()-1)]
		var row = positions.size()
		var y = (.5-section.y)*dims.y
		var h = HEIGHTS[n]*minf(1.0,.41+(section.z-section.x)*.9)
		for k in 18:
			var angle = TAU*k/18
			var x = signf(cos(angle))*pow(absf(cos(angle)),.64)
			var z = sin(angle)
			var u = lerpf(section.x,section.z,.5+.5*x)
			var uv = (origin+Vector2(u,section.y)*size_px)/extent
			var top = (pow(z,.73)*h if z>=0 else z*h*.52)
			var pos = Vector3((u-.5)*dims.x,y,0 if end else top)/336.0
			var shade = .48+.52*smoothstep(-.2,.64,z) if not end else .26
			positions.append(pos)
			uv_map.append(uv)
			colors.append(Color(shade,shade,shade))
			if row>0:
				var a = row+k
				var b = row+(k+1)%18
				indices.append_array(PackedInt32Array([a-18,b-18,b,a-18,b,a]))
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_TEX_UV] = uv_map
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	shape_cache[tile] = mesh
	return shape_cache[tile]

# A curved bundle runs from each living part to a neighboring socket. Its
# points are in the airframe coordinate system, so the veins roll with it.
func connect_vein(index,side,tint):
	var source = coordinates(index,side)
	var sink = coordinates([3,0,3,6,3,1,3,5,3,3,6][index],side)
	if index==2:
		sink = Vector3(side*.089,.103,.095)
	if source.x==0 and sink.x==0:
		sink.x += side*.035
	var bridge = ArrayMesh.new()
	var surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var normal = (sink-source).normalized().cross(Vector3.BACK).normalized()
	for strand in [-1,1]:
		var last = []
		for i in 22:
			var t = i/21.0
			var wave = sin(PI*t)
			var bend = strand*.012+sin(8*t+index)*.012
			var p = source.lerp(sink,t)+wave*(normal*bend+Vector3.BACK*.021)
			var row = []
			for j in 6:
				var angle = TAU*j/6
				var width = .0035+.0011*sin(t*15+index)
				row.append(p+width*(normal*cos(angle)+Vector3.BACK*sin(angle)))
			if last:
				for j in row.size():
					var k = (j+1)%row.size()
					var edge = Color("4f274e")
					var bright = tint.darkened(.20+.18*sin(i*.95))
					var verts = [last[j],last[k],row[k],last[j],row[k],row[j]]
					for q in 6:
						var angle_index = k if q in [1,2,4] else j
						var power = [0,.74,1,.16,0,.0][angle_index]
						surface.set_color(edge.lerp(bright,power))
						surface.add_vertex(verts[q])
			last = row
	surface.commit(bridge)
	var fiber = MeshInstance3D.new()
	fiber.mesh = bridge
	var material = StandardMaterial3D.new()
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	fiber.material_override = material
	vines.add_child(fiber)

func ribbon(parent,a,b,tint):
	var rod = CylinderMesh.new()
	rod.radial_segments = 8
	rod.top_radius = 1.25/336
	rod.bottom_radius = 1.75/336
	rod.height = a.distance_to(b)/336.0
	var wire = MeshInstance3D.new()
	wire.mesh = rod
	wire.position = (a+b)/672.0
	wire.quaternion = Quaternion(Vector3.UP,a.direction_to(b))
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = tint
	wire.material_override = m
	parent.add_child(wire)
	beacon(parent,b,1.75,tint.lightened(.39))

func add_core():
	var shade = preload("res://world/rivals.gd").COLORS[core]
	for side in [-1,1]:
		var count = 3 if core in [0,3] else 2
		for n in count:
			var a = Vector3(side*[14,16,24,20][variant],[48,58,67,51][variant]+(n-(count-1)*.5)*9,[33,35,47,35][variant])
			var b = a+Vector3(side*(13+3*n),[-3,11,-11,2,6,-6][core],-9)
			ribbon(stage,a,b,shade)

func growth(parent,index,n):
	var size = Hardware.SIZES[index]
	var tint = Bio.Strain.TINT[n]
	var mesh = ArrayMesh.new()
	var shell_surface = SurfaceTool.new()
	shell_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1,1]:
		var last = []
		for i in 10:
			var q = Bio.Strain.contour(n,i/9.0)
			var p = Vector3(side*size.x*q.x,-size.y*q.y,HEIGHTS[index]*(.56+.45*sin(i*PI/9)))
			var row = []
			for j in 8:
				var angle = TAU*j/8
				var shift = Vector3(cos(angle),0,sin(angle)*.73)*size.x*maxf(.005,q.z)
				row.append((p+shift)/336.0)
			if last:
				for j in 8:
					var k = (j+1)%8
					var vertices = [last[j],last[k],row[k],last[j],row[k],row[j]]
					for v in 6:
						var stripe = k if v in [1,2,4] else j
						var shade = [.73,.22,.0,.39,.58,.82,.85,.78][stripe]
						shell_surface.set_color(tint.darkened(shade).lightened(.3 if stripe==2 else 0))
						shell_surface.add_vertex(vertices[v])
			last = row
			if n==Bio.Strain.TIDAL and i==5:
				beacon(parent,p+Vector3.BACK*size.x*.12,size.x*.086,tint.lightened(.67))
	shell_surface.commit(mesh)
	var fin = MeshInstance3D.new()
	fin.mesh = mesh
	var material = StandardMaterial3D.new()
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	fin.material_override = material
	parent.add_child(fin)

func diadem(parent,index):
	var previous
	var size = Hardware.SIZES[index]
	for n in Hardware.PRONGS.size():
		var point = Hardware.PRONGS[n]*size
		var tip = Vector3(point.x,-point.y,HEIGHTS[index]+(3.8 if n%2==0 else .5))
		if n:
			ribbon(parent,previous,tip,Hardware.ROYAL)
		if n%2==0:
			beacon(parent,tip,2.25,Color("fff8a0"))
		previous = tip
