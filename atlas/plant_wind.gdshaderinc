// Regional weather uses east/south metres per second. Project one passing
// gust onto the randomly rotated axes of each plant, including MultiMeshes.
uniform vec2 plant_wind = vec2(3.2, .6);

vec2 plant_flow(mat4 model, float time, float lag) {
	vec2 origin = model[3].xz;
	float speed = length(plant_wind);
	vec2 dir = plant_wind / max(.1, speed);
	vec2 crosswind = vec2(-dir.y,dir.x);
	float wave = dot(origin, dir) * .28 - time * 1.74 + lag;
	float eddy = dot(origin, crosswind) * .41 + time * .93;
	float gust = .67 + .30*sin(wave + .56*sin(eddy)) + .19*sin(wave*1.77 - eddy);
	vec2 push = (dir * gust + crosswind * (.16*sin(eddy + lag))) * min(1.,speed*.12);
	return vec2(dot(push,normalize(model[0].xz)),dot(push,normalize(model[2].xz)));
}

// Bark and leaves share the trunk bend. UV2 carries the bending weight
// and phase along a pendant branch, including its attached willow sprays.
vec2 bough_sway(mat4 model, vec3 rest, vec2 pendant, float blade, float time, float snow_load) {
	float h = max(0.,rest.y);
	vec2 flow = plant_flow(model,time,h*.51);
	float bend = .020*h*h;
	float flick = sin(time*4.28 + dot(rest.xz,vec2(6.3,8.1)) + model[3].z);
	float swing = sin(time*2.39 + pendant.y + model[3].x - 1.23*pendant.x);
	bend += pendant.x*(.076 + .042*swing);
	bend += blade*(.016 + .023*flick);
	return flow*bend*(1.-.54*snow_load);
}

// Curved blades lean over in a gust. Pull the tops down slightly to avoid
// lengthening them while preserving all vertices at and below the soil.
vec3 bend_grass(mat4 model, vec3 rest, float time, float snow_load) {
	float h = max(0.,rest.y);
	vec2 flow = plant_flow(model,time,.74*h);
	float ripple = sin(time*4.65 + dot(rest.xz,vec2(5.4,6.7)) + dot(model[3].xz,vec2(1.23,.57)));
	vec2 lean = flow*(.48+.17*ripple)*min(h/.46,1.)*(1.-snow_load*.68);
	return vec3(lean.x,-.49*dot(lean,lean)-.21*snow_load,lean.y)*h;
}
