shader_type spatial;
render_mode unshaded, cull_front, blend_add, depth_draw_never, fog_disabled;

uniform vec3 sun_direction;
varying vec3 position_world;
varying vec3 center_world;
varying float world_radius;

void vertex() {
	position_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	center_world = MODEL_MATRIX[3].xyz;
	// This shell is scaled from the unit globe mesh.
	world_radius = length(MODEL_MATRIX[1].xyz) / 1.012;
}

void fragment() {
	vec3 ray = normalize(position_world - CAMERA_POSITION_WORLD);
	vec3 point = (CAMERA_POSITION_WORLD - center_world) / world_radius;
	vec3 tangent_point = point - dot(point, ray) * ray;
	float height = max(0.0, length(tangent_point) - 1.0);
	float solar = dot(normalize(tangent_point), sun_direction);
	float air = exp(-height * 330.0) * (1.0 - smoothstep(0.008, 0.012, height));
	float lit = smoothstep(-0.21, 0.5, solar);
	vec3 color = mix(vec3(0.25, 0.12, 0.10), vec3(0.115, 0.38, 0.81), smoothstep(-0.12, 0.35, solar));
	color *= lit * air * 0.78;
	ALBEDO = OUTPUT_IS_SRGB ? pow(color, vec3(1.0 / 2.2)) : color;
	ALPHA = 0.72;
}
