extends SubViewport

# Six rotating, ore-bearing rocks rendered in a single orthographic pass.
# The simulation runs without a graphics context in the test runner.
const SIDE = 160
const COUNT = 6
const DIVS = 32
const LAT = 18
var models = []
var effects = []
var last_zone = -1

func _ready():
	transparent_bg = true
	own_world_3d = true
	size = Vector2i(COUNT*SIDE,SIDE)
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	var camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.7
	camera.position.z = 4
	add_child(camera)
	camera.make_current()
	var shader = Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 ore : source_color;
uniform float impact;
uniform float cracked;
uniform float mark;
varying vec3 local;

float hash(vec3 x) {
	x=fract(x*vec3(.178,.195,.127));
	x+=dot(x,x.zxy+18.183);
	return fract((x.x+x.y)*x.z);
}

float rock(vec3 p) {
	vec3 i=floor(p), s=fract(p);
	s=s*s*(3.-2.*s);
	vec2 p0=vec2(0.,1.);
	return mix(
		mix(mix(hash(i),hash(i+p0.yxx),s.x),mix(hash(i+p0.xyx),hash(i+p0.yyx),s.x),s.y),
		mix(mix(hash(i+p0.xxy),hash(i+p0.yxy),s.x),mix(hash(i+p0.xyy),hash(i+1.),s.x),s.y),
		s.z);
}

void vertex(){
	local = VERTEX;
}

void fragment(){
	vec3 n=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	if(n.z<0.) n=-n;
	float fleck=rock(local*29.);
	float coarse=rock(local*4.4);
	float ridge=rock(local*2.6+fleck*.042);
	float vein=abs(ridge-.46);
	float metal=1.-smoothstep(.007,.029+cracked*.019,vein);
	float edge=pow(1.-max(0.,n.z),2.6);
	float key=max(0.,dot(n,normalize(vec3(-.60,.76,.38))));
	float bounce=max(0.,dot(n,normalize(vec3(.71,-.56,.20))));
	vec3 stone=mix(vec3(.16,.16,.22),vec3(.69,.61,.52),coarse*coarse+fleck*.36);
	vec3 base=stone*(vec3(.27,.30,.43)+vec3(1.36,1.22,1.05)*key+vec3(.26,.38,.61)*bounce);
	vec3 glow=ore*(metal*(1.05+fleck)+.15*pow(1.-vein,10.))+.22*pow(metal,4.);
	ALBEDO=base+vec3(.14,.19,.27)*edge+mark*glow+vec3(.67,.61,.54)*impact;
}
"""
	for i in COUNT:
		var model = MeshInstance3D.new()
		model.mesh = rock_mesh(3591+i*53)
		model.position.x = 2.7*(i-(COUNT-1)*.5)
		var finish = ShaderMaterial.new()
		finish.shader = shader
		finish.set_shader_parameter("mark",float(i%3==0))
		model.material_override = finish
		model.visible = false
		add_child(model)
		models.append(model)
		effects.append(finish)

# Sample a displaced sphere in object coordinates so longitude wraps exactly.
static func rock_mesh(seed_value):
	var ridge = FastNoiseLite.new()
	ridge.seed = seed_value
	ridge.frequency = 1.8
	ridge.fractal_octaves = 4
	ridge.fractal_gain = .61
	var surf = SurfaceTool.new()
	surf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var last = []
	for j in LAT+1:
		var a = PI*j/LAT-PI*.5
		var row = []
		for i in DIVS:
			var b = (i+(.5 if j%2 else 0))*TAU/DIVS
			var u = Vector3(cos(b)*cos(a),sin(a),sin(b)*cos(a))
			var r = 1.0+.33*ridge.get_noise_3dv(u)
			row.append(u*Vector3(1.03,.84,.94)*r)
		if j>0:
			for i in DIVS:
				var k = (i+1)%DIVS
				if j>1:
					for point in [last[i],last[k],row[i]]:
						surf.add_vertex(point)
				if j<LAT:
					for point in [row[i],last[k],row[k]]:
						surf.add_vertex(point)
		last = row
	return surf.commit()

func position_rocks(bodies,zone,tint):
	if last_zone!=zone:
		last_zone = zone
		for effect in effects:
			effect.set_shader_parameter("ore",tint)
	for node in models:
		node.visible = false
	for body in bodies:
		var id = body.id
		var node = models[id]
		node.rotation = Vector3(body.angle,body.angle*.72+id,id*.33+body.angle*.24)
		node.visible = true
		effects[id].set_shader_parameter("impact",clampf(body.flash*8,0,1))
		effects[id].set_shader_parameter("cracked",1.0-float(body.hp)/body.max)
	render_target_update_mode = SubViewport.UPDATE_ONCE
