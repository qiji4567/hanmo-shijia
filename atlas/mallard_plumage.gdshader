shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

uniform sampler2D views : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying flat float bearing;
varying flat float elevation;
varying flat float side;
varying flat vec2 footprint;
varying flat vec2 bird_axis;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 forward = normalize(MODEL_MATRIX[0].xyz);
	vec3 eye = normalize(CAMERA_POSITION_WORLD - origin);
	vec3 back = INV_VIEW_MATRIX[2].xyz;
	float pitch = asin(clamp(eye.y, -.99, 1.));
	elevation = max(0., pitch);
	vec2 horizontal = normalize(eye.xz + vec2(.000001));
	float angle = acos(clamp(dot(normalize(forward.xz), horizontal), -1., 1.));
	bearing = angle / (PI * .25);
	bird_axis = vec2(dot(forward,INV_VIEW_MATRIX[0].xyz),dot(forward,INV_VIEW_MATRIX[1].xyz));
	side = bird_axis.x < 0. ? -1. : 1.;
	bird_axis = normalize(bird_axis + vec2(.00001, 0.));
	// The silhouette projects the actual 62 cm body length and 27 cm breadth.
	// Front and rear observations stay narrow as the camera orbits.
	float projected_width = length(vec2(.62*sin(angle),.27*cos(angle)));
	float run = length(vec2(.62*cos(angle),.27*sin(angle)));
	float projected_height = length(vec2(.303*cos(pitch),run*sin(pitch)));
	footprint = vec2(projected_width,projected_height)*1.025;
	float centre_y = .136;
	float bottom_y = centre_y - .5*footprint.y*INV_VIEW_MATRIX[1].y;
	vec3 centre = origin + vec3(0.,centre_y,0.);
	// Ensure the lower contour lies just above the water without disabling
	// depth testing. Objects closer to the camera can still occlude the bird.
	if (bottom_y < .006) centre += back * min(.18, (.006-bottom_y)/max(.075, back.y));
	vec3 world = centre + INV_VIEW_MATRIX[0].xyz*VERTEX.x*footprint.x
		+ INV_VIEW_MATRIX[1].xyz*VERTEX.y*footprint.y;
	POSITION = PROJECTION_MATRIX*VIEW_MATRIX*vec4(world,1.);
}

vec4 photograph(int frame, vec2 uv) {
	if (any(lessThan(uv,vec2(0.))) || any(greaterThan(uv,vec2(1.)))) return vec4(0.);
	vec2 tile=vec2(float(frame%4),float(frame/4));
	// The atlas includes a transparent gutter for filtering and mipmaps.
	vec4 c=texture(views,(tile+(8.+uv*496.)/512.)/vec2(4.,3.));
	return vec4(c.rgb*c.a,c.a);
}

vec4 azimuth_ring(int base,vec2 uv) {
	float az = clamp(bearing,0.,4.);
	int first=int(floor(az));
	float blend=smoothstep(.42,.58,fract(az));
	if(side<0.) uv.x=1.-uv.x;
	if(blend<=.001 || first==4) return photograph(base+first,uv);
	// Register the head between adjacent photographs before blending.
	// The body is already registered at the centre of each frame.
	float offset = .13;
	if (first == 1) offset = .11;
	else if (first == 2) offset = -.08;
	else if (first == 3) offset = -.16;
	float shift=offset*(1.-smoothstep(.34,.70,uv.y));
	vec4 a=photograph(base+first,uv-vec2(shift*blend,0.));
	return mix(a,photograph(base+first+1,uv+vec2(shift*(1.-blend),0.)),blend);
}
void fragment() {
	float high=smoothstep(.50,.75,elevation);
	vec4 bird;
	if(high<=.001) bird=azimuth_ring(0,UV);
	else if(high>=.999) bird=azimuth_ring(6,UV);
	else bird=mix(azimuth_ring(0,UV),azimuth_ring(6,UV),high);
	float overhead=smoothstep(1.02,1.27,elevation);
	if(overhead>.001){
		vec2 screen_pos=vec2(UV.x-.5,.5-UV.y)*footprint;
		vec2 local=vec2(dot(screen_pos,bird_axis),dot(screen_pos,vec2(-bird_axis.y,bird_axis.x)));
		vec2 plane_uv=.5+local/vec2(.62,-.27);
		bird=mix(bird,photograph(11,plane_uv),overhead);
	}
	if(bird.a<.045) discard;
	float waterline=(1.-high)*smoothstep(.938,.996,UV.y);
	ALBEDO=bird.rgb/max(.045,bird.a)*mix(vec3(.94),vec3(.64,.78,.75),waterline*.65);
	ALPHA=smoothstep(.055,.92,bird.a)*(1.-waterline*.28);
	NORMAL=normalize((VIEW_MATRIX*vec4(vec3(0.,1.,0.),0.)).xyz*.75+VIEW*.25);
	ROUGHNESS=.94;
	SPECULAR=.06;
}
