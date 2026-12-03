shader_type spatial;
render_mode cull_disabled;

// UV2.x selects the surface. UV2.y marks the tips of grain stalks.
uniform sampler2D soil_scan : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D timber_scan : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D clay_wall : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform int season = 0;
uniform float wet = 0.0;
uniform float snow = 0.0;
varying vec3 point;
varying vec3 face;
varying float local_height;
#include "res://atlas/terrain_detail.gdshaderinc"

void vertex() {
	if (UV2.x > 6.5 && UV2.y > 0.0) {
		float growth = season == 3 ? .15 : (season == 0 ? .53 : 1.);
		VERTEX.y *= growth;
		VERTEX.x += (.07*sin(TIME*1.7 + INSTANCE_CUSTOM.r*6.28 + VERTEX.x) + .025*cos(TIME*3.1)) * UV2.y * growth;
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
	} else if (kind < 5.5) {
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
	} else {
		vec3 green = mix(vec3(.18,.275,.072),vec3(.31,.39,.14),COLOR.g);
		vec3 crop = season == 2 ? vec3(.51,.33,.094) : (season == 3 ? vec3(.32,.26,.15) : green);
		if (kind < 6.5) {
			float furrow = UV.y*1.75;
			float row = .5+.5*cos(furrow*6.283);
			row = mix(.5,row,1.-smoothstep(.2,.85,fwidth(furrow)));
			float cover = season == 3 ? .15 : (season == 0 ? .45 : .85);
			float clod = dot(texture(soil_scan,point.xz*.42).rgb,vec3(.3,.56,.14));
			color = mix(vec3(.18,.123,.060)*(.7+clod),crop,(.18+.78*row)*cover);
		} else {
			color = crop*mix(.65,1.25,UV2.y);
			if (season == 2) color *= mix(.85,1.21,COLOR.r);
		}
	}
	float snow_cover = clamp(snow * smoothstep(.38,.88,face.y),0.,1.);
	ALBEDO = mix(color*(1.-wet*.20),vec3(.76,.81,.82),snow_cover);
	ROUGHNESS = rough-wet*.13;
	SPECULAR = .15;
}
