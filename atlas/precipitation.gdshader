shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;

uniform float opacity = .55;
uniform float lean = .15;
uniform bool snow = false;
uniform float aggregate = 0.;
varying flat float clump;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	if (snow) {
		float phase = fract(float(INSTANCE_ID) * .618034) * 6.283185;
		float angle = phase + TIME * (.42 + .23 * sin(phase));
		clump = aggregate * (.73 + .27 * cos(phase));
		VERTEX.xy = mat2(vec2(cos(angle),sin(angle)), vec2(-sin(angle),cos(angle))) * VERTEX.xy;
		VERTEX.xy *= .66 + .64 * clump;
		VERTEX.x += .085 * sin(TIME * 1.9 + phase);
	} else {
		clump = 0.;
		VERTEX.x += VERTEX.y * lean;
	}
}

// Fold the crystal into a sixty-degree sector. Each arm forks near its tip.
float crystal(vec2 p) {
	float r = length(p);
	float angle = mod(atan(p.y, p.x + .00001) + .523599, 1.047198) - .523599;
	vec2 arm = r * vec2(cos(angle), abs(sin(angle)));
	float fork = max(abs(arm.y - (arm.x - .40) * .76), abs(arm.x - .60) - .18);
	float dist = min(arm.y, fork);
	return (1. - smoothstep(.03, .105, dist)) * (1. - smoothstep(.79, .99, r));
}

void fragment() {
	vec2 p = UV * 2. - 1.;
	float density;
	if (snow) {
		float flakes = crystal(p);
		if (clump > .20) {
			flakes = max(flakes, clump * crystal((p - vec2(.28,.10)) * 1.65));
			flakes = max(flakes, clump * crystal((p + vec2(.24,.21)).yx * 1.7));
		}
		// Below a few pixels the arms merge into a soft moving fleck.
		float unresolved = smoothstep(.18, .65, max(fwidth(p.x), fwidth(p.y)));
		density = mix(flakes, .70 * (1. - smoothstep(.12, 1., length(p))), unresolved);
		ALBEDO = vec3(.91,.95,.98);
	} else {
		float streak = (1. - smoothstep(.04,.40,abs(p.x))) * (1. - smoothstep(.20,1.,abs(p.y)));
		float bead = 1. - smoothstep(.35,1.,length((p - vec2(0.,.54)) * vec2(1.2,3.5)));
		density = max(.65 * streak, bead);
		ALBEDO = mix(vec3(.66,.75,.80),vec3(.88,.94,.98),bead);
	}
	ALPHA = density * opacity;
}
