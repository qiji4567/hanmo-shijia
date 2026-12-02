shader_type spatial;
render_mode cull_disabled;
uniform bool spots=false;
varying vec3 model_point;
void vertex(){model_point=VERTEX;}
float hash(vec2 n){return fract(sin(dot(n,vec2(137.37,57.23)))*43758.5453);}
void fragment(){
	vec3 p=model_point;
	float hair=hash(floor(p.xy*vec2(230.,310.) + p.z*174.));
	vec3 fur=COLOR.rgb * vec3(.49,.44,.37) * (.89+.16*hair);
	if(spots){
		vec2 uv=vec2((p.x+.72)*11.,(p.y+sin(p.x*8.)*.032)*20.);
		uv.x+=mod(floor(uv.y),2.)*.5;
		vec2 cell=floor(uv);
		vec2 offset=vec2(hash(cell),hash(cell+24.))*.47-.235;
		float patch=1.-smoothstep(.09,.26,length(fract(uv)-.5-offset));
		float band=smoothstep(.90,1.00,p.y)*(1.-smoothstep(1.08,1.16,p.y))*(1.-smoothstep(.08,.32,p.x));
		fur=mix(fur,vec3(.49,.41,.28),patch*band*smoothstep(.08,.40,hash(cell+19.))*.65);
	}
	ALBEDO=fur;
	ROUGHNESS=.96;
	SPECULAR=.09;
}
