shader_type spatial;
uniform int crop_stage=2;
uniform bool rice=false;
uniform float field_water=.35;
render_mode cull_disabled;

uniform vec2 lake_wind;
uniform sampler2D biome : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D hydro : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D river_names : repeat_disable, filter_nearest;
uniform sampler2D world_biome : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grass_scan : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D soil_scan : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D soil_height_scan : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D loam_scan : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
#include "res://atlas/water_optics.gdshaderinc"
#include "res://atlas/earth_curvature.gdshaderinc"
#include "res://atlas/terrain_lod.gdshaderinc"
#include "res://atlas/terrain_detail.gdshaderinc"
#include "res://atlas/terrain_relief.gdshaderinc"
uniform vec2 detail_origin;
uniform vec2 global_origin;
uniform vec2 stream_origin;
uniform int season;
uniform float wet;
#include "res://atlas/ground_weather.gdshaderinc"
#include "res://atlas/near_turf.gdshaderinc"
#include "res://atlas/hazard_ground.gdshaderinc"
uniform float snow;
uniform float rain_rate;
varying vec3 ground_pos;
varying vec4 cover;
varying vec3 terrain_normal;

void vertex(){
	morph_terrain(VERTEX, UV2);
	ground_pos=VERTEX;
	cover=COLOR;
	terrain_normal=NORMAL;
	curve_surface(VERTEX,NORMAL);
}

float hash2(vec2 p){
	return terrain_grain_hash(p);
}
float value_noise(vec2 p){
	return terrain_noise(p);
}

vec4 cubic_weights(float t){
	float inv=1.-t;
	return vec4(inv*inv*inv,4.+t*t*(3.*t-6.),4.+inv*inv*(3.*inv-6.),t*t*t)/6.;
}

vec4 smooth_water_mask(vec2 coord,vec2 size){
	vec2 cell=floor(coord),f=fract(coord);
	vec4 wx=cubic_weights(f.x),wy=cubic_weights(f.y);
	vec2 left=vec2(wx.x+wx.y,wy.x+wy.y);
	vec2 right=1.-left;
	vec2 low=(cell-.5+vec2(wx.y,wy.y)/left)/size;
	vec2 high=(cell+1.5+vec2(wx.w,wy.w)/right)/size;
	vec4 north=mix(textureLod(hydro,low,0.),textureLod(hydro,vec2(high.x,low.y),0.),right.x);
	vec4 south=mix(textureLod(hydro,vec2(low.x,high.y),0.),textureLod(hydro,high,0.),right.x);
	vec4 mask=mix(north,south,right.y);
	mask.gb=clamp(mask.gb*1.19,vec2(0.),vec2(1.));
	return mask;
}

