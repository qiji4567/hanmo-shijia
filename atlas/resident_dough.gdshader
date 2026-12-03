shader_type spatial;
render_mode diffuse_burley,cull_disabled;
varying vec3 local_p;
void vertex(){local_p=VERTEX;}
float scatter(vec3 p){
	p=fract(p*vec3(.1031,.11369,.13787));
	p+=dot(p,p.yzx+19.19);
	return fract((p.x+p.y)*p.z);
}
void fragment(){
	vec3 p=local_p;
	float rough_grain=scatter(floor(p*vec3(420.,90.,370.)));
	float visible=1.-smoothstep(.001,.012,max(length(dFdx(p)),length(dFdy(p))));
	float fold=p.z-.08*sin(p.x*10.);
	float vein=exp(-pow(fold/.035,2.))*smoothstep(-.05,.32,p.y);
	float flour=.21+.10*sin(p.x*28.+sin(p.z*29.)*2.6)+.07*sin(p.z*47.+p.x*5.);
	vec3 base=mix(vec3(.47,.344,.209),vec3(.74,.654,.495),flour+visible*rough_grain*.23);
	ALBEDO=base*(1.-.15*vein)*(.96+.08*rough_grain*visible);
	ROUGHNESS=.94;
	SPECULAR=.19;
}
