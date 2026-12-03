shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 dye : source_color;
uniform vec4 thread : source_color;
uniform int weave = 0;
uniform sampler2D flax : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 cloth_point;

void vertex() {
	cloth_point = VERTEX;
}

float stroke(float value, float width) {
	float edge = abs(fract(value + 0.5) - 0.5);
	return 1.0 - smoothstep(width, width + max(fwidth(value), 0.014), edge);
}

void fragment() {
	vec2 p = UV * vec2(24.0, 24.0);
	vec2 cell = fract(p) - 0.5;
	float a = stroke(p.x + p.y, 0.052);
	float b = stroke(p.x - p.y, 0.052);
	float mark = 0.0;
	if (weave == 1) mark = stroke(p.x * 0.7, 0.07);
	if (weave == 2) mark = max(a,b);
	if (weave == 3) mark = stroke(p.y + abs(cell.x) * 1.4, 0.08);
	if (weave == 4) mark = 1.0 - smoothstep(0.15,0.23,length(cell));
	if (weave == 5) mark = max(stroke(p.x,0.055), stroke(p.y,0.07));
	if (weave == 6) mark = stroke(p.y + sin(p.x * 3.14159) * 0.23,0.09);
	if (weave == 7) mark = a * step(0.37,fract(p.x*0.5 + floor(p.y)*0.5));
	if (weave == 8) mark = 1.0 - smoothstep(0.21,0.32,abs(cell.x)*1.6+abs(cell.y)*0.75);
	if (weave == 9) mark = max(stroke(length(cell)*2.0,0.095), stroke(p.y*0.5,0.07)*0.6);
	float detail = 1.0 - smoothstep(0.13, 0.64, max(fwidth(p.x), fwidth(p.y)));
	float fibers = sin(p.x*25.13)*sin(p.y*31.42);
	float fiber_lod = 1.0-smoothstep(0.025,0.13,max(fwidth(p.x),fwidth(p.y)));
	vec2 strands=UV*vec2(5.3,6.8);
	float yarn=dot(texture(flax,strands).rgb,vec3(.299,.587,.114));
	float warp=sin(UV.y*32.0+1.6*sin(UV.x*23.0));
	float sewn=sin(6.28318*UV.x*11.0+0.8*warp+UV.y*3.2);
	float diagonal=sin(48.0*UV.y+5.0*sin(UV.x*12.0));
	float valley=pow(1.0-abs(sewn),3.3);
	float crumple=diagonal*.28+sewn*.72;
	float occlusion=.96+.032*crumple-.055*valley;
	vec3 linen=mix(dye.rgb,thread.rgb,mark*detail*.16);
	ALBEDO=linen*occlusion*(.81+.48*yarn+.035*fibers*fiber_lod);
	float height=(yarn-.5)*.00055+crumple*.00052;
	vec3 dpdx=dFdx(VERTEX), dpdy=dFdy(VERTEX);
	vec3 u=cross(dpdy,NORMAL), v=cross(NORMAL,dpdx);
	float det=dot(dpdx,u);
	NORMAL=normalize(abs(det)*NORMAL-sign(det)*(dFdx(height)*u+dFdy(height)*v)+NORMAL*.0000001);
	AO=.86+.14*(1.0-valley);
	ROUGHNESS=.87+.08*yarn-mark*detail*.105;
	SPECULAR=.24;
	RIM=.055;
	RIM_TINT=.73;
}
