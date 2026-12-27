shader_type spatial;
render_mode cull_disabled;

uniform vec3 pasture : source_color = vec3(.42,.57,.29);
uniform vec3 meadow : source_color = vec3(.66,.72,.39);
uniform float winter = 0.;
uniform float wet = 0.;
uniform sampler2D forest_cover : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform vec3 tint : source_color = vec3(.31,.45,.25);
uniform sampler2D world_surface : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 horizon : source_color=vec3(.70,.77,.78);
uniform sampler2D waterways : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D river_names : filter_nearest, repeat_disable;
uniform sampler2D weather_map : filter_linear, repeat_disable;
uniform sampler2D soil_map : hint_default_black, filter_linear, repeat_disable;
uniform float weather_ready = 0.;
uniform bool show_habitats = false;
uniform sampler2D habitat_map : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 shore_key : source_color;
uniform vec3 water_key : source_color;
varying vec3 pos;
varying float slope;

void vertex(){
	pos=VERTEX;
	slope=1.-NORMAL.y;
}
float hash2(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float grain(vec2 p){
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash2(i),hash2(i+vec2(1,0)),f.x),mix(hash2(i+vec2(0,1)),hash2(i+1.),f.x),f.y);
}
vec3 atlas_imagery(vec2 p){
	float lon=103.+p.x/2.8;
	float lat=mod(34.-p.y/2.4+90.,360.)-90.;
	if(lat>90.){lat=180.-lat;lon+=180.;}
	return texture(world_surface,vec2((lon+180.)/360.,clamp((90.-lat)/180.,.0005,.9995))).rgb;
}
vec3 regional_color(float depth,out float water){
	vec2 uv=clamp((pos.xz+vec2(84.,48.))/vec2(168.,96.),0.,1.);
	vec4 hydro=texture(waterways,uv);
	vec4 air=texture(weather_map,uv)*weather_ready;
	float basin=mix(wet,max(air.g,texture(soil_map,uv).r),weather_ready);
	float local_snow=air.b;
	float grains=grain(pos.xz*3.1)*.5+grain(pos.xz*9.4)*.32+grain(pos.xz*31.)*.18;
	vec3 satellite=atlas_imagery(pos.xz);
	// Preserve real land cover while lightening shaded satellite forests.
	vec3 earth=vec3(.076,.105,.059)+satellite*.82;
	float vegetation=smoothstep(-.065,.12,satellite.g-satellite.r);
	float dry=smoothstep(.025,.18,satellite.r-satellite.b)*(1.-vegetation*.7);
	vec2 cover_size=vec2(textureSize(forest_cover,0));
	vec3 forest=texture(forest_cover,(uv*(cover_size-1.)+.5)/cover_size).rgb;
	float warm=forest.b;
	vec3 growth=mix(pasture,meadow,grains)*.45;
	growth=mix(growth,mix(vec3(.11,.24,.08),vec3(.23,.35,.16),grains),warm);
	earth=mix(earth,growth,vegetation*.23);
	// The satellite supplies land cover; soften it into continuous wooded
	// slopes rather than representing kilometre-wide individual tree crowns.
	float edge=smoothstep(.14,.8,forest.r+.30*(grains-.5));
	float woodland=mix(forest.r,edge,.46)*vegetation*(1.-smoothstep(.17,.34,slope));
	vec3 evergreen=mix(vec3(.060,.127,.084),vec3(.068,.179,.083),warm);
	vec3 forest_hue=mix(tint,evergreen,max(forest.g,warm));
	// Soil moisture deepens the shaded parts without changing which
	// stands lose their leaves during a cold winter.
	vec3 shaded_wood=earth*(.64+.19*grains-.07*basin)+forest_hue*(.12+.085*edge);
	// In winter, litter and exposed boughs dominate deciduous woods;
	// retain the needle colour in stands with a high evergreen fraction.
	float bare_fraction=winter*(1.-warm)*(1.-forest.g);
	float wood_light=dot(earth,vec3(.22,.68,.10));
	shaded_wood=mix(shaded_wood,vec3(1.12,.92,.69)*wood_light+.025, bare_fraction);
	earth=mix(earth,shaded_wood,woodland);
	earth=mix(earth,vec3(.55,.415,.245),dry*.17);
	earth*=.88+.22*grains;
	float rock=smoothstep(.08,.44,slope);
	earth=mix(earth,vec3(.335,.30,.247)*(.78+.34*grains),rock*.46);
	float permanent=smoothstep(8.4,10.4,pos.y+grains*.60)*(1.-smoothstep(.35,.69,slope));
	float snow=max(permanent,local_snow*(.60+.4*grains));
	vec3 frost=mix(vec3(.70,.78,.82),vec3(.87,.90,.90),.58+.25*grains);
	earth=mix(earth,mix(frost,satellite,.20),snow);
	earth*=1.-basin*.22;
	float shallows=1.-smoothstep(.0,1.,hydro.a);
	float wave=sin(pos.z*7.4+pos.x*1.9+TIME*.75+grain(pos.xz*.68)*7.)
		*.52+sin(pos.x*6.7-pos.z*4.1+TIME*1.13+grain(pos.xz*1.2)*5.)*.48;
	float glint=smoothstep(.59,.96,wave)*.027;
	vec3 sea=mix(vec3(.035,.17,.235),vec3(.10,.32,.34),shallows*.85+(1.-depth)*.14);
	sea+=glint*(.45+.55*shallows);
	float inland=clamp(max(hydro.g,hydro.b),0.,1.);
	vec3 fresh=mix(vec3(.075,.30,.31),vec3(.19,.42,.40),grains*.7+glint);
	float loess=step(.8,texture(river_names,uv).r)*smoothstep(.54,.61,uv.x)*hydro.g*(1.-hydro.b);
	fresh=mix(fresh,vec3(.39,.28,.14),loess*(.58+.27*basin));
	fresh=mix(fresh,vec3(.62,.72,.72),local_snow*.6);
	float beach=(1.-smoothstep(.0,.06,hydro.a))*hydro.r*(1.-snow);
	earth=mix(earth,vec3(.58,.52,.36),beach*.44);
	earth=mix(earth,fresh,inland*.92);
	vec3 ground=mix(sea,earth,hydro.r);
	ground*=1.-air.r*.15;
	water=max(1.-hydro.r,inland);
	return mix(ground,vec3(.58,.65,.64),air.a*.07);
}
vec3 world_color(out float ocean){
	vec3 surface=atlas_imagery(pos.xz);
	float blue=(surface.b-max(surface.r,surface.g))/(surface.b+.012);
	ocean=smoothstep(.12,.36,blue)*(1.-smoothstep(.28,.7,surface.r));
	vec3 earth=vec3(.076,.105,.059)+surface*.82;
	vec3 sea=mix(vec3(.035,.17,.235),vec3(.10,.32,.34),clamp(surface.b*2.2,0.,1.));
	vec3 terrain=mix(earth,sea,ocean);
	return terrain;
}
void fragment(){
	vec2 edges=abs(pos.xz)-vec2(84.,48.);
	float outside=max(edges.x,edges.y);
	vec2 r=abs(pos.xz)/vec2(84.,48.);
	float rounded=pow(pow(r.x,8.)+pow(r.y,8.),.125);
	float blend=smoothstep(.82,1.,rounded);
	vec3 color=vec3(0.);
	float water=0.;
	if(outside<0.){color=regional_color(UV2.x,water);}
	if(blend>0.){
		float ocean=0.;
		color=mix(color,world_color(ocean),blend);
		water=mix(water,ocean,blend);
	}
	float diagram=0.;
	if(show_habitats && outside<=0.){
		vec2 uv=(pos.xz+vec2(84.,48.))/vec2(168.,96.);
		vec3 key=texture(habitat_map,uv).rgb;
		vec4 hydro=texture(waterways,uv);
		float amount=max(1.-hydro.r,max(hydro.b,smoothstep(.57,.91,hydro.g)));
		if(amount>=.50) key=water_key;
		else if(amount>.10 || hydro.g>.36) key=shore_key;
		// Keep relief legible while holding the palette steady across seasons.
		diagram=smoothstep(0.,1.7,-outside);
		color=mix(color,key,diagram*.96);
		water=0.;
	}
	float haze=smoothstep(25.,155.,outside);
	ALBEDO=color*(1.-haze)*(1.-diagram*.79);
	EMISSION=horizon*haze+color*diagram*.65;
	ROUGHNESS=mix(.83,.5,water);
	SPECULAR=.13;
}
