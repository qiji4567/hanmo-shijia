shader_type spatial;
render_mode cull_disabled;
#include "res://atlas/plant_wind.gdshaderinc"

// UV2.x selects the surface. UV2.y marks the tips of grain stalks.
uniform sampler2D soil_scan : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D timber_scan : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D clay_wall : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform int season = 0;
uniform int crop_stage = 2;
uniform bool has_stubble=false;
uniform sampler2D stubble : filter_nearest, repeat_disable, hint_default_black;
uniform bool rice = false;
uniform float field_water = .35;
uniform float ditch_water = .35;
uniform float wet = 0.0;
uniform float snow = 0.0;
uniform float crop_loss = 0.0;
uniform float leaf_pests = 0.0;
uniform float drought = 0.0;
float eaten_patch(vec2 p) {
	return smoothstep(-.30,.33,sin(p.y*.11+.7*sin(p.x*.13))+.64*cos(p.x*.27+p.y*.02));
}
varying vec3 point;
varying vec3 face;
varying float local_height;
#include "res://atlas/terrain_detail.gdshaderinc"

void vertex() {
	if (UV2.x > 6.5) {
		float growth = crop_stage == 1 ? .23 : (crop_stage == 2 ? .70 : 1.0);
		if (crop_stage == 5) growth = .22;
		if(crop_stage==4 && has_stubble) {
			int stem=int(round(COLOR.a*255.));
			float remaining=texelFetch(stubble,ivec2(stem,INSTANCE_ID),0).r;
			if(remaining>0.) {
				// Keep a rooted stalk at the blade height. Sink the leaves
				// and ear together so that no torn triangles remain in view.
				if(UV2.x<8.5) VERTEX.y=-1.5;
				growth=UV2.x<8.5 ? 1. : remaining;
			}
		}
		vec2 soil_point=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
		growth*=1.-crop_loss*.82*eaten_patch(soil_point);
		VERTEX.y *= growth;
		float weight = max(0., UV2.y) * growth;
		vec2 flow = plant_flow(MODEL_MATRIX,TIME,weight*.66);
		vec2 lean = flow * (.20+.045*sin(TIME*4.3+INSTANCE_CUSTOM.r*6.28)) * weight * (1.-snow*.52);
		VERTEX.xz += lean * weight;
		VERTEX.y -= .49 * dot(lean,lean) * weight;
	}
	local_height = VERTEX.y;
	point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float kind = UV2.x;
	vec2 plane = abs(face.y) > .65 ? point.xz : (abs(face.x) > abs(face.z) ? point.zy : point.xy);
	vec3 color = COLOR.rgb;
	float rough = .94;
	if (kind < -.5) {
		vec3 dirt = texture(soil_scan,point.xz*.37).rgb;
		float scratch = dot(dirt,vec3(.3,.56,.14));
		vec2 seed = floor(point.xz*16.);
		float grit = fract(sin(dot(seed,vec2(31.05,17.81)))*4123.);
		float cover = clamp(.56*grit+.44*texture(soil_scan,point.xz*.69).r,.025,.99);
		if (UV2.y < cover) discard;
		color *= .62+.88*scratch;
	} else if (kind < 1.5) { // Soil, wheel tracks and packed-earth walls.
		vec3 dirt = texture(soil_scan, plane*.32).rgb;
		color *= .62 + .88*dot(dirt,vec3(.30,.56,.14));
		if (kind > .5) {
			color=mix(color,texture(clay_wall,plane*.54).rgb,.67);
			float stain = texture(soil_scan,plane*vec2(.34,.82)).r;
			color *= mix(.60,.88,smoothstep(.15,.85,local_height+stain*.42))*(.86+.22*stain+.028*cos(plane.y*29.));
		}
	} else if (kind < 2.5) {
		vec2 grain = abs(face.y) > .65 ? plane : plane.yx;
		color *= .74 + .68*dot(texture(timber_scan, grain*.62).rgb,vec3(.30,.56,.14));
	} else if (kind < 4.5) {
		vec2 course = UV/(kind < 3.5 ? vec2(.20,.34) : vec2(.075,.51));
		float fade = 1.-smoothstep(.2,1.,max(fwidth(course.x),fwidth(course.y)));
		float ribs = cos(course.x*6.283);
		float seam = 1.-smoothstep(.015,.11,fract(course.y + .18*cos(course.x*3.14)));
		float grain = texture(timber_scan,UV*vec2(.42,.22)).r;
		float aging = texture(soil_scan,UV*vec2(.67,.29)).g;
		color *= .80+.43*aging;
		color *= (kind < 3.5 ? .82+.13*grain : .65+.26*grain)*(1.+fade*(.14*ribs-.18*seam));
		rough = kind < 3.5 ? .71 : .98;
	} else if (kind < 5.2) {
		vec2 course = plane * vec2(2.0, 3.3);
		float row = floor(course.y);
		course.x += row * .5;
		vec2 stone = fract(course);
		float edges = min(min(stone.x, 1.0-stone.x), min(stone.y, 1.0-stone.y));
		float mortar = 1.0-smoothstep(.027, .072, edges);
		float resolved = 1.0-smoothstep(.12, .75, max(fwidth(course.x), fwidth(course.y)));
		float stain = texture(soil_scan, plane*2.3).r;
		float grains = texture(soil_scan, plane*11.0).r;
		float pores = texture(soil_scan, plane*28.0).g;
		float footprint=max(length(dFdx(VERTEX)),length(dFdy(VERTEX)));
		vec3 relative=(INV_VIEW_MATRIX*vec4(VERTEX,0.)).xyz;
		vec3 eye=INV_VIEW_MATRIX[3].xyz;
		vec3 precise=relative+mod(eye,8.);
		vec2 surface = abs(face.y) > .65 ? precise.xz : (abs(face.x) > abs(face.z) ? precise.zy : precise.xy);
		float chips=terrain_granules(surface,footprint);
		color *= (.61 + .29*stain + .26*grains + .11*pores + .17*chips)*(1.0 - .34*mortar*resolved);
		float relief = .00022*grains + .000062*pores + .00031*chips - .0017*mortar*resolved;
		NORMAL = terrain_bump(NORMAL,VERTEX,relief);
		rough = .82;
	} else if (kind > 5.2 && kind < 5.8) {
		float ripple = .5+.5*sin(point.x*3.+point.z*7.+TIME);
		color = mix(vec3(.15,.09,.043),vec3(.16,.25,.235)+ripple*.035,ditch_water);
		rough = mix(.95,.19,ditch_water);
	} else if (kind > 5.8) {
		vec3 green = mix(vec3(.074,.23,.035),vec3(.19,.37,.07),COLOR.g);
		vec3 crop = crop_stage == 4 ? vec3(.47,.38,.094) : (crop_stage == 5 ? vec3(.32,.23,.096) : green);
		if (kind > 7.5 && kind < 8.5) crop = crop_stage == 4 ? vec3(.70,.51,.16) : vec3(.38,.46,.12);
		if (crop_stage==2 && season==3) crop=mix(crop,vec3(.32,.26,.15),.55);
		float stripped=eaten_patch(point.xz)*crop_loss;
		crop=mix(crop,vec3(.43,.34,.12),max(stripped,drought*.78));
		if (kind < 6.5) {
			vec3 loam=texture(soil_scan,point.xz*.63).rgb;
			float scatter=dot(texture(soil_scan,point.xz*1.81).rgb,vec3(.30,.56,.14));
			float furrow = UV.y*1.75+.20*(loam.g-.5)+.09*sin(point.x*.92);
			float row = .5+.5*cos(furrow*6.283);
			row = mix(.5,row,1.-smoothstep(.2,.85,fwidth(furrow)));
			float cover = (crop_stage >= 2 && crop_stage <= 4) ? .64 : (crop_stage == 1 ? .14 : .04);
			float clod = dot(texture(soil_scan,point.xz*.42).rgb,vec3(.3,.56,.14));
			float pool = smoothstep(.30,.77,field_water) * (rice ? .90 : .35) * (1.-row*.36);
			float ripple = .5+.5*sin(point.z*8.+point.x*.8+sin(point.x*2.+TIME*.6)*.6+TIME*.9);
			vec3 dirt=vec3(.239,.147,.071)*(.43+.65*clod+.72*scatter)*(.75+.28*row);
			dirt*=mix(vec3(1.),loam*1.89,.48);
			color = mix(dirt,vec3(.19,.29,.275)+ripple*.047,pool);
			rough = mix(.95,.24,pool);
			float litter=clamp(.39*row+.55*scatter+.33*(loam.r-.42),0.,1.);
			color=mix(color,crop*.68,litter*cover*.59*(1.-stripped*.8));
		} else {
			if (crop_stage == 0 || (crop_stage == 5 && kind < 8.5)) discard;
			if (kind > 7.5 && kind < 8.5 && crop_stage < 3) discard;
			if (leaf_pests > 0. && UV2.y > .15) {
				vec2 leaf_cell=vec2((point.x+.43*point.z)*29.,point.y*41.);
				vec2 rim=fract(leaf_cell)-.5;
				float cluster=fract(sin(dot(floor(leaf_cell),vec2(11.79,59.81)))*2853.);
				float bite=1.-smoothstep(.12,.28,length(rim));
				float detail=1.-smoothstep(.14,.6,max(fwidth(leaf_cell.x),fwidth(leaf_cell.y)));
				if (cluster<stripped*leaf_pests*.55 && bite*detail>.55) discard;
				crop=mix(crop,vec3(.36,.22,.07),bite*detail*stripped*leaf_pests*.65);
			}
			color = crop*mix(.65,1.25,UV2.y);
			if (crop_stage == 4) {
				color *= mix(.66,1.17,COLOR.r);
				if(kind>7.5 && kind<8.5) {
					float husk=sin(local_height*484.+UV.x*99.+UV.y*136.);
					float detail=1.-smoothstep(.002,.010,fwidth(local_height));
					color*=.94+.13*husk*detail;
				}
			}
		}
	}
	float snow_cover = clamp(snow * smoothstep(.38,.88,face.y),0.,1.);
	ALBEDO = mix(color*(1.-wet*.20),vec3(.76,.81,.82),snow_cover);
	ROUGHNESS = rough-wet*.13;
	SPECULAR = .15;
}
