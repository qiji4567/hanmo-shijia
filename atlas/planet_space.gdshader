shader_type sky;

float noise2(vec2 tile) {
	vec3 p = fract(vec3(tile.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void sky() {
	vec3 d = EYEDIR;
	// Project each star onto a cube face to avoid pinching at the sky poles.
	vec3 ad = abs(d);
	vec2 uv;
	float face;
	if (ad.x > ad.y && ad.x > ad.z) {
		uv = d.yz / ad.x;
		face = sign(d.x);
	} else if (ad.y > ad.z) {
		uv = d.xz / ad.y;
		face = 3.0 * sign(d.y);
	} else {
		uv = d.xy / ad.z;
		face = 5.0 * sign(d.z);
	}
	vec2 grid = uv * 68.0;
	vec2 tile = floor(grid) + vec2(face * 193.0, face * 47.0);
	float chance = noise2(tile);
	vec2 offset = vec2(noise2(tile + 24.6), noise2(tile - 78.5));
	float radius = length(fract(grid) - (0.18 + 0.64 * offset));
	float stars = (1.0 - smoothstep(0.016, 0.12, radius)) * smoothstep(0.982, 1.0, chance);
	vec3 backdrop=vec3(0.005, 0.008, 0.016) + vec3(0.57, 0.63, 0.70) * stars;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	COLOR = backdrop;
#else
	COLOR = pow(backdrop,vec3(2.2));
#endif
}
