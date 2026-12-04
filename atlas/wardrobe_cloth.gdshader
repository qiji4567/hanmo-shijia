shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 dye : source_color;
uniform vec4 thread : source_color;
uniform int weave = 0;
uniform bool binding = false;
uniform bool silk = false;
uniform sampler2D drapery : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D flax : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

float stroke(float value, float width) {
	float edge = abs(fract(value + 0.5) - 0.5);
	return 1.0 - smoothstep(width, width + max(fwidth(value), 0.014), edge);
}

float weave_mark(vec2 p) {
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
	return mark;
}

void fragment() {
	float height;
	if (binding) {
		float edge_distance = min(UV.y, 1.0 - UV.y);
		float edge_footprint = max(fwidth(UV.y), 0.006);
		float ridge = 1.0 - smoothstep(0.043, 0.085 + edge_footprint, abs(edge_distance - 0.085));
		float stitch_row = 1.0 - smoothstep(0.022, 0.038 + edge_footprint, abs(edge_distance - 0.21));
		float stitch_lod = 1.0 - smoothstep(0.38, 1.02, fwidth(UV.x));
		float stitch_offset = step(0.5, UV.y) * 0.5;
		float stitches = stroke(UV.x + stitch_offset, 0.27) * stitch_row * stitch_lod;
		float yarn = dot(texture(flax, UV * vec2(0.064, 0.24)).rgb, vec3(0.299, 0.587, 0.114));
		ALBEDO = mix(dye.rgb, thread.rgb, 0.13 * ridge + 0.36 * stitches) * (0.82 + 0.32 * yarn);
		height = (yarn - 0.5) * 0.0006 + ridge * 0.0007 + stitches * 0.00032;
		AO = 0.99 - 0.11 * (1.0 - smoothstep(0.0, 0.095, edge_distance));
		ROUGHNESS = 0.92 + 0.06 * yarn;
	} else {
		vec2 p = UV * vec2(28.0, 26.0);
		float footprint = max(fwidth(p.x), fwidth(p.y));
		float detail = 1.0 - smoothstep(0.13, 0.64, footprint);
		float mark = weave_mark(p) * detail;
		float fibers = sin(p.x*25.13)*sin(p.y*31.42);
		float fiber_lod = 1.0-smoothstep(0.025,0.13,footprint);
		vec2 strands=UV*vec2(5.0,6.5);
		float yarn=dot(texture(flax,strands).rgb,vec3(.299,.587,.114));
		float fleck=dot(texture(flax,UV*vec2(1.4,1.9)+vec2(.31,.77)).rgb,vec3(.299,.587,.114));
		// The panels hang from the shoulders or waist. Keep the fabric grain
		// vertical even where the silhouette tapers into gathers.
		vec2 panel_uv=vec2(UV.x+.26+.015*sin(UV.y*5.3),1.49-UV.y*.92);
		float drape=dot(texture(drapery,panel_uv).rgb,vec3(.299,.587,.114))-.60;
		float warp=sin(UV.y*32.0+1.6*sin(UV.x*23.0));
		float sewn=sin(6.28318*UV.x*11.0+0.8*warp+UV.y*3.2);
		float diagonal=sin(48.0*UV.y+5.0*sin(UV.x*12.0));
		float valley=pow(1.0-abs(sewn),3.3);
		float crumple=diagonal*.28+sewn*.72;
		float occlusion=.96+.032*crumple-.055*valley;
		vec3 linen=mix(dye.rgb,thread.rgb,mark*(.065+.06*fleck));
		ALBEDO=linen*occlusion*(.72+.39*yarn+.12*fleck+.043*fibers*fiber_lod)*clamp(1.+2.30*drape,.52,1.42);
		height=(yarn-.5)*.00068+(fleck-.5)*.00038+crumple*.00047+drape*.0038;
		AO=.86+.14*(1.0-valley);
		ROUGHNESS=(silk?.57:.86)+.07*yarn-.07*drape;
	}
	vec3 dpdx=dFdx(VERTEX), dpdy=dFdy(VERTEX);
	vec3 u=cross(dpdy,NORMAL), v=cross(NORMAL,dpdx);
	float det=dot(dpdx,u);
	NORMAL=normalize(abs(det)*NORMAL-sign(det)*(dFdx(height)*u+dFdy(height)*v)+NORMAL*.0000001);
	SPECULAR=silk?.31:.16;
}
