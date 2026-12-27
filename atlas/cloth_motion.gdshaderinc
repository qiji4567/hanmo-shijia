uniform vec2 weather_wind = vec2(1.6, 0.35);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
uniform float cloth_stride = 0.0;
uniform float cloth_phase = 0.0;
uniform float cloth_work = 0.0;
#else
instance uniform float cloth_stride = 0.0;
instance uniform float cloth_phase = 0.0;
instance uniform float cloth_work = 0.0;
#endif

float cloth_loose(vec3 vertex) {
	if (vertex.y < -0.02) {
		return smoothstep(-0.02, -0.40, vertex.y);
	}
	float hang = 1.0 - smoothstep(-0.42, 1.28, vertex.y);
	return pow(clamp(hang, 0.0, 1.0), 1.18);
}

vec3 cloth_offset(vec3 vertex, vec2 uv, mat4 model) {
	float loose = cloth_loose(vertex);
	if (loose < 0.001) {
		return vec3(0.0);
	}
	float speed = length(weather_wind);
	vec2 direction = weather_wind / max(speed, 0.05);
	vec3 wind_world = vec3(direction.x, 0.0, direction.y);
	vec3 wind_local = (inverse(model) * vec4(wind_world, 0.0)).xyz;
	wind_local.y = 0.0;
	float wind_len = length(wind_local);
	if (wind_len > 0.001) {
		wind_local /= wind_len;
	}
	float gust = 0.52 + 0.48 * sin(TIME * (1.05 + min(speed, 16.0) * 0.07) + vertex.x * 3.6 + cloth_phase);
	float flutter = sin(TIME * (6.2 + min(speed, 16.0) * 0.32) + vertex.y * 8.5 + uv.x * TAU + cloth_phase);
	float amp = loose * (0.012 + min(speed, 14.0) * 0.0072) * gust;
	vec3 offset = wind_local * amp;
	offset.y += flutter * amp * 0.28;
	float step = sin(TIME * 7.2 + cloth_phase);
	offset.x += step * cloth_stride * loose * 0.048;
	offset.z += abs(step) * cloth_stride * loose * 0.032;
	offset.y += abs(step) * cloth_stride * loose * 0.018;
	offset += wind_local * cloth_work * loose * 0.016 * sin(TIME * 3.3 + cloth_phase);
	offset.y += cloth_work * loose * 0.010 * sin(TIME * 2.4 + cloth_phase * 1.3);
	return offset;
}
