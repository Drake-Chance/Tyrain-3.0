extends SubViewport

# Geometry stays in world pixels, while +Z points toward the viewer. Arm
# segments follow a curved spine from the shoulder to the simulation contact.
const SECTIONS = 10
const FACETS = 16
var rigs = {}
var enamel = ShaderMaterial.new()
var socket = SphereMesh.new()
var lamps = []
var claw
var armor

func _ready():
	transparent_bg = true
	own_world_3d = true
	size = Vector2i(1440,900)
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	var camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 900
	camera.position = Vector3(720,-450,820)
	camera.far = 1400
	add_child(camera)
	camera.make_current()
	var shader = Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
varying vec3 coord;
void vertex(){
	coord=VERTEX;
}
void fragment(){
	vec3 n=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	if(n.z<0.) n=-n;
	float key=max(0.,dot(n,normalize(vec3(-.57,.75,.61))));
	float fill=max(0.,dot(n,normalize(vec3(.83,-.43,.18))));
	float gloss=pow(max(0.,dot(n,normalize(vec3(-.32,.27,1.)))),25.);
	float rim=pow(1.-max(0.,n.z),3.);
	float marks=sin(coord.y*85.+5.*sin(coord.x*.92+coord.z*.51));
	float grain=fract(sin(dot(floor(coord*vec3(3.,98.,3.)),vec3(19.7,1.8,94.)))*4196.);
	vec3 plate=COLOR.rgb*(.68+.075*marks+.17*grain);
	ALBEDO=plate*(vec3(.36,.38,.52)+vec3(1.12,1.01,.92)*key+vec3(.74,.41,.95)*fill)+gloss*.51+rim*vec3(.47,.32,.16);
}
"""
	enamel.shader = shader
	armor = loft([
		[0.,0,12,11,"281d32"],[.09,0,16,13,"8c5b37"],[.23,0,20,17,"594e72"],
		[.52,0,24,21,"463158"],[.77,0,24,21,"39283d"],[.84,0,25,22,"93633b"],
		[.89,0,23,21,"e4ac68"],[.92,0,19,17,"503235"],[1.08,0,12,12,"2a1c28"]])
	claw = loft([
		[0.,12,10,14,"332331"],[.15,28,20,18,"74454f"],[.24,36,16,18,"cab687"],
		[.29,39,15,17,"926235"],[.49,44,12,15,"af966e"],[.71,40,8,11,"e1bf92"],
		[.86,30,5,8,"ecd1b0"],[1.,13,.25,.25,"fff1c7"]])
	socket.radius = 23
	socket.height = 46
	socket.radial_segments = 18
	socket.rings = 9
	var glass = Shader.new()
	glass.code = """
shader_type spatial;
render_mode unshaded;
uniform vec3 iris : source_color;
varying vec3 p;
void vertex(){ p = VERTEX/23.; }
void fragment(){
	float radius=length(p.xy);
	float rings=sin(32.*radius+sin(p.y*15.));
	float striae=cos(41.*atan(p.y,p.x)+p.y*5.);
	float edge=smoothstep(.79,.9,radius);
	float glint=pow(max(0.,dot(normalize(NORMAL),normalize(vec3(-.4,.6,.83)))),46.);
	vec3 inner=iris*(.79+.09*rings+.12*striae+.24*pow(1.-radius,3.));
	inner*=.18+.82*smoothstep(.20,.27,length(p.xy*vec2(1.92,.84)));
	vec3 gold=vec3(.93,.68,.37)*(.28+.72*max(0.,dot(NORMAL,normalize(vec3(-.32,.76,.81)))));
	ALBEDO=mix(inner,gold,edge)+glint*.87;
}
"""
	for hue in ["f34183","6bff9e","ffdf91"]:
		var lamp = ShaderMaterial.new()
		lamp.shader = glass
		lamp.set_shader_parameter("iris",Color(hue))
		lamps.append(lamp)
	for side in [-1,1]:
		var group = Node3D.new()
		group.visible = false
		add_child(group)
		var segments = []
		for i in SECTIONS:
			segments.append(piece(group,armor,enamel))
		var wrist = Node3D.new()
		group.add_child(wrist)
		var blades = []
		for sign_x in [-1,1]:
			var tooth = piece(wrist,claw,enamel)
			tooth.scale = Vector3(sign_x,109,1)
			blades.append(tooth)
		var gland = piece(wrist,socket,lamps[0])
		gland.position = Vector3(0,34,9)
		rigs[side] = {"group":group,"segments":segments,"wrist":wrist,"blades":blades,"gland":gland}

func piece(parent,model,material):
	var instance = MeshInstance3D.new()
	instance.mesh = model
	instance.material_override = material
	parent.add_child(instance)
	return instance

# A dorsal rib and sharp paired edges give each overlapping plate a spine.
func loft(rings):
	var shape = SurfaceTool.new()
	shape.begin(Mesh.PRIMITIVE_TRIANGLES)
	var previous = []
	for station in rings:
		var circle = []
		for i in FACETS:
			var angle = i*TAU/FACETS
			var p = Vector3(station[1]+station[2]*cos(angle),station[0],station[3]*sin(angle))
			if i==4:
				p.z *= 1.28
			circle.append(p)
		if previous:
			for k in FACETS:
				var next = (k+1)%FACETS
				var shade = Color(station[4])
				if k in [3,4]:
					shade = shade.lerp(Color("dcaf76"),.45)
				for vertex in [previous[k],circle[k],circle[next],circle[next],previous[next],previous[k]]:
					shape.set_color(shade)
					shape.add_vertex(vertex)
		previous = circle
	return shape.commit()

func clear():
	for rig in rigs.values():
		rig.group.visible = false

func remove(side):
	rigs[side].group.visible = false
	render_target_update_mode = SubViewport.UPDATE_ONCE

func point(p,z=0.0):
	return Vector3(p.x,-p.y,z)

func place(e,anchor,open):
	var side = e.side
	var rig = rigs[side]
	rig.group.visible = e.age>1.4
	var origin = point(anchor)
	var goal = point(e.pos)
	var normal = Vector3(side,0,0)
	var u = origin+normal*161+Vector3(0,-33,32)
	var v = goal+normal*84+Vector3(0,66,37)
	var end = goal+goal.direction_to(v)*34
	var a = origin
	for i in SECTIONS:
		var f = (i+1.0)/SECTIONS
		var b = origin.bezier_interpolate(u,v,end,f)
		var along = a.direction_to(b)
		var tangent = along.cross(Vector3.BACK).normalized()
		var radius = 1.15-.38*sin(PI*f)
		var basis = Basis(tangent*radius,b-a,tangent.cross(along)*radius)
		rig.segments[i].transform = Transform3D(basis,a)
		a = b
	var up = end.direction_to(goal)
	var right = up.cross(Vector3.BACK).normalized()
	rig.wrist.transform = Transform3D(Basis(right,up,right.cross(up)),end)
	for i in 2:
		rig.blades[i].rotation.z = (-1 if i else 1)*(.26 if open else .12 if e.t<0 else -.075)
	rig.gland.material_override = lamps[1 if open else 2 if e.t>=0 and e.t<1.42 else 0]
	render_target_update_mode = SubViewport.UPDATE_ONCE
