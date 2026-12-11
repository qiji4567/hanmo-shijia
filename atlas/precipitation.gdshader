shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://atlas/snowflake.gdshaderinc"
uniform float opacity=.55;
uniform float lean=.15;
uniform float aggregate=0.;
uniform float daylight=1.;
uniform bool snow=false;
uniform vec2 shelter_half=vec2(0.);
uniform vec2 shelter_axis=vec2(1.,0.);
uniform vec3 shelter_center=vec3(0.);
uniform float shelter_rise=0.;
varying float spin;
varying flat float clump;
varying float brightness;

void vertex(){
	vec4 origin=MODEL_MATRIX[3];
	if(snow){
		float seed=fract(sin(float(INSTANCE_ID)*19.41+1.7)*4375.13);
		clump=aggregate*(.73+.27*cos(seed*TAU));
		VERTEX.xy*=1.+.55*clump;
		spin=seed*TAU + TIME*(.63+seed);
		origin.xz+=vec2(sin(1.3*spin),cos(.83*spin))*(.045+.10*seed);
		float range_m=length(origin.xyz-CAMERA_POSITION_WORLD);
		float pixel_m=2.*range_m/max(1.,VIEWPORT_SIZE.y*abs(PROJECTION_MATRIX[1][1]));
		VERTEX.xy*=max(.53+seed*1.15,pixel_m*1.5/.027);
		VERTEX.x*=.58+.42*abs(cos(spin));
		brightness=(.72+.28*abs(sin(spin)))*smoothstep(.16,.52,range_m);
	}else{
		VERTEX.x+=VERTEX.y*lean;
		clump=0.;
		spin=0.;
		brightness=1.;
	}
	if(shelter_half.x>0.){
		vec2 delta=origin.xz-shelter_center.xz;
		vec2 roof=abs(vec2(dot(delta,shelter_axis),dot(delta,vec2(-shelter_axis.y,shelter_axis.x))))/shelter_half;
		float edge=max(roof.x,roof.y);
		if(edge<1. && origin.y<shelter_center.y+(1.-edge)*shelter_rise){ brightness=0.; }
	}
	// CPU particles collapse the instance basis while a particle is inactive.
	// Billboarding must retain that zero scale at the emission origin.
	VERTEX.xy*=length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],origin);
}

void fragment(){
	vec2 p=UV*2.-1.;
	float density=snow ? snowflake_alpha(p,spin) : (1.-smoothstep(.05,1.,abs(p.x)))*(1.-smoothstep(.15,1.,abs(p.y)));
	if (snow && clump>.20) {
		density=max(density,clump*snowflake_alpha((p-vec2(.28,.10))*1.65,spin));
		density=max(density,clump*snowflake_alpha((p+vec2(.24,.21)).yx*1.7,spin));
	}
	ALBEDO=snow?mix(vec3(.29,.36,.46),vec3(.96,.97,1.),daylight):vec3(.72,.82,.85);
	ALPHA=density*opacity*brightness;
}
