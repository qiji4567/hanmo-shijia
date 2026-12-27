shader_type spatial;
render_mode cull_disabled;
uniform bool silver;

void fragment() {
	vec3 tint = COLOR.rgb;
	vec2 pos = UV;
	if (UV2.y > .5 && UV2.y < 1.5) {
		float flank = smoothstep(.008,.045,abs(UV2.x));
		float gill = abs(pos.x-.136 + .008*cos(pos.y*54.));
		tint *= 1.-.33*flank*(1.-smoothstep(.001,.004,gill));
		float band = abs(pos.y-.006*sin(pos.x*17.));
		tint *= 1.-.17*flank*(1.-smoothstep(.001,.004,band));
		if (!silver && pos.x<.131) {
			vec2 cell = pos*vec2(55.,76.);
			float detail = 1.-smoothstep(.35,1.4,length(fwidth(cell)));
			cell.x += .5*mod(floor(cell.y),2.);
			vec2 p = fract(cell)-.5;
			float edge = p.x+.9*p.y*p.y;
			tint *= 1.+detail*(.14*smoothstep(.18,.41,edge)-.25*smoothstep(.41,.50,edge));
		}
	}
	if (!FRONT_FACING) NORMAL=-NORMAL;
	ALBEDO = OUTPUT_IS_SRGB ? tint : pow(tint,vec3(2.2));
	ROUGHNESS = UV2.y>1.5 ? .44 : .24;
	SPECULAR = .68;
}
