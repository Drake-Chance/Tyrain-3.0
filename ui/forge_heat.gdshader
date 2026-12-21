shader_type canvas_item;
render_mode unshaded, blend_disabled;

// Metal flows below the gratings. Banks travel with the deck. The deeper
// slag bed slips by more slowly as the ship flies over a span.
uniform sampler2D grain : filter_linear, repeat_enable;
uniform sampler2D plant : source_color, filter_linear;
uniform sampler2D plate : source_color, filter_linear;
uniform vec2 camera;
uniform vec2 parallax;
uniform vec2 center;
uniform vec2 rotor;
uniform vec2 limits;
uniform float phase;
uniform float cooled;
uniform float occupied;

vec2 mirror_uv(vec2 uv) {
	return 1.0-abs(mod(uv,2.)-1.);
}

float noise_at(vec2 p) {
	return texture(grain,p).r;
}

vec3 molten(vec2 p, float depth, float texture_value) {
	// Distinct current speeds at the edge and down the middle. The
	// stationary edge slowly darkens into slag as the metal cools.
	vec2 drift = vec2(p.x-32.*phase,p.y);
	vec2 surge = vec2(p.x-75.*phase,p.y);
	float roll = noise_at(drift*vec2(.0012,.0033));
	float turbulence = noise_at(surge*vec2(.003,.010)+vec2(0.,roll*.124));
	float scale = noise_at(drift*vec2(.008,.026)+roll*.074);
	float heat = .45*roll+.29*turbulence+.19*scale+.08*texture_value;
	float crust = smoothstep(.295,.50,heat+.16*depth);
	vec3 c = mix(vec3(.08,.052,.064),vec3(.34,.048,.012),crust);
	float runner = heat+.19*depth;
	c = mix(c,vec3(.89,.205,.018),smoothstep(.405,.676,runner));
	c = mix(c,vec3(1.,.73,.18),smoothstep(.59,.84,runner));
	float vein = abs(turbulence+.31*roll+.09*scale-.711);
	c += vec3(.31,.246,.116)*(1.-smoothstep(.0,.047,vein))*crust;
	c *= (.62+.41*depth)*(.71+.49*scale);
	return c;
}

void fragment() {
	vec2 p = camera+UV*vec2(1440.,900.);
	vec2 rim = abs(p)-limits;
	float outside = max(rim.x,rim.y);
	vec2 coarse = (p-parallax)*vec2(.00089,.00065);
	vec3 rock = texture(TEXTURE,mirror_uv(coarse+vec2(.86,.34))).rgb;
	vec3 yard = texture(plant,mirror_uv(coarse+vec2(.35,.86))).rgb;
	vec3 deck = texture(plate,mirror_uv(p/vec2(800.,640.)+.5)).rgb;
	float steel = dot(deck,vec3(.31,.58,.11));
	float ore = dot(yard,vec3(.38,.52,.1));
	vec3 navy = vec3(.028,.055,.096);
	vec3 c;
	if (outside>0.) {
		// The deep service galleries continue behind the outer bulkhead.
		float distance_to_hull = smoothstep(-8.,215.,outside);
		vec3 ash = mix(yard,rock,.4);
		c = navy*.42+ash*vec3(.42,.36,.39)*(.49+.42*(1.-distance_to_hull));
	} else if (p.x>424.) {
		vec2 q = p-center;
		float radius = length(q);
		// A great recessed rotor beneath the smoked glass of the press.
		vec2 under = q-.38*(parallax-center*.075);
		vec2 spin = mat2(rotor,vec2(-rotor.y,rotor.x))*under;
		vec2 disc = vec2(.811,.191)+spin*vec2(.00077,.000433);
		vec3 blade = radius<282.?texture(plant,disc).rgb:vec3(0.);
		float cut = 1.-smoothstep(218.,281.,radius);
		vec3 pit = vec3(.013,.039,.075)+steel*vec3(.16,.21,.31)+.24*blade*vec3(.53,.77,1.);
		vec3 paving = navy*.46+deck*vec3(.39,.5,.60)+yard*vec3(.19,.16,.19);
		c = mix(paving,pit,cut);
		float bank = abs(radius-516.);
		float spill = 1.-smoothstep(50.,176.,bank);
		vec3 shine = mix(vec3(.17,.048,.008),vec3(.01,.11,.14),cooled);
		c += shine*spill*(.66+rock.r);
		if (bank<58.) {
			float depth = 1.-smoothstep(0.,63.,bank);
			vec3 current = molten(q+spin*.62,depth,rock.g);
			current = mix(current,vec3(.54*current.g,.39*current.r,.51*current.r),cooled);
			current *= 1.-.31*occupied;
			c = mix(c,current,.83*smoothstep(.0,6.,58.-bank));
		}
		c *= .76+.24*smoothstep(240.,617.,radius);
	} else if (p.x> -1282. && abs(p.y)<78.) {
		// Skip simulation directly beneath the solid service bridge.
		c = navy;
	} else if (p.x> -1282. && abs(p.y)<302.) {
		// Refined metal is channeled down two parallel runs. The central
		// service bridge and shutters are above this bath.
		vec2 trough = vec2(p.x-.2*parallax.x,abs(p.y)-176.);
		float bank = abs(trough.y);
		float depth = 1.-smoothstep(9.,121.,bank);
		vec3 hot = molten(trough+(p.y<0.?vec2(.0):vec2(218.,-1200.)),depth,rock.r);
		c = mix(rock*vec3(.42,.22,.21),hot,.27+.73*smoothstep(.0,.32,depth));
		c += vec3(.074,.02,.004);
	} else if (abs(p.y)>302.) {
		// Northern condensation galleries and the southern loading shed.
		float lane = abs(abs(p.y)-640.);
		float centerline = 1.-smoothstep(81.,238.,lane);
		vec3 tint = (p.y<0.)?vec3(.38,.71,.86):vec3(.78,.63,.48);
		vec3 bedrock = (p.y<0.)?vec3(.018,.068,.12)+yard*vec3(.24,.46,.54):
			vec3(.039,.029,.037)+rock*vec3(.45,.38,.37);
		c = mix(bedrock,deck*tint*.76+navy*.38+ore*.058,.38+.5*centerline);
	} else {
		float near = 1.-smoothstep(22.,237.,abs(p.x+1600.));
		float docking = near*(1.-smoothstep(44.,300.,abs(p.y)));
		c = mix(yard*vec3(.49,.51,.54),deck*vec3(.53,.62,.69),near*.73+.11);
		c += navy*.67;
		c += vec3(.092,.022,.002)*smoothstep(-1610.,-1220.,p.x);
		c *= 1.-.32*docking;
	}
	COLOR = vec4(c,1.);
}
