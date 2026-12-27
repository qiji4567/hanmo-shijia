shader_type spatial;
render_mode cull_disabled;
uniform bool silver;

float skin_grain(vec2 at){
	vec3 h=fract(at.xyx*vec3(.1031,.1030,.0973));
	h+=dot(h,h.yzx+33.33);
	return fract((h.x+h.y)*h.z);
}

void fragment() {
	vec3 tint = COLOR.rgb;
	vec2 pos = UV;
	if (UV2.y > .5 && UV2.y < 1.5) {
		float flank = smoothstep(.008,.045,abs(UV2.x));
		float gill = abs(pos.x-.148 + .029*cos((pos.y-.003)*24.));
		tint *= 1.-.33*flank*(1.-smoothstep(.001,.004,gill));
		float band = abs(pos.y-.006*sin(pos.x*17.));
		tint *= 1.-.17*flank*(1.-smoothstep(.001,.004,band));
		float fine=1.-smoothstep(.0005,.0035,length(fwidth(pos)));
		vec2 skin=pos+vec2(.009*sin(pos.y*44.),.012*sin(pos.x*15.));
		float fleck=skin_grain(floor(skin*vec2(241.,426.)));
		tint*=1.+fine*(fleck-.5)*.13;
		if(silver) {
			// Naked carp lack the regular overlapping scales of common carp.
			vec2 pigment=skin*vec2(78.,118.);
			float seed=skin_grain(floor(pigment));
			float point=1.-smoothstep(.08,.25,length(fract(pigment)-.5));
			tint*=1.-.29*point*step(.64,seed)*flank*smoothstep(-.04,.021,pos.y)*fine;
			tint+=vec3(.054,.079,.066)*flank*pow(1.-abs(dot(NORMAL,VIEW)),2.);
		}
		if (!silver && pos.x<.131) {
			vec2 cell = pos*vec2(55.,76.);
			float detail = 1.-smoothstep(.35,1.4,length(fwidth(cell)));
			cell.x += .5*mod(floor(cell.y),2.);
			vec2 p = fract(cell)-.5;
			float edge = p.x+.9*p.y*p.y;
			tint *= 1.+detail*(.14*smoothstep(.18,.41,edge)-.25*smoothstep(.41,.50,edge));
		}
	}
	if(UV2.y>2.5){
		float rim=abs(pos.x-.148+.029*cos((pos.y-.003)*24.));
		tint*=1.-.26*(1.-smoothstep(.001,.004,rim));
		tint+=vec3(.094,.084,.053)*smoothstep(.118,.153,pos.x);
	}
	if (!FRONT_FACING) NORMAL=-NORMAL;
	ALBEDO = OUTPUT_IS_SRGB ? tint : pow(tint,vec3(2.2));
	ROUGHNESS = UV2.y>1.5 ? .44 : .24;
	SPECULAR = .68;
}
