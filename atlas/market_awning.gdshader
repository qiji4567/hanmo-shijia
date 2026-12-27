shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D linen : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 dye = vec3(.52,.34,.21);
uniform vec3 border = vec3(.82,.65,.36);
uniform vec2 wind = vec2(0.);
uniform float wet = 0.;
uniform float snow = 0.;
uniform float style = 0.;
varying vec3 world;

void vertex(){
	vec3 at=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float speed=length(wind);
	vec2 dir=wind/max(.01,speed);
	float strength=min(speed*.115,1.);
	float pulse=dot(at.xz,dir)*2.7-TIME*(2.35+.21*speed)+at.x*.45;
	float breeze=sin(pulse)+.34*sin(pulse*2.3+at.z*4.);
	float edge=UV2.x;
	float free_edge=UV2.y;
	float lift=strength*breeze;
	VERTEX.y+=free_edge*((1.-edge)*(.039*lift-.055*wet-.073*snow)+edge*.018*lift);
	vec2 push=dir*free_edge*edge*strength*(.071+.051*breeze);
	VERTEX+=(vec4(push.x,0.,push.y,0.)*MODEL_MATRIX).xyz;
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	float edge=UV2.x;
	vec2 uv=vec2(UV.x*4.15,UV.y*mix(2.45,.32,edge));
	float grain=dot(texture(linen,uv*1.37).rgb,vec3(.3,.59,.11));
	vec3 cloth=dye*clamp(.38+grain*1.25,.66,1.28);
	float stripe=abs(fract(UV.x*7.)-.5);
	float join=smoothstep(.47,.494,stripe);
	cloth*=1.-.18*join;
	if(edge>.5){
		float hem=abs(UV.y-.824);
		float line=1.-smoothstep(.016,.032,abs(hem-.092));
		float pattern=abs(abs(fract(UV.x*(28.+style*7.))-.5)*.16+hem-.065);
		float stitch=1.-smoothstep(.008,.016,pattern);
		cloth=mix(cloth,border,.74*max(line,stitch));
		cloth*=.83+.17*smoothstep(.0,.32,UV.y);
	}else{
		cloth*=.86+.14*UV2.y;
		cloth=mix(cloth,border,.48*smoothstep(.485,.499,stripe));
		cloth=mix(cloth,vec3(.78,.79,.81),snow*.91);
	}
	cloth*=1.-.22*wet;
	if(!OUTPUT_IS_SRGB)cloth=pow(cloth,vec3(2.2));
	ALBEDO=cloth;
	ROUGHNESS=.93-.21*wet;
	SPECULAR=.18;
	EMISSION=cloth*vec3(.106,.087,.062);
}
