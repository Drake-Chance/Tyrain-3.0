extends SubViewport

# The orthographic camera looks at the dorsal surface along -Z. Y is the
# longitudinal axis of the airframe. Roll therefore changes depth, never heading.
const PAINT = preload("res://assets/kestrel.png")
const STEPS = 6
const ANGLE = PI/21
const SIDE = 224
const COUNT = STEPS*2+1
const SIZE = 1254.0
var mesh_builder = SurfaceTool.new()

static func frame_index(lean):
	return clampi(roundi(lean*STEPS),-STEPS,STEPS)

static func project(x,height,frame):
	return cos(frame*ANGLE)*x+sin(frame*ANGLE)*height

func _ready():
	transparent_bg = true
	msaa_3d = Viewport.MSAA_4X
	own_world_3d = true
	size = Vector2i(SIDE*COUNT,SIDE)
	render_target_update_mode = SubViewport.UPDATE_ONCE
	var camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.0
	camera.position.z = 2
	add_child(camera)
	camera.make_current()
	var mesh = airframe()
	for index in range(-STEPS,STEPS+1):
		var pose = MeshInstance3D.new()
		pose.mesh = mesh
		pose.position.x = index
		pose.rotation.y = index*ANGLE
		add_child(pose)

func paint(canvas,point,lean,width,shadow=false):
	var i = frame_index(lean)
	var region = Rect2((i+STEPS)*SIDE,0,SIDE,SIDE)
	var dest = Rect2(point-Vector2.ONE*width*.5,Vector2.ONE*width)
	canvas.draw_texture_rect_region(get_texture(),dest,region,Color("00081278") if shadow else Color.WHITE)

func vertex(point,shade):
	# Work in blueprint coordinates and use the top-view livery as UVs.
	mesh_builder.set_uv(Vector2(.5+point.x/SIZE,point.y/SIZE))
	mesh_builder.set_color(Color(shade,shade,shade))
	mesh_builder.add_vertex(Vector3(point.x,SIZE*.5-point.y,point.z)/SIZE)

func join_rings(a,b,shade=1.0):
	for i in a.size():
		var j = (i+1)%a.size()
		for v in [a[i],a[j],b[j],a[i],b[j],b[i]]:
			vertex(v,shade)

# Stations give distance from nose, half breadth, spine elevation and half depth.
func loft(x,stations,shade=1.0):
	var last = []
	for station in stations:
		var ring = []
		for i in 18:
			var theta = i*TAU/18
			ring.append(Vector3(x+cos(theta)*station[1],station[0],station[2]+sin(theta)*station[3]))
		if not last.is_empty():
			join_rings(last,ring,shade)
		last = ring

func wings(side):
	var last = []
	# Each rib has a swept leading edge, a trailing edge, dihedral and camber.
	for rib in [[77,407,1088,7,52],[149,551,1111,12,44],[232,655,1013,6,27],
			[310,724,979,1,21],[407,789,995,2,14],[498,822,1038,9,10],
			[567,866,1075,17,8],[601,1115,1118,26,1]]:
		var row = []
		for pair in [[0,0],[.18,.85],[.52,1],[.9,.55],[1,0],[.88,-.42],[.24,-.64]]:
			row.append(Vector3(rib[0]*side,lerpf(rib[1],rib[2],pair[0]),rib[3]+rib[4]*pair[1]))
		if not last.is_empty():
			join_rings(last,row)
		last = row
	# Upright orange tip fences and two barrel assemblies.
	loft(558*side,[[750,1,48,1],[842,14,55,45],[916,15,45,35],[987,6,24,4]],.87)
	loft(180*side,[[425,8,53,8],[552,16,53,16],[574,21,53,22],[700,26,53,23],[790,17,47,16],[806,2,43,2]])
	loft(87*side,[[582,11,29,20],[807,53,29,55],[1054,64,24,65],[1160,58,23,56],[1191,36,19,24],[1198,4,14,3]])
	loft(157*side,[[928,3,23,3],[1015,24,47,55],[1155,16,42,51],[1223,1,19,1]])

func airframe():
	mesh_builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for d in [-1,1]:
		wings(d)
	loft(0,[[11,.6,0,.6],[154,42,0,33],[356,95,0,66],[462,106,3,87],[592,143,6,95],
		[751,146,4,86],[866,119,2,69],[991,110,0,52],[1144,68,-2,32],[1151,1,-1,1]])
	loft(0,[[354,.2,66,.1],[402,38,79,37],[462,55,89,57],[518,60,94,68],[576,43,100,43],[608,20,96,18],[624,3,95,1]])
	var result = mesh_builder.commit()
	var shader = Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D paint : source_color, filter_linear_mipmap;
void fragment() {
	vec4 texel = texture(paint, UV);
	vec3 metal = mix(vec3(0.013,0.023,0.046),texel.rgb,texel.a);
	vec3 n = normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	if(n.z<0.0) n=-n;
	float light = max(0.0,dot(n,normalize(vec3(-0.58,0.18,0.82))));
	float rim = pow(1.0-max(0.0,n.z),3.0);
	ALBEDO = metal*COLOR.rgb*(0.35+0.85*light)+vec3(0.025,0.07,0.11)*rim;
}
"""
	var skin = ShaderMaterial.new()
	skin.shader = shader
	skin.set_shader_parameter("paint",PAINT)
	result.surface_set_material(0,skin)
	return result
