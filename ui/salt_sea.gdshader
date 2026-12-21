shader_type canvas_item;
render_mode unshaded, blend_disabled;

// A signed distance chart, four paintings and one small, seamless noise
// field. Use the survey for navigation-scale features and paintings for
// albedo so the waves can break against any island in the archipelago.
uniform sampler2D grain : filter_linear, repeat_enable;
uniform sampler2D reefs : source_color, filter_linear;
uniform sampler2D shelf : source_color, filter_linear;
uniform sampler2D canopy : source_color, filter_linear;
uniform sampler2D undersea : source_color, filter_linear;
uniform vec2 chart_scale;
uniform vec2 dredge;
uniform vec2 intake;
uniform vec2 north;
uniform vec2 south;
uniform vec2 camera;
uniform vec2 parallax;
uniform vec2 pilot;
uniform vec3 slipstream;
uniform float phase;
uniform vec3 pumping;
uniform bool calm;

float noise_at(vec2 p) {
	return texture(grain,p).r;
}

vec2 mirrored(vec2 p) {
	return 1.-abs(mod(p,2.)-1.);
}

float pump(vec2 p,vec2 inlet) {
	vec2 q = (p-inlet)*vec2(.0014,.00198);
	return max(0.,1.-dot(q,q));
}

void fragment() {
	vec2 world = camera + vec2(1440.,900.)*UV;
	vec2 chart = mirrored(world * chart_scale + .5);
	float bank = (texture(TEXTURE,chart).r-.502)*510.;
	float swell = noise_at(world*.00067)-.5;
	float eddy = noise_at(world*.00187)-.5;
	float grit = noise_at(world*.0078)-.5;
	float rough = eddy*60.+grit*20.;
	float h = bank + rough + 89.*swell;
	vec2 slope = vec2(dFdx(h),dFdy(h));
	float facing = dot(slope,vec2(.74,.67))*inversesqrt(dot(slope,slope)+2.);
	vec2 rift = world-dredge;
	float basin = length(rift);
	float east = smoothstep(880.,2310.,world.x);
	float marsh = smoothstep(336.,1380.,world.y);

	vec3 color;
	if (h<3.) {
		// A slow rolling current under a faster capillary wave train.
		vec2 drift = vec2(phase*.014,phase*.022);
		vec2 ripple = vec2(world.x-.36*world.y,world.y+world.x*.21);
		float low = noise_at(ripple*vec2(.0019,.006)-drift);
		float high = noise_at(ripple*vec2(.0054,.031)+drift*1.6+low*.17);
		float chop = .49*low+.51*high-.5;
		vec2 seafloor = mirrored((world+rough+chop*6.)*vec2(.0025,.0022));
		vec3 bed = texture(reefs,vec2(.326,.058)+seafloor*vec2(.18,.237)).rgb;
		float coast = smoothstep(-234.,-9.,h+grit*45.);
		vec3 ocean = mix(vec3(.021,.174,.237),vec3(.044,.12,.21),east);
		ocean += vec3(.004,.14,.086)*(swell+chop+.5*eddy);
		vec3 shallows = mix(vec3(.01,.36,.38),vec3(.051,.32,.4),east);
		shallows += vec3(.03,.06,-.08)*marsh;
		color = mix(ocean,shallows,coast);
		color *= .59+bed.g*1.71;
		color += vec3(.01,.068,.114)*(low+high-.74);

		// A thin iridescent discharge is localized to working lifts.
		float outfall = dot(pumping,vec3(pump(world,intake),pump(world,north),pump(world,south)));
		float slick = smoothstep(.54,.86,outfall+.91*swell-.21*grit);
		vec3 oil = mix(vec3(.18,.13,.24),vec3(.11,.27,.21),low);
		color = mix(color,oil+vec3(.21,.076,.12)*eddy,slick*.80);
		color += vec3(.21,.11,.05)*slick*smoothstep(.54,.67,low)*(1.-smoothstep(.67,.69,low));

		float surge = phase*.27;
		float edge = h/28.+.34*low-.2*high;
		float froth = smoothstep(-1.1,.07,edge-.21*sin(surge*4.+swell*7.));
		float surf = smoothstep(.66,1.,fract(edge+surge));
		float comb = smoothstep(.27,.64,high+grit);
		color += vec3(.11,.32,.31)*surf*comb*smoothstep(-106.,-23.,h);
		color = mix(color,vec3(.75,.96,.86),froth*(.43+.44*comb));

		// Warm glints run along the sheltered inlet. Over the Dredge,
		// diffuse rings of luminous algae trace the bottom current.
		float light = 1.-smoothstep(0.,635.,abs(world.x+world.y*.52+2850.+swell*360.));
		float shine = smoothstep(.173,.294,chop);
		color += vec3(.43,.54,.55)*shine*((calm?.48:1.)*(.34+.66*light));
		color += vec3(.38,.22,.085)*light*(.15+.85*shine);
		if (basin<980.) {
			// A much older drowned port lies beneath the excavation.
			// The water shifts its edges as the ship crosses the abyss.
			vec2 dock = rift-parallax*.67+vec2(chop,low-.5)*31.+grit*12.;
			vec2 coord = vec2(.247,.229)+dock*vec2(.000267,.000252);
			vec4 structure = texture(undersea,clamp(coord,vec2(.006,.007),vec2(.491,.45)));
			vec3 deep = vec3(.013,.052,.097)+structure.rgb*vec3(.077,.39,.506);
			float floor_mask = 1.-smoothstep(750.,944.,basin);
			color = mix(color,deep,structure.a*floor_mask*(.49+.16*low));
			float belt = fract((basin+rough+108.*swell)*.0053+phase*.055);
			color += vec3(.0,.115,.121)*smoothstep(.81,1.,belt)*floor_mask*low;
		}

		// The ship's downwash parts the water. The wake follows actual
		// velocity even when the pilot is firing sideways at a shore gun.
		vec2 delta = world-pilot;
		if (slipstream.z>0. && dot(delta,delta)<30976.) {
			float aft = -dot(delta,slipstream.xy);
			float lateral = abs(dot(delta,vec2(slipstream.y,-slipstream.x)));
			float span = 17.+aft*.37;
			float mist = smoothstep(-22.,33.,aft)*(1.-smoothstep(28.,146.,aft));
			float ripple_width = abs(lateral-span+chop*28.);
			float foam = (1.-smoothstep(1.,17.,ripple_width))*(high+.28);
			color += vec3(.45,.62,.64)*mist*slipstream.z*foam;
		}
	} else {
		// Sun-facing basalt is ochre. Vegetation takes over inland and
		// at lower elevations toward the living tidal marsh in the south.
		vec2 warp = vec2(swell*110.+rough*.24,eddy*53.+swell*75.);
		vec2 basalt_uv = mirrored((vec2(world.x+.18*world.y,world.y-.18*world.x)+warp)*.0038);
		vec3 rock = texture(shelf,vec2(.407,.429)+basalt_uv*vec2(.17,.157)).rgb;
		vec2 moss_uv = mirrored((world+warp*.09)*vec2(.0053,.0037));
		vec3 leaf = texture(canopy,vec2(.028,.63)+moss_uv*vec2(.159,.138)).rgb;
		vec3 stone = mix(vec3(1.11,.84,.61),vec3(.80,.80,.93),smoothstep(420.,1450.,-world.y))*(rock.g+.029);
		vec3 trees = vec3(leaf.g*.37+leaf.r*.31,leaf.g*.74,leaf.b*.59+.057);
		float woods = smoothstep(.35,.72,.419+.00009*world.y+swell*.93+eddy+marsh*.22);
		woods *= smoothstep(13.,40.,h);
		vec3 wall = mix(vec3(.157,.092,.083),vec3(.60,.475,.297),facing*.5+.5);
		float cliff = smoothstep(5.,15.,h)*(1.-smoothstep(27.,43.,h+17.*eddy));
		color = mix(stone,trees,woods) * (.94+eddy*.49+grit*.46);
		color = mix(color,wall*(.31+rock.r*1.88),cliff);
		color += vec3(.33,.27,.165)*(1.-smoothstep(6.,15.,h))*(.89+grit);
	}
	// High clouds cast a broader shadow than the salt and sea spray.
	float cloud = noise_at((world-parallax)*.00059+vec2(.003,-.0016)*phase);
	color *= .76+.29*smoothstep(.35,.69,cloud);
	COLOR = vec4(color,1.);
}
