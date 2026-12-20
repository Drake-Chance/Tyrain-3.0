extends SubViewport

const Textures = preload("res://world/textures.gd")
# The orthographic camera looks at the dorsal surface along -Z. Y is the
# longitudinal axis of the airframe. Roll therefore changes depth, never heading.
const Hull = preload("res://world/airframes.gd")
var model = 0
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

const POSES = ["res://assets/poses/kestrel.png","res://assets/poses/shrike.png",
	"res://assets/poses/bastille.png","res://assets/poses/oriel.png"]

static func paint(canvas,id,point,lean,width,shadow=false,tint=Color.WHITE):
	var i = frame_index(lean)
	var region = Rect2((i+STEPS)*SIDE,0,SIDE,SIDE)
	var dest = Rect2(point-Vector2.ONE*width*.5,Vector2.ONE*width)
	canvas.draw_texture_rect_region(Textures.fetch(POSES[id]),dest,region,Color("00081278") if shadow else tint)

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
			var center = x if station.size()==4 else station[4]
			ring.append(Vector3(center+cos(theta)*station[1],station[0],station[2]+sin(theta)*station[3]))
		if not last.is_empty():
			join_rings(last,ring,shade)
		last = ring

# A cross section follows the leading edge, trailing edge, dihedral and camber.
func foil(side,ribs):
	var last = []
	for rib in ribs:
		var row = []
		for pair in [[0,0],[.18,.85],[.52,1],[.9,.55],[1,0],[.88,-.42],[.24,-.64]]:
			row.append(Vector3(rib[0]*side,lerpf(rib[1],rib[2],pair[0]),rib[3]+rib[4]*pair[1]))
		if not last.is_empty():
			join_rings(last,row)
		last = row

func wings(side):
	foil(side,[[77,407,1088,7,52],[149,551,1111,12,44],[232,655,1013,6,27],
			[310,724,979,1,21],[407,789,995,2,14],[498,822,1038,9,10],
			[567,866,1075,17,8],[601,1115,1118,26,1]])
	# Upright orange tip fences and two barrel assemblies.
	loft(558*side,[[750,1,48,1],[842,14,55,45],[916,15,45,35],[987,6,24,4]],.87)
	loft(180*side,[[425,8,53,8],[552,16,53,16],[574,21,53,22],[700,26,53,23],[790,17,47,16],[806,2,43,2]])
	loft(87*side,[[582,11,29,20],[807,53,29,55],[1054,64,24,65],[1160,58,23,56],[1191,36,19,24],[1198,4,14,3]])
	loft(157*side,[[928,3,23,3],[1015,24,47,55],[1155,16,42,51],[1223,1,19,1]])

func kestrel():
	for d in [-1,1]:
		wings(d)
	loft(0,[[11,.6,0,.6],[154,42,0,33],[356,95,0,66],[462,106,3,87],[592,143,6,95],
		[751,146,4,86],[866,119,2,69],[991,110,0,52],[1144,68,-2,32],[1151,1,-1,1]])
	loft(0,[[354,.2,66,.1],[402,38,79,37],[462,55,89,57],[518,60,94,68],[576,43,100,43],[608,20,96,18],[624,3,95,1]])

func shrike():
	loft(0,[[3,1,4,2],[157,43,10,34],[389,94,15,71],[578,148,21,102],[739,116,12,78],[994,33,1,33],[1121,3,1,4]])
	loft(0,[[224,1,61,2],[313,35,92,54],[417,59,108,62],[478,49,95,43],[547,14,85,20],[562,2,78,3]])
	for d in [-1,1]:
		foil(d,[[89,427,1005,0,54],[147,530,1023,3,52],[230,584,990,3,33],[315,718,1009,5,28],[474,963,1100,8,14],[620,1244,1252,17,2]])
		foil(d,[[56,208,449,0,39],[121,397,414,2,1]])
		loft(82*d,[[494,1,10,1],[657,39,19,50],[860,87,18,68],[1008,97,13,79],[1143,59,3,58],[1162,52,1,28],[1167,4,1,7]])
		loft(184*d,[[556,1,0,1],[751,31,26,35],[855,45,26,48],[1017,34,3,28],[1035,1,0,2]],.87)

func bastille():
	loft(0,[[81,51,46,47],[99,69,54,73],[264,125,63,87],[340,177,40,105],[524,199,38,122],[679,150,37,94],[854,117,16,72],[1001,60,6,35],[1015,38,5,20]])
	loft(0,[[216,26,113,33],[333,56,146,59],[391,34,134,42],[401,21,121,15]])
	for d in [-1,1]:
		foil(d,[[117,341,832,0,82],[255,405,855,5,70],[408,421,735,2,56],[591,511,684,2,38],[618,548,667,3,22]])
		foil(d,[[312,773,976,-37,39],[422,803,978,-51,32],[568,949,1028,-71,5]])
		loft(235*d,[[481,39,23,40],[536,81,47,89],[599,113,44,117],[761,144,32,134],[933,145,20,133],[1026,109,5,110],[1089,98,2,88],[1117,63,0,29],[1126,10,0,8]])
		loft(353*d,[[405,26,71,37],[468,52,75,74],[527,41,73,56],[555,28,43,30]])
		for offset in [-20,20]:
			loft((353+offset)*d,[[305,9,101,11],[323,14,103,14],[457,17,105,17],[474,8,85,11]])

func oriel():
	loft(0,[[11,1,0,1],[146,46,12,44],[290,100,14,65],[443,157,34,103],[572,218,24,130],[726,159,36,102],[835,62,42,40],[1027,34,48,25],[1243,2,77,2]])
	loft(0,[[212,5,82,7],[312,42,94,65],[402,55,125,72],[455,35,127,51],[497,3,98,8]])
	for d in [-1,1]:
		foil(d,[[86,286,808,11,64],[132,387,838,27,96],[232,464,732,19,59],[331,482,723,4,53],[456,442,786,-6,64],[539,380,858,-16,44],[577,436,908,-31,24],[606,525,631,-36,9]])
		# Forward crescent follows a curved spar, with a separate chord at each station.
		var bow = []
		for q in [[55,241,2],[83,299,16],[174,395,26],[249,449,38],[316,472,55],[392,491,74],[456,482,104],[538,456,145],[597,502,109],[679,522,72],[749,540,42]]:
			bow.append([q[0],q[2],52-q[0]*.056,q[2]*.54,q[1]*d])
		loft(0,bow)
		loft(182*d,[[428,8,25,8],[559,74,17,79],[682,88,16,90],[811,109,34,92],[877,91,32,84],[918,54,28,33],[929,8,24,14]])

func airframe():
	mesh_builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	match model:
		1: shrike()
		2: bastille()
		3: oriel()
		_: kestrel()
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
	skin.set_shader_parameter("paint",Textures.fetch(Hull.LIVERY[model]))
	result.surface_set_material(0,skin)
	return result
