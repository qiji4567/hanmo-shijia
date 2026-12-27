shader_type spatial;
render_mode cull_disabled;
varying vec3 resting;
void vertex(){
	resting=vec3(UV,UV2.x);
}
float rand2(vec2 v){
	vec3 h=fract(v.xyx*vec3(.1031,.1073,.0973));
	h+=dot(h,h.yzx+33.33);
	return fract((h.x+h.y)*h.z);
}
void fragment(){
	vec3 p=resting;
	vec3 tone=COLOR.rgb;
	float eye=1.-smoothstep(.14,.27,max(tone.r,max(tone.g,tone.b)));
	float details=1.-smoothstep(.00032,.0018,length(fwidth(p)));
	float breast=smoothstep(-.018,.0,p.y)*(1.-smoothstep(.032,.05,p.y));
	float plumage=smoothstep(-.027,-.014,p.y)*(1.-smoothstep(.046,.054,p.x));
	float v=p.y+.27*abs(p.z)-.22*p.x+.00065*sin(248.*p.x);
	vec2 uv=vec2(p.x+.5*p.y,v)*vec2(163.,248.);
	uv.x+=.5*mod(floor(uv.y),2.);
	float arc=fract(uv.x)+.27*pow(abs(fract(uv.y)-.5)*2.,2.);
	float edge=smoothstep(.64,.90,arc)*(1.-smoothstep(.90,1.02,arc));
	float fibres=rand2(floor(vec2(p.x*465.,v*2624.+sin(p.x*360.))));
	float change=.065*breast*(edge-.34)+.15*(fibres-.5)+.056*(rand2(floor(uv))-.5);
	ALBEDO=tone*(1.+plumage*change*details);
	ROUGHNESS=mix(.85,.21,eye);
	SPECULAR=.17+.38*eye;
}
