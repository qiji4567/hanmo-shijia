shader_type spatial;
uniform int crop_stage=2;
uniform bool rice=false;
uniform float field_water=.35;
render_mode cull_disabled;

uniform sampler2D biome : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D hydro : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D river_names : repeat_disable, filter_nearest;
uniform sampler2D world_biome : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grass_scan : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D soil_scan : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D loam_scan : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec2 detail_origin;
uniform vec2 global_origin;
uniform int season;
uniform float wet;
#include "res://atlas/ground_weather.gdshaderinc"
#include "res://atlas/hazard_ground.gdshaderinc"
uniform float snow;
uniform float rain_rate;
varying vec3 ground_pos;
varying vec3 cover;
varying float steppe_cover;
varying vec3 terrain_normal;

void vertex(){
	ground_pos=VERTEX;
	cover=COLOR.rgb;
	steppe_cover=COLOR.a;
	terrain_normal=NORMAL;
}

float hash2(vec2 p){
	vec3 q=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float value_noise(vec2 p){
	vec2 i=floor(p), f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash2(i),hash2(i+vec2(1,0)),f.x),
		mix(hash2(i+vec2(0,1)),hash2(i+1.),f.x),f.y);
}

void fragment(){
	vec2 p=mod(ground_pos.xz+detail_origin,65536.);
	float footprint=max(length(dFdx(p)),length(dFdy(p)));
	float close=1.-smoothstep(.55,9.,footprint);
	vec3 satellite=texture(biome,UV).rgb;
	vec2 hydro_size=vec2(textureSize(hydro,0));
	vec4 waters=texture(hydro,(UV*(hydro_size-1.)+.5)/hydro_size);
	if(any(lessThan(UV,vec2(0.))) || any(greaterThan(UV,vec2(1.)))){
		vec2 lonlat=vec2(73.+60.*UV.x,54.-40.*UV.y);
		satellite=texture(world_biome,vec2((lonlat.x+180.)/360.,(90.-lonlat.y)/180.)).rgb;
		waters=vec4(smoothstep(-.03,.12,ground_pos.y),0.,0.,.69);
	}
	float inland=max(waters.b,smoothstep(.57,.91,waters.g));
	float water=smoothstep(.39,.51,max(1.-waters.r,inland));
	float shore=(1.-smoothstep(.10,.43,abs(max(1.-waters.r,inland)-.43)));
	float green=cover.r;
	float dry=cover.g;
	float rock=cover.b;
	float broad=value_noise(p/640.)*.65+value_noise(p/193.)*.35;
	float meadow=value_noise(p/38.);
	vec3 pasture=mix(vec3(.135,.159,.112),vec3(.270,.262,.186),broad);
	vec3 grove=mix(vec3(.063,.097,.077),vec3(.137,.164,.118),broad);
	if (season==1) {pasture*=vec3(.83,.98,.87); grove*=vec3(.80,.95,.85);}
	if (season==2) {pasture*=vec3(1.45,.99,.64); grove*=vec3(1.48,1.02,.68);}
	if (season==3) {pasture*=vec3(1.24,1.02,.90); grove*=vec3(1.24,1.04,.92);}
	float forest=smoothstep(.43,.70,green);
	vec3 earth=mix(pasture,grove,forest);
	earth=mix(earth,vec3(.33,.244,.145)*(.8+.4*broad),dry);
	earth=mix(earth,vec3(.246,.235,.206)*(.77+.48*broad),rock);
	earth=mix(earth,satellite*.78+vec3(.045,.052,.028),.18+.58*smoothstep(120.,2600.,footprint));
	// Adjacent field groups change row direction along gentle swales.
	vec2 km=(ground_pos.xz+global_origin)*.001;
	vec2 ridge_km=km+2.4*vec2(value_noise(km/9.7),value_noise((km+19.)/10.8));
	float basin=value_noise(ridge_km/vec2(6.2,2.75));
	float slope=length(terrain_normal.xz)/max(.1,terrain_normal.y);
	float foothill=smoothstep(.46,.69,basin+.16*green+min(.31,3.4*slope));
	float regional=smoothstep(6.,85.,footprint);
	float rolling=(1.-dry)*(1.-rock)*(1.-water)*(1.-steppe_cover);
	// Kilometre-scale cultivated blocks follow broad valley axes. Field rows
	// merge into the block's mean tone once their projected width is subpixel.
	vec2 valley=mat2(vec2(.913,.408),vec2(-.408,.913))*ridge_km;
	vec2 parcels=valley/vec2(2.7,1.05);
	parcels.x+=.45*floor(parcels.y)+.24*value_noise(valley*.68);
	float plot_tone=hash2(floor(parcels));
	float resolve=1.-smoothstep(.24,.95,max(fwidth(parcels.x),fwidth(parcels.y)));
	float cultivation_tone=mix(.5,plot_tone,resolve*.74);
	vec3 bottomland=mix(vec3(.164,.193,.139),vec3(.336,.288,.187),cultivation_tone);
	vec3 forest_belt=mix(vec3(.091,.141,.111),vec3(.149,.174,.134),value_noise(ridge_km*.87));
	vec3 mosaic=mix(bottomland,forest_belt,foothill);
	if(season==2) mosaic*=vec3(1.20,1.02,.84);
	if(season==3) mosaic*=vec3(1.12,1.01,.93);
	earth=mix(earth,mosaic,regional*rolling*.51);
	float relief_light=clamp(dot(normalize(terrain_normal).xz,vec2(-7.5,-5.2)),-.41,.51);
	earth*=1.+relief_light*regional;
	vec2 river_bend=vec2(value_noise(p/660.),value_noise((p+130.)/720.));
	vec2 field_pos=mat2(vec2(.921,.389),vec2(-.389,.921))*(p+river_bend*187.);
	vec2 blocks=field_pos/vec2(327.,194.);
	vec2 block=floor(blocks);
	vec2 plots=fract(blocks)*vec2(2.+floor(hash2(block)*4.),7.);
	if (hash2(block)>.63) plots=fract(blocks.yx)*vec2(3.,6.);
	float crop=hash2(block*9.+floor(plots));
	vec2 edge=min(fract(plots),1.-fract(plots));
	float inside=smoothstep(.008,.055,min(edge.x,edge.y));
	float cultivation=(1.-forest)*(1.-dry)*(1.-rock)*smoothstep(.39,.65,broad)*(1.-water)*(1.-steppe_cover);
	vec3 crops=mix(vec3(.198,.219,.153),vec3(.291,.264,.174),crop);
	if(crop_stage==4) crops=mix(vec3(.285,.232,.106),vec3(.401,.335,.151),crop);
	if(crop_stage==0 || crop_stage==1 || crop_stage==5) crops=mix(vec3(.147,.114,.080),vec3(.252,.207,.133),crop);
	// At human scale, planted geometry identifies the actual worked plots.
	float aerial=smoothstep(.32,2.5,footprint)*(1.-smoothstep(12.,48.,footprint));
	if(rice) crops=mix(crops,vec3(.12,.21,.19),field_water*(crop_stage <= 2 ? .48 : .12));
	earth=mix(earth,crops,cultivation*inside*aerial*.48);
	// Grey-green herbage, dry litter and exposed loam break up at different
	// lengths. Rotate and warp the scans so stones do not form a square grid.
	vec2 rotated=mat2(vec2(.76,.65),vec2(-.65,.76))*p;
	float clump=value_noise(rotated*.23)+.31*value_noise(p*.83);
	float tufts=smoothstep(.37,.87,clump);
	float hollow=smoothstep(.46,.75,.58*value_noise(rotated*.07)+.42*value_noise(p*.16));
	float luma=dot(texture(grass_scan,rotated/9.1+river_bend).rgb,vec3(.31,.53,.16))*.56
		+dot(texture(grass_scan,p/3.8).rgb,vec3(.31,.53,.16))*.44;
	vec3 grit=texture(soil_scan,p/4.15+river_bend).rgb;
	vec3 dark_soil=texture(loam_scan,rotated/6.3).rgb;
	float bare=clamp((.22+.74*hollow+.28*meadow)*(1.-tufts*.82)+shore*.57+dry*.72+rock*.39,0.,1.);
	vec3 dirt=mix(grit,dark_soil,clamp(hollow*.6+wet*.44,0.,1.));
	float soil_light=dot(dirt,vec3(.31,.54,.15));
	vec3 loam=mix(vec3(.088,.073,.059),vec3(.345,.264,.177),clamp(soil_light*1.55,0.,1.));
	vec3 herbage=earth*(.58+1.16*luma)*(.87+.26*tufts);
	herbage=mix(herbage,vec3(.228,.194,.133)*(.7+luma),smoothstep(.47,.83,meadow)*.67);
	earth=mix(earth,mix(herbage,loam,bare),close);
	float micro=(luma*.038+soil_light*.017+tufts*.038)*close*(1.-water);
	vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX);
	vec3 u=cross(dy,NORMAL),v=cross(NORMAL,dx);
	float det=dot(dx,u);
	NORMAL=normalize(abs(det)*NORMAL-sign(det)*(dFdx(micro)*u+dFdy(micro)*v)+NORMAL*.000001);
	earth=mix(earth,vec3(.47,.399,.27),shore*.42);
	vec2 map_position=UV*vec2(168.,96.)-vec2(84.,48.);
	earth=parched_soil(earth,p,impact(drought_zone,map_position),meadow,footprint);
	float loss=max(impact(pests_zone,map_position),impact(locust_zone,map_position));
	earth=mix(earth,vec3(.36,.26,.13),loss*cultivation*blighted_rows(p));
	float slip=impact(landslide_zone,map_position)*smoothstep(.06,.22,slope)*smoothstep(.48,.78,broad);
	earth=mix(earth,loam,slip);
	float rupture=impact(quake_zone,map_position);
	if (rupture>0.) {
		float fault=abs(fract((p.x+.23*p.y+1.8*sin(p.y*.19)+.3*sin(p.y*2.4))/99.+.5)-.5)*99.;
		earth*=1.-.73*rupture*(1.-smoothstep(.12,.42,fault))*close;
	}
	earth*=1.-wet*.29;
	float alpine=smoothstep(4200.,5400.,ground_pos.y+(broad-.5)*400.);
	float pack=max(snow_on_ground(snow,.60*meadow+.40*hollow),alpine);
	pack=max(pack,impact(snowstorm_zone,map_position)*smoothstep(.42,.64,hollow));
	float pool=pooled_water(wet,.65*hollow+.35*meadow,1.-smoothstep(.025,.12,slope))*(1.-pack)*close;
	earth=mix(earth,vec3(.075,.122,.13),pool*.68);
	earth=mix(earth,vec3(.82,.85,.84),pack);
	float wave=sin(p.x*.36+p.y*.51+TIME*1.6+3.*value_noise(p/8.));
	float glint=smoothstep(.75,.99,wave)*close*.035;
	vec3 fresh=mix(vec3(.074,.217,.206),vec3(.158,.294,.24),broad);
	float loess=step(.8,texture(river_names,(UV*(hydro_size-1.)+.5)/hydro_size).r)*smoothstep(.54,.61,UV.x)*waters.g*(1.-waters.b);
	fresh=mix(fresh,mix(vec3(.275,.185,.094),vec3(.397,.296,.173),broad),loess*(.68+.24*wet));
	vec3 sea=mix(vec3(.039,.126,.183),vec3(.091,.239,.25),1.-waters.a);
	float flood=impact(flood_zone,map_position)*smoothstep(.19,.55,max(waters.b,waters.g))*(1.-smoothstep(.08,.2,slope))*waters.r;
	earth=mix(earth,vec3(.20,.19,.105)+glint,flood*.82);
	vec3 surface=mix(earth,mix(sea,fresh,inland)+glint,water);
	surface+=rain_rings(p,rain_rate,TIME,footprint)*max(water,pool)*.18;
	// Palette constants describe linear reflectance. Compatibility lights and
	// writes its colour in sRGB; convert once after blending the materials.
	ALBEDO=OUTPUT_IS_SRGB ? pow(max(surface,vec3(0.)),vec3(.55))*.90 : surface;
	ROUGHNESS=mix(mix(.94-.13*wet,.18,pool),.40,water);
	SPECULAR=mix(mix(.13,.60,pool),.39,water);
}
