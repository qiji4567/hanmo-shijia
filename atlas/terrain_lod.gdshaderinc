uniform float finest_terrain_step;
uniform float terrain_morph;

void morph_terrain(inout vec3 vertex, vec2 level) {
	if (level.y == finest_terrain_step) {
		vertex.y -= level.x * terrain_morph;
	}
}
