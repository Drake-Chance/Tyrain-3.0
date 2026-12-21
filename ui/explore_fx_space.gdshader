shader_type canvas_item;
render_mode unshaded, blend_disabled;

// Both regions share one full-screen pass. The surface texture is the ground
// painting from the corresponding flight. Sample it on a curved horizon.
uniform sampler2D surface : source_color, filter_linear;
uniform bool crown = false;
uniform vec2 travel = vec2(0.);
uniform float phase = 0.;

void fragment() {
	vec2 p = UV * vec2(1440.,900.);
	vec2 sky_uv = UV * vec2(.72,.58) + vec2(.145,.045) + travel * vec2(.000021,.000032);
	if (crown) {
		sky_uv.x = 1.-sky_uv.x;
	}
	vec3 stars = texture(TEXTURE,sky_uv).rgb;
	vec3 sky = stars * vec3(.53,.71,.88) + vec3(.014,.031,.077);
	if (crown) {
		sky = vec3(.64*stars.b+.29*stars.r, .34*stars.g, .38*stars.b+.29*stars.r) + vec3(.067,.023,.056);
	}

	vec2 center = crown ? vec2(263.,1240.) : vec2(1535.,1280.);
	float radius = crown ? 965. : 959.;
	vec2 point = (p-center+travel*.131)/radius;
	float distance_to_center = length(point);
	float depth = sqrt(max(0.,1.-dot(point,point)));
	float altitude = (distance_to_center-1.)*radius;
	vec3 normal = vec3(point,depth);
	vec3 light = crown ? vec3(.731,-.646,-.22) : vec3(-.38,-.87,-.315);
	float sun = clamp(dot(normal,light),0.,1.);
	vec3 air = crown ? vec3(1.,.245,.121) : vec3(.116,.59,1.);
	vec3 haze = crown ? vec3(.46,.061,.113) : vec3(.048,.224,.481);

	vec3 color = sky;
	if (altitude < 1.) {
		// Tangent and depth span the visible hemisphere. Follow the surface
		// into the limb, with a slow rotation below the moving cloud layer.
		vec2 tangent = crown ? vec2(.949,.316) : vec2(.707,-.707);
		float north = dot(point,vec2(-tangent.y,tangent.x));
		vec2 orbit = vec2(dot(point,tangent),depth-.28*north);
		vec2 ground_uv = orbit * vec2(1.88,1.11) + vec2(.54+sin(phase*.015)*.17,.035);
		ground_uv = 1.-abs(mod(ground_uv,2.)-1.);
		vec3 ground = texture(surface,ground_uv).rgb;
		float lum = dot(ground,vec3(.27,.51,.22));
		vec3 terrain = vec3(ground.g*.19,lum*.55+.05,ground.b*.49+.21);
		vec3 night = vec3(.008,.027,.058);
		if (crown) {
			// The Ministry's city is visible from its night side.
			float windows = smoothstep(.135,.31,lum);
			terrain = vec3(lum*.89+.04,ground.g*.48,ground.b*.43);
			night = vec3(.038,.017,.042)+terrain*.42+vec3(.78,.255,.062)*windows;
		}
		vec3 day = mix(night,terrain,.18+sun*.64);
		if (!crown) {
			vec2 cloud_uv = orbit*.47 + vec2(.45+.035*sin(phase*.023),.15);
			float clouds = smoothstep(.23,.63,texture(TEXTURE,cloud_uv).b);
			day = mix(day,vec3(.33,.68,.96),clouds*.52*sun);
		}
		day += air * pow(1.-depth, 3.)*(.13+.38*sun);
		color = mix(day,sky,smoothstep(-1.,1.,altitude));
	}
	color += haze * exp(-abs(altitude)*.018) * (.24+.52*sun);
	color += air * exp(-abs(altitude)*.235) * (.14+.55*sun*sun);
	float flare = pow(sun,36.);
	color += vec3(1.,.84,.66)*flare*exp(-abs(altitude)*.069);
	COLOR = vec4(color,1.);
}
