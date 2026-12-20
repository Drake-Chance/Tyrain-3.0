shader_type canvas_item;
render_mode unshaded;
uniform vec4 sky : source_color;
uniform vec4 rock : source_color;
uniform float rotation;
uniform float seed;
uniform float exposure = 1.0;

float hash(vec2 point) {
	vec3 k = fract(vec3(point.xyx) * vec3(0.1031, 0.1030, 0.0973));
	k += dot(k, k.yzx + 33.33);
	return fract((k.x + k.y) * k.z);
}

float noise(vec2 p) {
	vec2 base = floor(p);
	vec2 m = smoothstep(vec2(0.), vec2(1.), fract(p));
	return mix(mix(hash(base), hash(base+vec2(1.,0.)),m.x),
	           mix(hash(base+vec2(0.,1.)),hash(base+1.),m.x),m.y);
}

float ridges(vec3 p) {
	vec2 sample_a = p.xy + vec2(10., 21.);
	vec2 sample_b = p.zy + vec2(37., 11.);
	vec2 sample_c = p.xz - vec2(50., 11.);
	float mix_a = .45 + .12*sin(p.z);
	return mix(mix(noise(sample_a), noise(sample_b), mix_a), noise(sample_c), .29);
}

void fragment() {
	vec2 point = (UV-.5)*2.2;
	float r = length(point);
	vec3 n = vec3(point, sqrt(max(0., 1.-r*r)));
	vec3 light = normalize(vec3(-.89,-.65,.52));
	float product = dot(n,light);
	float edge = 1.-smoothstep(.986,1.004,r);
	vec3 p = vec3(n.x*cos(rotation)+n.z*sin(rotation),n.y,-n.x*sin(rotation)+n.z*cos(rotation));
	p += seed;
	float land = ridges(p*5.)*.52 + ridges(p*11.)*.24 + ridges(p*24.)*.14 + ridges(p*60.)*.10;
	float ice = smoothstep(.59,.88,abs(n.y)+.14*sin(p.z*6.));
	vec3 base = mix(rock.rgb*.72,sky.rgb,smoothstep(.47,.55,land));
	base = mix(base,sky.rgb*1.25,ice);
	float clouds = ridges(p*9.0+vec3(0.,rotation*.75,0.))*.58 + ridges(p*37.)*.28 + ridges(p*64.)*.14;
	base = mix(base,vec3(.96,.97,1.),smoothstep(.49,.66,clouds)*.77);
	base *= .55 + land;
	float rim = pow(1.-n.z, 2.);
	vec3 ambient = vec3(.028,.049,.089) + base*.056;
	vec3 color = ambient + base*max(0.,product)*1.24;
	color += sky.rgb*(.25+max(product,0.))*rim;
	color += vec3(1.,.67,.26)*smoothstep(.86,.97,noise(p.xy*130.))*smoothstep(.52,.65,land)*(1.-smoothstep(-.4,0.,product));
	COLOR = vec4(color*exposure,edge);
}
