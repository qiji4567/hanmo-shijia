shader_type spatial;
render_mode cull_disabled;
varying vec3 p;
void vertex(){p=VERTEX;}
float hash2(vec2 v){return fract(sin(dot(v,vec2(131.7,53.09)))*14538.95);}
void fragment(){
	vec3 hair=mix(vec3(.24,.129,.060),vec3(.34,.19,.083),smoothstep(-.60,.14,p.x));
	float belly=1.-smoothstep(.62,.83,p.y);
	float band=smoothstep(.86,.98,p.y)*(1.-smoothstep(1.11,1.16,p.y))*(1.-smoothstep(.07,.25,p.x));
	vec2 cell=vec2((p.x+.8)*8.,(p.y+.04*sin(p.x*14.))*20.);
	cell.x+=mod(floor(cell.y),2.)*.42;
	vec2 d=fract(cell)-.5;
	float mark=(1.-smoothstep(.14,.31,length(d*vec2(.97,1.14))))*band;
	float fur=hash2(floor(p.xy*vec2(125.,280.)));
	ALBEDO=mix(mix(hair,vec3(.50,.39,.25),belly),vec3(.66,.55,.36),mark*.83)*(.91+.13*fur);
	ROUGHNESS=.91;
	SPECULAR=.16;
}
