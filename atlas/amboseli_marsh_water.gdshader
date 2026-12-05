shader_type spatial;
render_mode cull_disabled;

uniform sampler2D bottom_depth : hint_depth_texture, repeat_disable, filter_nearest;
varying vec2 water_xz;

void vertex() {
	water_xz = VERTEX.xz;
}

void fragment() {
	float depth = texture(bottom_depth, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 clip = vec3(SCREEN_UV, depth) * 2.0 - 1.0;
#else
	vec3 clip = vec3(SCREEN_UV * 2.0 - 1.0, depth);
#endif
	vec4 bottom = INV_PROJECTION_MATRIX * vec4(clip, 1.0);
	float thickness = max(0.0, VERTEX.z - bottom.z / bottom.w);
	float ripple = sin(dot(water_xz, vec2(1.27, 2.87)) + TIME * 1.1);
	float wave = ripple * sin(water_xz.y * .67 - TIME * .75);
	NORMAL = normalize(NORMAL + vec3(wave * .061, 0., ripple * .035));
	ALBEDO = mix(vec3(.055, .145, .12), vec3(.12, .25, .22), .5 + .5 * wave);
	SPECULAR = .72;
	ROUGHNESS = .23;
	// At the surface the back of a fish shows clearly. The suspended silt
	// obscures fish that dive and the bed under the middle of the channel.
	ALPHA = mix(.34, .98, 1.0 - exp(-1.8 * thickness));
}
