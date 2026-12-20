extends SubViewport

# Local +Y faces the next vertebra and +Z faces the camera. All vertebrae
# share the same meshes. Tilt each plate around its own length for the roll.
const SIDES = 24
var segments = []
var spine = []
var carapace = ShaderMaterial.new()
var gems = []

func piece(parent,mesh,material):
	var part = MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	parent.add_child(part)
	return part

func _ready():
	transparent_bg = true
	own_world_3d = true
	size = Vector2i(1440,900)
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	var eye = Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = 900
	eye.position = Vector3(720,-450,820)
	eye.far = 1400
	add_child(eye)
	eye.make_current()
	var shell = Shader.new()
	shell.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
varying vec3 p;
void vertex(){ p=VERTEX; }
void fragment(){
	vec3 n=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	if(n.z<0.) n=-n;
	float key=max(0.,dot(n,normalize(vec3(-.42,.73,.68))));
	float rim=pow(1.-n.z,2.2);
	float gloss=pow(max(0.,dot(n,normalize(vec3(-.31,.35,.98)))),25.);
	float bead=sin(p.x*1.67+p.z*.46+sin(p.y*.239));
	float lines=cos(p.y*.59-abs(p.x)*.52+sin(p.z*.24));
	vec3 patina=mix(vec3(.1,.48,.51),vec3(.55,.13,.46),sin(n.x*5.+p.y*.034)*.5+.5);
	vec3 enamel=COLOR.rgb*(.82+.095*bead+.08*lines);
	ALBEDO=enamel*(vec3(.24,.26,.42)+vec3(1.28,1.19,1.1)*key)+(.12+.68*rim)*patina+gloss*vec3(.81,.95,.99);
}
"""
	carapace.shader = shell
	var crystal = Shader.new()
	crystal.code = """
