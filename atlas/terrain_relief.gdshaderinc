uniform sampler2D land_height_map : repeat_enable, filter_linear_mipmap;
uniform float weather_snowline = -8000.;

vec2 mapped_land_slope(vec2 uv) {
	vec2 cell=1./vec2(textureSize(land_height_map,0));
	vec2 north=vec2(uv.x,max(cell.y*.5,uv.y-cell.y));
	vec2 south=vec2(uv.x,min(1.-cell.y*.5,uv.y+cell.y));
	float west=textureLod(land_height_map,uv-vec2(cell.x,0.),0.).r;
	float east=textureLod(land_height_map,uv+vec2(cell.x,0.),0.).r;
	float rise_z=textureLod(land_height_map,north,0.).r-textureLod(land_height_map,south,0.).r;
	return vec2((west-east)/max(.22,sin(PI*uv.y)),rise_z)*(.5*20000./37065.);
}

float land_relief_noise(vec2 point) {
	vec2 i=floor(point),f=fract(point);
	f=f*f*(3.-2.*f);
	return mix(mix(terrain_grain_hash(i),terrain_grain_hash(i+vec2(1.,0.)),f.x),
		mix(terrain_grain_hash(i+vec2(0.,1.)),terrain_grain_hash(i+1.),f.x),f.y);
}

float alpine_spurs(vec2 km,float footprint) {
	// Secondary crests and valley branches sit between the source elevation posts.
	vec2 q=mat2(vec2(.81,.59),vec2(-.59,.81))*km;
	vec2 warp=vec2(land_relief_noise(q/22.),land_relief_noise((q+38.)/17.));
	q+=11.*(warp-.5);
	float crest=1.-smoothstep(0.,.92,abs(2.*land_relief_noise(q/vec2(12.8,8.3))-1.));
	float branch=1.-smoothstep(0.,.88,abs(2.*land_relief_noise((q+8.)/vec2(6.1,3.7))-1.));
	return (crest*crest+.31*branch*branch*(1.-smoothstep(420.,1450.,footprint)))-.5;
}

vec2 hillshade_slope(vec2 mesh_slope,vec2 geographic_uv,vec2 world_xz,float alpine,float footprint) {
	vec2 slope=mesh_slope;
	if(footprint>24.) {
		slope=mix(slope,mapped_land_slope(geographic_uv),smoothstep(55.,490.,footprint));
		vec2 km=world_xz*.001;
		float spurs=alpine_spurs(km,footprint);
		vec2 dx=dFdx(km),dy=dFdy(km);
		float det=dx.x*dy.y-dx.y*dy.x;
		vec2 crest_slope=vec2(dy.y*dFdx(spurs)-dx.y*dFdy(spurs),dx.x*dFdy(spurs)-dy.x*dFdx(spurs));
		float detail=smoothstep(34.,110.,footprint)*(1.-smoothstep(1200.,4500.,footprint));
		float ruggedness=.22+.78*smoothstep(.012,.13,length(slope));
		slope-=clamp(crest_slope*sign(det)/max(abs(det),1e-8),vec2(-.48),vec2(.48))*(.19*alpine*detail*ruggedness);
	}
	return slope;
}

vec3 aerial_land_normal(vec3 normal,mat4 world_to_view,vec2 slope,vec2 tangent,float footprint) {
	vec2 curved_slope=slope+tangent/6371008.8;
	vec3 geographic_normal=normalize(vec3(curved_slope.x,1.,curved_slope.y));
	vec3 projected=(world_to_view*vec4(geographic_normal,0.)).xyz;
	return normalize(mix(normal,projected,smoothstep(48.,490.,footprint)));
}

vec3 coat_and_shade(vec3 soil,vec3 satellite,vec2 slope,float snow_fraction,float footprint) {
	float exposed=smoothstep(.10,.36,length(slope));
	float image_luma=dot(satellite,vec3(.30,.53,.17));
	vec3 snow_color=mix(vec3(.62,.70,.77),vec3(.92,.94,.95),smoothstep(.12,.72,image_luma));
	vec3 ground=mix(soil,snow_color,snow_fraction*(1.-.63*exposed));
	float relief=clamp(dot(slope,vec2(-3.9,-2.7)),-.56,.58);
	return ground*(1.+relief*smoothstep(5.,70.,footprint));
}

float aerial_snow_cover(float local_snow,float elevation,float footprint) {
	float mountain_weather=smoothstep(weather_snowline-850.,weather_snowline+125.,elevation);
	return local_snow*mix(1.,mountain_weather,smoothstep(12.,180.,footprint));
}
