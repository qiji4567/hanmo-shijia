shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
// Black outer lacquer, vermilion well, paired ear ledges and fine painted bands.
float stripe(float d, float w) {
	float aa=clamp(fwidth(d),.00008,.0016);
	return 1.-smoothstep(w-aa,w+aa,abs(d));
}
void fragment() {
	vec2 p=UV;
	float h=UV2.y;
	float layer=UV2.x;
	float r=length(p*vec2(1.,.55));
	float a=atan(p.x,.55*p.y+.000001);
	float rings=sin(r*3241.+3.*sin(8.*a)+h*33.)*.027;
	vec3 red=vec3(.341,.032,.009);
	vec3 black=vec3(.024,.010,.007);
	vec3 line=vec3(.735,.353,.102);
	vec3 pigment=black;
	float marks=0.;
	if(layer<.5){
		pigment=mix(black,red,stripe(h-.005,.0008));
	} else if(layer<1.5) {
		float band=stripe(h-.054,.010);
		pigment=mix(black,red,band*.71);
		float wave=h-.0535-.0049*sin(16.*a)-.0015*cos(32.*a);
		marks=stripe(wave,.00084)*band;
		marks+=stripe(h-.063,.00072)+stripe(h-.044,.00057);
	} else if(layer<2.5){
		marks=.78*stripe(r-.053,.00048);
	} else if(layer<3.5) {
		pigment=red*(.77+.19*smoothstep(.014,.053,h));
		float petal=.018+.005*cos(4.*a)+.0027*cos(8.*a);
		float motif=stripe(r-petal,.0014)+stripe(r-.031,.0011);
		pigment=mix(pigment,black,clamp(motif,0.,1.));
		marks=.78*stripe(r-.028,.00048)+.64*stripe(r-.008,.0006);
	} else if(layer<4.5) {
		float radial=length(vec2((abs(p.x)-.046)*.86,p.y));
		float foot=radial-.047;
		float curls=sin(142.*p.y)*.0037;
		pigment=mix(black,red,.83*stripe(radial-.040,.009));
		marks=stripe(foot-.003,.00062)+stripe(radial-.039-curls,.0013);
		pigment*=.85+.13*smoothstep(.062,.106,abs(p.x));
	} else {
		pigment=mix(black,red,.68*stripe(h-.067,.0012));
	}
	pigment=mix(pigment,line,min(marks,.93));
	ALBEDO=pigment*(1.+rings);
	ROUGHNESS=.28+.035*sin(a*19.+r*116.)+.04*marks;
	SPECULAR=.44;
	AO=.78+.22*smoothstep(.0,.08,h);
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	CLEARCOAT=.44;
	CLEARCOAT_ROUGHNESS=.26;
#endif
}