void fragment(){
	vec2 p=ground_pos.xz+detail_origin;
	vec2 world_xz=ground_pos.xz+global_origin;
	vec2 eye_offset=(INV_VIEW_MATRIX*vec4(VERTEX,0.)).xz;
	vec2 eye_ground=INV_VIEW_MATRIX[3].xz;
	float footprint=max(length(dFdx(eye_offset)),length(dFdy(eye_offset)));
	float close=1.-smoothstep(.55,9.,footprint);
	vec3 satellite=texture(biome,UV).rgb;
	vec2 hydro_size=vec2(textureSize(hydro,0));
	vec2 hydro_coord=UV*(hydro_size-1.);
	vec4 waters=texture(hydro,(hydro_coord+.5)/hydro_size);
	float map_view=smoothstep(190.,850.,footprint);
	if(map_view>.001){
		waters=mix(waters,smooth_water_mask(hydro_coord,hydro_size),map_view);
	}
	vec2 lonlat=vec2(73.+60.*UV.x,54.-40.*UV.y);
	vec2 geo_uv=vec2((lonlat.x+180.)/360.,clamp((90.-lonlat.y)/180.,.0005,.9995));
	vec2 region_edge=min(UV,1.-UV);
	float exterior=1.-smoothstep(0.,.014,min(region_edge.x,region_edge.y));
	float imagery=max(exterior,smoothstep(28.,275.,footprint));
	if(imagery>.001){
		vec3 global_surface=texture(world_biome,geo_uv).rgb;
		satellite=mix(satellite,global_surface,imagery);
	}
	if(exterior>.001){
		waters=mix(waters,vec4(1.-cover.a,0.,0.,.69),exterior);
	}
	// Narrow local waterways keep the same surveyed bank in geometry, shading
	// and traversal even when their width is finer than the geographic raster.
	vec2 channel=ground_pos.xz-stream_origin;
	float stream=0.;
	float channel_shore=0.;
	if(abs(channel.y)<2300. && channel.x>-1100. && channel.x<3500.){
		float spine=clamp(channel.x,-260.,2620.);
		float bend=clamp((channel.x-480.)*.62,0.,1350.);
		float apron_width=mix(1550.,780.,smoothstep(350.,2620.,channel.x));
		float apron=1.-smoothstep(.73,1.16,length(vec2((channel.x-spine)/680.,(channel.y-bend)/apron_width)));
		waters=mix(waters,vec4(1.,0.,0.,0.),apron);
		float width=7.*(1.-smoothstep(1110.,1770.,abs(channel.y)));
		float axis=14.*sin(channel.y/158.)+4.*sin(channel.y/49.);
		float bank_distance=abs(channel.x-axis)-width;
		float reach=1.-smoothstep(1640.,1770.,abs(channel.y));
		stream=(1.-smoothstep(-.55,.55,bank_distance))*reach;
		channel_shore=(1.-smoothstep(.3,5.,abs(bank_distance)))*reach;
	}
	float river=smoothstep(.57,.91,waters.g);
	float basin_water=smoothstep(.39,.51,max(1.-waters.r,waters.b));
	// The geographic river centerlines were painted several cells wide. At
	// aerial scale their channel occupies a fraction of that raster stroke.
	float aerial_river=smoothstep(23.,190.,footprint);
	float river_core=river;
	if(aerial_river>.001 && river>.001){
		vec2 h=(hydro_coord+.5)/hydro_size;
		vec2 step=1.13/hydro_size;
		float across=min(textureLod(hydro,h-vec2(step.x,0.),0.).g,textureLod(hydro,h+vec2(step.x,0.),0.).g);
		float along=min(textureLod(hydro,h-vec2(0.,step.y),0.).g,textureLod(hydro,h+vec2(0.,step.y),0.).g);
		river_core=river*(.075+.17*smoothstep(.55,.95,min(across,along)));
	}
	float river_coverage=mix(river,river_core,aerial_river);
	float water=max(stream,max(basin_water,river_coverage));
	float shore=max(1.-smoothstep(.10,.43,abs(max(1.-waters.r,max(waters.b,river*(1.-aerial_river)))-.43)),channel_shore);
	float inland=max(max(waters.b,river),stream);
	float green=cover.r;
	float dry=cover.g;
	float rock=cover.b;
	float grass_belt=smoothstep(38.,43.,lonlat.y)*smoothstep(98.,108.,lonlat.x)*(1.-smoothstep(120.,125.,lonlat.x));
	float steppe_cover=grass_belt*(1.-smoothstep(.36,.64,dry))*(1.-rock);
	float broad=mix(.5,value_noise(world_xz/640.),.65*(1.-smoothstep(140.,460.,footprint)))
		+(value_noise(world_xz/193.)-.5)*.35*(1.-smoothstep(45.,130.,footprint));
	float meadow=mix(.5,value_noise(world_xz/38.),1.-smoothstep(9.,25.,footprint));
	vec3 pasture=mix(vec3(.135,.159,.112),vec3(.270,.262,.186),broad);
	vec3 grove=mix(vec3(.063,.097,.077),vec3(.137,.164,.118),broad);
	if (season==1) {pasture*=vec3(.83,.98,.87); grove*=vec3(.80,.95,.85);}
	if (season==2) {pasture*=vec3(1.45,.99,.64); grove*=vec3(1.48,1.02,.68);}
	if (season==3) {pasture*=vec3(1.24,1.02,.90); grove*=vec3(1.24,1.04,.92);}
	float forest=smoothstep(.43,.70,green);
	vec3 earth=mix(pasture,grove,forest);
	earth=mix(earth,vec3(.33,.244,.145)*(.8+.4*broad),dry);
	earth=mix(earth,vec3(.246,.235,.206)*(.77+.48*broad),rock);
	earth=mix(earth,satellite*.90+vec3(.026,.032,.017),.18+.74*smoothstep(105.,680.,footprint));
	// Adjacent field groups change row direction along gentle swales.
	vec2 km=world_xz*.001;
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
	earth=mix(earth,mosaic,regional*rolling*.51*(1.-smoothstep(105.,480.,footprint)));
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
	vec3 loam=vec3(.24,.18,.12);
	float hollow=meadow;
	float bare=1.;
	if(close>.001 && water<.999){
		// Warp soil scans so stones and bare loam do not form a square grid.
		mat2 spin=mat2(vec2(.76,.65),vec2(-.65,.76));
		vec2 rotated=spin*p;
		// Reduce the map origin before adding the small camera-space part.
		// Otherwise adjacent pixels share one UV then jump several mm, and
		// differentiating the height scan leaves dark dashes in the turf.
		vec2 nearby=eye_ground+eye_offset;
		vec2 spun=spin*nearby;
		vec2 origin=spin*detail_origin;
		float clump=value_noise(rotated*.23)+.31*value_noise(p*.83);
		float tufts=smoothstep(.37,.87,clump);
		hollow=smoothstep(.46,.75,.58*value_noise(rotated*.07)+.42*value_noise(p*.16));
		float luma=dot(texture(grass_scan,spun/9.1+fract(origin/9.1)+river_bend).rgb,vec3(.31,.53,.16))*.56
			+dot(texture(grass_scan,nearby/3.8+fract(detail_origin/3.8)).rgb,vec3(.31,.53,.16))*.44;
		vec3 grit=texture(soil_scan,nearby/4.15+fract(detail_origin/4.15)+river_bend).rgb;
		vec3 dark_soil=texture(loam_scan,spun/6.3+fract(origin/6.3)).rgb;
		bare=clamp((.22+.74*hollow+.28*meadow)*(1.-tufts*.82)+shore*.57+dry*.72+rock*.39,0.,1.);
		vec3 dirt=mix(grit,dark_soil,clamp(hollow*.6+wet*.44,0.,1.));
		float soil_light=dot(dirt,vec3(.31,.54,.15));
		loam=mix(vec3(.088,.073,.059),vec3(.345,.264,.177),clamp(soil_light*1.55,0.,1.));
		vec3 herbage=earth*(.58+1.16*luma)*(.87+.26*tufts);
		herbage=mix(herbage,vec3(.228,.194,.133)*(.7+luma),smoothstep(.47,.83,meadow)*.67);
		// Keep the individual grass blades tied to the ground colour at eye level.
		vec3 bed=texture(grass_scan,spun*.73+fract(origin*.73)+river_bend).rgb;
		vec3 undergrowth=mix(vec3(.089,.123,.039),vec3(.216,.241,.084),tufts);
		undergrowth*=.57+.91*bed+.34*luma;
		if(season==2) undergrowth*=vec3(1.39,.92,.68);
		if(season==3) undergrowth*=vec3(1.11,.91,.76);
		herbage=mix(herbage,undergrowth,.71*(1.-dry)*(1.-rock)*(1.-shore));
		earth=mix(earth,mix(herbage,loam,bare),close);
		float fine=1.-smoothstep(.008,.13,footprint);
		float detail_bump=0.;
		if(fine>.001){
			// Keep subpixel texture precision in the camera frame at centimetre range.
			float grains=texture(soil_height_scan,(eye_offset+mod(eye_ground,.43))/.43).r;
			float sandy=texture(soil_height_scan,(eye_offset+mod(eye_ground,.079))/.079).r;
			float leaf_litter=texture(grass_scan,(eye_offset+mod(eye_ground,.29))/.29).g;
			float fleck=mix(leaf_litter,mix(grains,sandy,dry),bare);
			vec2 precise=eye_offset+mod(eye_ground,8.);
			float pebbles=smoothstep(.52,.70,value_noise(precise/.075))*rock;
			float micro_gravel=terrain_granules(precise,footprint)*mix(.64,1.,bare);
			float sand=mineral_grain(precise,footprint)*bare;
			earth*=1.+(fleck-.46)*fine*.32;
			earth=mix(earth,vec3(.25,.239,.218),pebbles*fine*.29);
			earth*=1.+micro_gravel*.33+vec3(.24,.29,.35)*sand;
			detail_bump=(fleck*.002+pebbles*.004)*fine+micro_gravel*.00063+sand*.00013;
		}
		float broad_bump=smoothstep(.00025,.003,footprint)*(luma*.038+soil_light*.017+tufts*.038);
		NORMAL=terrain_bump(NORMAL,VERTEX,(broad_bump*close+detail_bump)*(1.-water));
	}
	earth=mix(earth,vec3(.47,.399,.27),shore*.42);
	vec2 map_position=UV*vec2(168.,96.)-vec2(84.,48.);
	earth=parched_soil(earth,eye_offset+mod(eye_ground,64.)+mod(detail_origin,64.),impact(drought_zone,map_position),meadow,footprint);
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
	float altitude_ice=smoothstep(5150.,6600.,ground_pos.y+(broad-.5)*290.);
	float low_channel=min(satellite.r,min(satellite.g,satellite.b));
	float high_channel=max(satellite.r,max(satellite.g,satellite.b));
	float image_ice=smoothstep(.31,.68,low_channel)*(1.-smoothstep(.085,.23,high_channel-low_channel));
	float aerial_ice=smoothstep(20.,160.,footprint);
	float alpine=mix(altitude_ice,max(image_ice,.36*altitude_ice),aerial_ice);
	vec2 mesh_slope=terrain_normal.xz/max(.28,terrain_normal.y);
	vec2 grade=hillshade_slope(mesh_slope,geo_uv,world_xz,max(rock,smoothstep(.04,.23,length(mesh_slope))),footprint);
	NORMAL=aerial_land_normal(NORMAL,VIEW_MATRIX,grade,ground_pos.xz-tangent_origin,footprint);
	float fallen_snow=aerial_snow_cover(snow,ground_pos.y,footprint);
	fallen_snow*=mix(1.,.70+.30*image_ice,aerial_ice);
	fallen_snow=max(fallen_snow,impact(snowstorm_zone,map_position)*smoothstep(.42,.64,hollow));
	vec3 pack=terrain_snow(eye_offset+mod(eye_ground,256.),footprint,max(fallen_snow,alpine),
		(1.-water)*(1.-.85*smoothstep(.34,1.15,length(grade))));
	float distant_snow=smoothstep(.15,4.,footprint);
	earth=mix(mix(earth,snow_reflectance(pack.z),pack.x),
		coat_and_shade(earth,satellite,grade,pack.x,footprint),distant_snow);
	if(pack.x>.001 && footprint<2.2){
		vec3 snow_normal=normalize((VIEW_MATRIX*vec4(terrain_normal,0.)).xyz);
		NORMAL=normalize(mix(NORMAL,terrain_bump(snow_normal,VERTEX,pack.y),pack.x));
	}
	float pool=pooled_water(wet,.65*hollow+.35*meadow,1.-smoothstep(.025,.12,slope))*(1.-pack.x)*close;
	earth=mix(earth,vec3(.075,.122,.13),pool*.68);
	float flood=impact(flood_zone,map_position)*smoothstep(.19,.55,max(waters.b,waters.g))*(1.-smoothstep(.08,.2,slope))*waters.r;
	earth=mix(earth,vec3(.20,.19,.105),flood*.82);
	near_turf(earth,NORMAL,mat3(VIEW_MATRIX),eye_offset+mod(eye_ground,64.)+mod(detail_origin,64.),footprint,(1.-pack.x)*(1.-pool)*(1.-water)*(1.-flood),1.-bare,soil_scan,grass_scan);
	vec3 surface=earth;
	if(water>.001){
		float drift=value_noise(p*.08)*4.+value_noise(p*.25)*1.7;
		vec3 n=water_normal(p,footprint,drift,mix(1.0,.67,inland),TIME);
		// Short wind waves perturb the shared lake and river reflection near the observer.
		float fine_water=inland*(1.-smoothstep(.016,.084,footprint));
		if(fine_water>.001){
			float speed=length(lake_wind);
			vec2 axis=speed>.05 ? normalize(lake_wind) : vec2(.87,.49);
			vec2 q=vec2(dot(p,axis),dot(p,vec2(-axis.y,axis.x)));
			float t=TIME*(.8+.09*min(10.,speed));
			float a=dot(q,vec2(9.7,1.6))-t*3.7+.72*sin(q.y*6.-t);
			float b=dot(q,vec2(-18.,7.7))+t*4.9+.86*sin(q.x*4.+t);
			float c=dot(q,vec2(42.1,10.9))-t*7.1+.71*sin(q.y*14.+t);
			vec2 gradient=vec2(cos(a)+.49*cos(b)+.33*cos(c),.15*cos(a)-.32*cos(b)+.2*sin(c));
			vec2 ripple=axis*gradient.x+vec2(-axis.y,axis.x)*gradient.y;
			n.xz-=ripple*(.025+.009*min(speed,8.))*fine_water;
			n=normalize(n);
		}
		NORMAL=normalize(mix(NORMAL,(VIEW_MATRIX*vec4(n,0.)).xyz,water));
		vec3 eye=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz);
		vec3 mirror=reflect(-eye,n);
		float fresnel=.034+.89*pow(1.-clamp(dot(n,eye),0.,1.),4.);
		vec3 fresh=mix(vec3(.031,.083,.073),vec3(.077,.122,.086),broad);
		float loess=step(.8,texture(river_names,(UV*(hydro_size-1.)+.5)/hydro_size).r)*smoothstep(.54,.61,UV.x)*waters.g*(1.-waters.b);
		fresh=mix(fresh,mix(vec3(.275,.185,.094),vec3(.397,.296,.173),broad),loess*(.68+.24*wet));
		vec3 sea=mix(vec3(.016,.049,.071),vec3(.027,.090,.106),1.-waters.a);
		fresh=mix(fresh,vec3(.036,.126,.18),.49*fine_water*(1.-loess));
		surface=mix(surface,mix(sea,fresh,inland)*(1.-fresnel),water);
		EMISSION=water*sky_on_water(mirror,fresnel);
		surface=mix(surface,vec3(.52,.67,.69),water*(1.-inland)*storm_foam(p,footprint,TIME)*.68);
	}
	// Palette constants describe linear reflectance. Compatibility lights and
	// writes its colour in sRGB; convert once after blending the materials.
	surface+=rain_rings(p,rain_rate,TIME,footprint)*max(water,pool)*.18;
	ALBEDO=OUTPUT_IS_SRGB ? pow(max(surface,vec3(0.)),vec3(.55))*.90 : surface;
	ROUGHNESS=mix(mix(mix(.94-.13*wet,.18,pool),.90,pack.x),.16+.18*water_rain,water);
	SPECULAR=mix(mix(.13,.60,pool),.36,water);
}
