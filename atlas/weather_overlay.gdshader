shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform sampler2D weather_map : filter_linear, repeat_disable;
varying vec2 ground;
void vertex(){ground=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;}
void fragment(){
	vec2 inside=vec2(84.,48.)-abs(ground);
	float boundary=smoothstep(0.,4.,min(inside.x,inside.y));
	if(boundary<=0.) discard;
	vec4 w=texture(weather_map,(ground+vec2(84.,48.))/vec2(168.,96.));
	vec3 color=mix(vec3(.15,.41,.59),vec3(.08,.25,.54),w.g);
	color=mix(color,vec3(.81,.89,1.),smoothstep(.04,.35,w.b));
	color=mix(color,vec3(.75,.74,.54),clamp(w.a-w.g,0.,1.));
	ALBEDO=color;
	ALPHA=clamp(max(w.g,max(w.a*.8,w.b*.6)),0.,1.)*.78*boundary;
}
