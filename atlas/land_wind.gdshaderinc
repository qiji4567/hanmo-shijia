uniform vec2 weather_wind = vec2(1.8,0.45);

vec2 foliage_sway(vec2 place, mat4 transform, float seconds, float height) {
	float speed = length(weather_wind);
	vec2 direction = weather_wind / max(.05,speed);
	vec2 crosswind = vec2(-direction.y,direction.x);
	float wave = seconds*(1.06+min(speed*.047,1.2))-dot(place,direction)*.14+height*.65;
	float push = (.54+.46*sin(wave))*(1.0-exp(-speed*.16));
	float flutter = sin(wave*1.72+dot(place,crosswind)*.18)*min(speed*.046,.27);
	vec2 bend = direction*push+crosswind*flutter;
	return vec2(dot(normalize(transform[0].xz),bend),dot(normalize(transform[2].xz),bend));
}