shader_type spatial;
render_mode unshaded;
uniform vec3 glow : source_color;
varying vec3 p;
void vertex(){p=VERTEX;}
void fragment(){
	float radial=length(p.xy);
	float a=atan(p.y,p.x);
	float iris=.83+.15*sin(36.*a+radial*5.)+.12*sin(14.*radial);
	float inner=smoothstep(.23,.33,length(p.xy*vec2(1.8,.74)));
	float shine=pow(max(0.,dot(NORMAL,normalize(vec3(-.34,.53,1.)))),24.);
	vec3 light=glow*(1.21-.57*radial)*iris;
	ALBEDO=mix(vec3(.06,.02,.13),light,inner)+.85*shine+glow*smoothstep(.86,1.,radial);
}
"""
	for hue in ["ff9721","96ff50","fff4d8","3a4654","ff3c42"]:
		var gem = ShaderMaterial.new()
		gem.shader = crystal
		gem.set_shader_parameter("glow",Color(hue))
		gems.append(gem)
	var stone = SphereMesh.new()
	stone.radius = 1
	stone.height = 2
	stone.radial_segments = 24
	stone.rings = 13
	var shield = mesh([
		[-43,0,7,3,5,"20313c"],[-29,0,37,15,4,"334954"],[-22,0,35,21,4,"b9884d"],
		[-17,0,36,23,5,"f8cf7c"],[-14,0,33,23,5,"205e6a"],[3,0,31,22,5,"137481"],
		[16,0,24,17,4,"18475a"],[19,0,24,16,4,"ae7541"],[23,0,19,12,4,"243349"],
		[33,0,10,10,3,"131f29"]])
	var fin = mesh([
		[-57,59,.25,.2,8,"fff3b7"],[-37,53,4,3,10,"f9d190"],[-28,47,6,5,13,"ab7146"],
		[-12,37,9,9,14,"35536b"],[0,27,11,8,12,"36858b"],[6,19,10,6,14,"dd9856"],
		[14,16,2,3,15,"21374b"]])
	var fang = mesh([
		[-27,26,8,10,6,"203848"],[-11,38,15,12,9,"279099"],[-2,43,14,14,8,"c18346"],
		[5,48,12,13,9,"fff1ab"],[16,49,9,11,6,"ba7c45"],[34,44,6,8,5,"e8aa68"],
		[52,33,4,5,3,"f7dcaa"],[69,12,.2,.3,1,"ffefc2"]])
	var brow = mesh([
		[-44,0,16,12,2,"162235"],[-29,0,45,23,2,"337c87"],[-21,0,41,26,2,"eeaa66"],
		[-10,0,42,29,2,"203b47"],[8,0,37,32,5,"218a89"],[15,0,36,32,5,"1a5c71"],
		[24,0,33,26,5,"cc8949"],[28,0,28,25,5,"ffe3a4"],[42,0,16,14,6,"374450"],
		[46,0,9,6,6,"16243a"]])
	var joint_mesh = mesh([
		[-37,0,4,4,-5,"173448"],[-19,0,13,12,-5,"a36263"],
		[-12,0,12,10,-5,"712e64"],[-6,0,16,13,-5,"e0a064"],
		[4,0,12,9,-5,"792651"],[17,0,14,11,-5,"4c4566"],
		[35,0,7,7,-5,"33595c"]])
	for i in 15:
		spine.append(piece(self,joint_mesh,carapace))
	for i in 16:
		var joint = Node3D.new()
		add_child(joint)
		var plate = piece(joint,brow if i==0 else shield,carapace)
		var jewel = piece(joint,stone,gems[3])
		var large = i in [0,4,8,12]
		var scale_factor = 27 if i==0 else 21 if large else 7
		jewel.scale = Vector3(scale_factor,scale_factor*1.18,scale_factor*.76)
		jewel.position = Vector3(0,0,39 if i==0 else 30)
		var blades = []
		for side in [-1,1]:
			var blade = piece(joint,fang if i==0 else fin,carapace)
			blade.scale = Vector3(side,1,1)
			blades.append(blade)
		segments.append([joint,plate,jewel,blades])

func mesh(rings):
	var tool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev = []
	for station in rings:
		var points = []
		for i in SIDES:
			var a = i*TAU/SIDES
			var h = sin(a)
			var x = cos(a)
			points.append(Vector3(station[1]+station[2]*x,station[0]-absf(x)*8,station[4]+station[3]*h*(1+.24*pow(maxf(0,h),16))))
		if prev:
			for i in SIDES:
				var j = (i+1)%SIDES
				var tint = Color(station[5])
				if i in [5,6]:
					tint = tint.lerp(Color("e4c075"),.63)
				for vertex in [prev[i],points[i],points[j],points[j],prev[j],prev[i]]:
					tool.set_color(tint)
					tool.add_vertex(vertex)
		prev = points
	return tool.commit()

func place(w,still,low_flash):
	var t = w.timer
	for i in segments.size():
		var spec = segments[i]
		var joint = spec[0]
		var p = w.skeleton[i]
		var tangent = w.skeleton[maxi(0,i-1)]-w.skeleton[mini(i+1,w.LENGTH-1)]
		if i>0:
			var bone = spine[i-1]
			var previous = w.skeleton[i-1]
			var midpoint = previous.lerp(p,.5)
			var unit = previous-p
			bone.position = Vector3(midpoint.x,-midpoint.y,-5)
			bone.rotation.z = Vector2(unit.x,-unit.y).angle()-PI*.5
			var width = 1.10 if i<13 else .75 if i<15 else .44
			bone.scale = Vector3(width,1,width)
		var twist = .0 if still else sin(t*4.1-i*.67)
		joint.position = Vector3(p.x,-p.y,13-i*.9)
		joint.basis = Basis(Vector3.BACK,Vector2(tangent.x,-tangent.y).angle()-PI*.5)*Basis(Vector3.UP,.135*twist)
		var organ = w.organs[i/4] if i in w.NODES else null
		var size_factor = (1.0 if i==0 else 1.18) if organ else .85-i*.008
		if i>12:
			size_factor = .68-(i-13)*.19
		if organ and organ.hp<=0:
			size_factor = .64
		joint.scale = Vector3.ONE*size_factor
		var tone = 3
		if organ and organ.hp>0:
			tone = 2 if organ.flash>0 and not low_flash else 1 if i else 4 if organ.aim else 0
		spec[2].material_override = gems[tone]
		for j in 2:
			spec[3][j].rotation.z = (-1 if j==0 else 1)*(.12*twist if i else -.15-.09*twist)
	render_target_update_mode = SubViewport.UPDATE_ONCE
