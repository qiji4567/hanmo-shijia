uniform vec2 tangent_origin;

// Curvature in the local metric frame. The half-angle form preserves the
// millimetre-scale drop near the viewer without subtracting nearly equal floats.
void curve_surface(inout vec3 position, inout vec3 normal) {
	vec2 delta = position.xz - tangent_origin;
	float half_sine = sin(length(delta) / 12742017.6);
	position.y -= 12742017.6 * half_sine * half_sine;
	normal = normalize(normal + vec3(delta.x, 0.0, delta.y) * normal.y / 6371008.8);
}
