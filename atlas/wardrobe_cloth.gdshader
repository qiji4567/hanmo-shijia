shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://atlas/cloth_motion.gdshaderinc"

uniform vec4 dye : source_color;
uniform vec4 thread : source_color;
uniform int weave = 0;
uniform bool binding = false;
uniform bool silk = false;
uniform sampler2D drapery : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D flax : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float wetness = 0.0;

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

void vertex() {
	VERTEX += cloth_offset(VERTEX, UV, MODEL_MATRIX) * (1.0 - wetness * 0.42);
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
		// UV.y is metres down the garment. Tile the photographed yarn so a
		// thread is about a third of a millimetre and mipmaps hide it farther away.
		vec2 strands = vec2(UV.x * 36.0, UV.y * 72.0);
		vec3 yarn_rgb = texture(flax, strands).rgb;
		vec3 fleck_rgb = texture(flax, strands * 1.73 + vec2(.19, .47)).rgb;
		float yarn = dot(yarn_rgb, vec3(.299, .587, .114));
		float fleck = dot(fleck_rgb, vec3(.299, .587, .114));
		float thread_lod = 1.0 - smoothstep(.04, .22, max(fwidth(strands.x), fwidth(strands.y)));
		vec2 panel_uv = vec2(UV.x * .82 + .09, 1.35 - UV.y * .78);
		vec3 drape_rgb = texture(drapery, panel_uv).rgb;
		float drape = dot(drape_rgb, vec3(.299, .587, .114)) - .58;
		vec3 dyed = mix(dye.rgb, thread.rgb, mark * (.08 + .05 * fleck));
		float yarn_tone = clamp(.64 + .95 * (yarn - .46) + .16 * (fleck - .5), .4, 1.32);
		ALBEDO = dyed * yarn_tone * clamp(.8 + 1.05 * drape, .48, 1.38);
		if (silk) ALBEDO = mix(ALBEDO, dyed * (0.92 + 0.22 * yarn), .4);
		height = (yarn - .5) * .00022 * thread_lod + (fleck - .5) * .0001 * thread_lod + drape * .0042;
		AO = clamp(.74 + .28 * (drape + .58) + .06 * (yarn - .5), .62, 1.0);
		ROUGHNESS = (silk ? .31 : .74) + .16 * (1.0 - yarn) * thread_lod - (silk ? .06 : .03) * drape;
	}
	vec3 dpdx=dFdx(VERTEX), dpdy=dFdy(VERTEX);
	vec3 u=cross(dpdy,NORMAL), v=cross(NORMAL,dpdx);
	float det=dot(dpdx,u);
	NORMAL=normalize(abs(det)*NORMAL-sign(det)*(dFdx(height)*u+dFdy(height)*v)+NORMAL*.0000001);
	ALBEDO *= 1.0 - wetness * 0.20;
	ROUGHNESS = mix(ROUGHNESS, max(ROUGHNESS - 0.22, 0.28), wetness);
	SPECULAR=silk?.31:.16;
	SPECULAR = mix(SPECULAR, SPECULAR + 0.12, wetness);
}
