shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform;
#include "res://atlas/snowflake.gdshaderinc"

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float visibility : hint_range(0.0, 1.0) = 0.0;
uniform vec2 wind_mps = vec2(0.0);
uniform bool snow = false;
uniform float precipitation_ceiling = 1000000.0;

// A 9-by-9-by-9 MultiMesh of unit quads covers the air around the observer.
// Snapping the volume to the metric lattice leaves its overlapping drops in
// the same world positions while the camera descends or moves sideways.
const float CELL = 3.8;
varying float drop_visibility;
varying float flake_spin;

float hash_cell(vec3 cell) {
	vec3 p = fract(cell * vec3(0.1031, 0.11369, 0.13787));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	vec3 lattice = vec3(float(INSTANCE_ID % 9), float((INSTANCE_ID / 9) % 9), float(INSTANCE_ID / 81));
	vec3 cell = floor(CAMERA_POSITION_WORLD / CELL) + lattice - 4.0;
	vec3 seed = vec3(hash_cell(cell + 0.19), hash_cell(cell + 3.27), hash_cell(cell + 8.61));
	float wetness = smoothstep(0.05, 0.88, intensity);
	float speed = snow ? mix(0.65, 1.65, seed.x) : mix(5.5, 12.0, wetness) * mix(0.85, 1.18, seed.x);
	vec3 velocity = vec3(wind_mps.x * 0.32, -speed, wind_mps.y * 0.32);
	vec3 offset = fract(seed + velocity * TIME / CELL);
	vec3 center = (cell + offset) * CELL;
	flake_spin=seed.z*TAU+TIME*(.63+seed.x);
	if (snow) {
		float sway = TIME * (1.4 + seed.y) + 22.0 * seed.x;
		center.xz += vec2(sin(sway), cos(sway * 0.81)) * 0.18;
	}
	vec3 to_eye = CAMERA_POSITION_WORLD - center;
	float distance_to_eye = length(to_eye);
	vec3 along = snow ? INV_VIEW_MATRIX[1].xyz : normalize(velocity);
	vec3 side = cross(along, to_eye / max(0.001, distance_to_eye));
	side = dot(side, side) > 0.0001 ? normalize(side) : INV_VIEW_MATRIX[0].xyz;
	float pixel_m = 2.*distance_to_eye/max(1.,VIEWPORT_SIZE.y*abs(PROJECTION_MATRIX[1][1]));
	float width = max(snow ? mix(0.021, 0.045, seed.z) : mix(0.012, 0.028, wetness), pixel_m * 1.6);
	float length_m = snow ? width : mix(0.15, 0.42, wetness) * mix(0.72, 1.24, seed.y);
	vec3 point = center + side * VERTEX.x * width + along * VERTEX.y * length_m;
	VERTEX = (VIEW_MATRIX * vec4(point, 1.0)).xyz;

	float coverage = mix(0.24, 1.0, wetness);
	float chosen = 1.0 - smoothstep(coverage - 0.12, coverage, hash_cell(cell + 14.19));
	vec3 wrap_distance = min(offset, 1.0 - offset);
	float stable = smoothstep(0.0, 0.065, min(wrap_distance.x, min(wrap_distance.y, wrap_distance.z)));
	float volume = smoothstep(0.45, 1.45, distance_to_eye) * (1.0 - smoothstep(11.0, 15.0, distance_to_eye));
	float cloud = 1.0 - smoothstep(precipitation_ceiling - 100.0, precipitation_ceiling, center.y);
	drop_visibility = visibility * smoothstep(0.025, 0.14, intensity) * chosen * stable * volume * cloud;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float shape = snow ? snowflake_alpha(p,flake_spin) :
		(1.0 - smoothstep(0.08, 1.0, abs(p.x))) * (1.0 - smoothstep(0.24, 1.0, abs(p.y)));
	float alpha = shape * drop_visibility * (snow ? 0.91 : mix(0.39, 0.69, intensity));
	if (alpha < 0.003) {
		discard;
	}
	ALBEDO = snow ? vec3(0.82, 0.91, 0.96) : vec3(0.58, 0.74, 0.83);
	ALPHA = alpha;
}
