shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float greying = 0.0;
uniform bool knot = false;
uniform bool wisps = false;
uniform float parting = 0.0;
uniform vec2 weather_wind = vec2(1.6, 0.35);
uniform float wetness = 0.0;

varying vec3 strand_dir;

void vertex(){
	vec3 n = normalize(NORMAL);
	vec3 down = vec3(0.0, -1.0, 0.0);
	vec3 fallback = normalize(down - n * dot(n, down) + vec3(0.0002, 0.0, 0.0));
	vec3 encoded = CUSTOM0.xyz * 2.0 - 1.0;
	strand_dir = CUSTOM0.a > 0.5 ? normalize(encoded) : fallback;
	float speed = length(weather_wind);
	vec2 direction = weather_wind / max(speed, 0.05);
	vec3 wind_local = (inverse(MODEL_MATRIX) * vec4(direction.x, 0.0, direction.y, 0.0)).xyz;
	float tip = wisps ? smoothstep(0.0, 1.0, UV.y) : smoothstep(0.15, 0.95, UV.y) * 0.35;
	float sway = tip * (0.0018 + min(speed, 12.0) * 0.0016);
	VERTEX += wind_local * sway * (0.65 + 0.35 * sin(TIME * (2.4 + speed * 0.18) + UV.x * 9.0));
	VERTEX.y += tip * sway * 0.35 * sin(TIME * 5.1 + UV.x * 6.0);
}

void fragment(){
	vec2 uv = UV;
	float around = uv.x * TAU + parting;
	float sweep = knot ? uv.y * .35 : .15 * sin(around) * uv.y;
	float phase = uv.x * 640.0 + sweep * 90.0;
	float footprint = max(fwidth(phase), .00001);
	float visible = 1.0 - smoothstep(.18, .7, footprint);
	float column = abs(fract(phase + .23 * sin(uv.y * 80.0 + around)) - .5);
	float aa = max(fwidth(phase), .0015);
	float hair = 1.0 - smoothstep(.08, .08 + aa, column);
	float grey_hair = step(.9, fract(sin(floor(phase) * 12.989) * 43758.5)) * greying;
	vec3 dark = mix(vec3(.02, .014, .012), vec3(.16, .15, .14), greying * .7);
	vec3 strand = mix(vec3(.07, .05, .04), vec3(.62, .58, .52), max(greying * .5, grey_hair));
	ALBEDO = dark * mix(vec3(.86), vec3(1.18, 1.1, 1.02), hair * visible);
	ALBEDO = mix(ALBEDO, strand, grey_hair * hair * visible);
	float roots = knot ? 0.0 : 1.0 - smoothstep(0.0, .1, uv.y);
	ALBEDO *= 1.0 - .2 * roots;
	ALBEDO *= 1.0 - wetness * 0.32;
	ROUGHNESS = mix(mix(.62, .34, hair * visible), .26, wetness);
	SPECULAR = mix(.18, .34, wetness);
	if (wisps) {
		float lane = abs(fract(uv.x * 2.0) - .5);
		float core = 1.0 - smoothstep(.06, .06 + max(fwidth(uv.x) * 2.0, .001), lane);
		float tip = smoothstep(0.0, .08, uv.y) * smoothstep(1.0, .62, uv.y);
		ALPHA = core * tip;
		ALPHA_SCISSOR_THRESHOLD = .4;
		ALBEDO = mix(dark, strand, .35);
	}
}

void light(){
	float wrap = .4;
	float ndl = clamp((dot(NORMAL, LIGHT) + wrap) / (1.0 + wrap), 0.0, 1.0);
	DIFFUSE_LIGHT += ndl * ATTENUATION * LIGHT_COLOR;
	vec3 tangent = normalize(strand_dir);
	vec3 half_dir = normalize(VIEW + LIGHT);
	float sine = sqrt(max(0.0, 1.0 - pow(dot(tangent, half_dir), 2.0)));
	float primary = pow(clamp(sine, 0.0, 1.0), mix(16.0, 28.0, greying));
	vec3 shifted = normalize(tangent + NORMAL * .08);
	float sine2 = sqrt(max(0.0, 1.0 - pow(dot(shifted, half_dir), 2.0)));
	float secondary = pow(clamp(sine2, 0.0, 1.0), 12.0);
	vec3 sheen = mix(vec3(.04, .028, .022), vec3(.45, .42, .38), greying);
	SPECULAR_LIGHT += (primary * sheen * .35 + secondary * vec3(.04, .03, .025)) * ATTENUATION * LIGHT_COLOR;
}
