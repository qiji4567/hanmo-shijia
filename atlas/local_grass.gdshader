shader_type spatial;
render_mode cull_disabled;
#include "res://atlas/blade_droplets.gdshaderinc"
#include "res://atlas/plant_wind.gdshaderinc"
#define DISTRICT_FOOTSTEPS
#include "res://atlas/meadow_bend.gdshaderinc"
uniform float blade_water;
uniform float snow=0.;
uniform float damp=0.;
uniform float dormancy=0.;
varying vec3 stem;
// Shortest rotation between the old and new stalk axes. The upper
// assembly keeps its width when the flower folds nearly to the ground.
vec3 turn_bloom(vec3 p,vec3 axis,float inv){
	return p+cross(axis,p)+cross(axis,cross(axis,p))*inv;
}
void vertex(){
	stem=VERTEX;
	bool reed=CUSTOM0.w<-.5 && CUSTOM0.y>.005;
	bool sedge=abs(INSTANCE_CUSTOM.b-.23)<.008;
	bool midrib=CUSTOM0.w>=4.;
	// Resolve the attachment first. In particular a petal follows its
	// disc and not its own rest height. Sample the pressure textures only
	// once, including the two ends of the upper reed segment (> 0.32 m).
	bool joint=!midrib && CUSTOM0.w>1.5;
	bool attached=reed || (CUSTOM0.y>.005 && (UV.y<-.5 || (UV.y>=2. && UV.y<=4.)));
	vec3 pivot=(joint || attached || midrib) ? CUSTOM0.xyz : stem;
	float h=max(pivot.y,0.);
	vec4 marks=vec4(0.,0.,.5,.5);
	vec3 gust=vec3(0.);
	if(!midrib || CUSTOM0.w>4.00001){
		marks=meadow_load(MODEL_MATRIX,UV2,midrib ? .42*UV.y : h);
		gust=bend_grass(MODEL_MATRIX,pivot,TIME,snow);
	}
	if(!midrib){
		vec3 delta=meadow_offset(MODEL_MATRIX,h,marks,gust,snow);
		if(joint || !attached){
			if(CUSTOM0.w>2.5){
				float distance_m=length((MODELVIEW_MATRIX*vec4(pivot,1.)).xyz);
				VERTEX=mix(pivot,stem,smoothstep(8.,14.,distance_m));
			}
			VERTEX+=delta;
		}else{
			vec3 root=vec3(UV2.x,reed ? 0. : -.002,UV2.y);
			vec3 tip=pivot;
			vec3 moved=tip+delta;
			if(reed && CUSTOM0.w<-1.5){
				float t=-CUSTOM0.w-2.;
				vec3 crown=tip+vec3(.025,.21,.015);
				vec3 wind=bend_grass(MODEL_MATRIX,crown,TIME,snow);
				vec3 top=crown+meadow_offset(MODEL_MATRIX,crown.y,marks,wind,snow);
				tip=mix(tip,crown,t);
				moved=mix(moved,top,t);
			}
			vec3 a=normalize(tip-root);
			vec3 b=normalize(moved-root);
			vec3 axis=cross(a,b);
			float inv=1./max(.001,1.+dot(a,b));
			vec3 offset=stem-tip;
			if(!reed && UV.y>2. && UV.y<=3. && dot(offset,offset)>.000001){
				// Cup each free petal about its own base, before rotating
				// the whole flower. The disc and calyx stay on the socket.
				float t=UV.y-2.;
				vec3 radial=normalize(offset);
				vec3 hinge=normalize(cross(radial,a));
				vec2 flow=plant_wind/max(.1,length(plant_wind));
				vec2 world=normalize((mat3(MODEL_MATRIX)*radial).xz);
				float phase=dot(UV2,vec2(23.,36.))+MODEL_MATRIX[3].z;
				float lead=dot(world,flow);
				float eddy=dot(world,vec2(2.1,1.3));
				float flutter=sin(TIME*6.4+phase+eddy-1.5*t);
				float lift=min(1.,length(plant_wind)*.17)*(.21*lead+.14*flutter);
				float pressed=smoothstep(.03,.86,marks.r);
				float spring=smoothstep(.008,.12,marks.r)*(1.-smoothstep(.12,.41,marks.r));
				float flex=(1.-snow*.81)*(1.-.42*damp);
				float angle=(lift*(1.-pressed)+.32*pressed-.17*spring)*t*t*flex;
				vec3 roll=hinge*sin(angle);
				float r=1./(1.+cos(angle));
				offset=turn_bloom(offset,roll,r);
				NORMAL=turn_bloom(NORMAL,roll,r);
			}
			VERTEX=moved+turn_bloom(offset,axis,inv);
			NORMAL=turn_bloom(NORMAL,axis,inv);
		}
	}
	// The free end flutters while the base follows the gust. Petals
	// all share the stalk translation, then flex away from the disc.
	float free_tip=smoothstep(.55,1.,UV.y)*(1.-step(1.5,UV.y));
	float phase=dot(UV2,vec2(33.,19.))+MODEL_MATRIX[3].z;
	float ripple=sin(TIME*6.4+phase+stem.x*14.-free_tip*1.37);
	ripple+=.35*sin(TIME*9.1+phase*2.3+stem.z*8.-free_tip*.76);
	float flex=min(1.,length(plant_wind)*.14)*(1.-.75*snow);
	vec2 lateral=vec2(-plant_wind.y,plant_wind.x)/max(length(plant_wind),.1);
	vec2 across=vec2(dot(lateral,normalize(MODEL_MATRIX[0].xz)),dot(lateral,normalize(MODEL_MATRIX[2].xz)));
	float curl=flex*ripple*free_tip;
	float lever=reed ? length(stem-CUSTOM0.xyz) : max(stem.y,0.);
	VERTEX.xz+=across*curl*lever*.072;
	VERTEX.y-=abs(curl)*lever*.018;
	NORMAL.xz-=across*curl*.23;
	// The seed sprays lag the stalk, then oscillate at their loose ends.
	float plume=smoothstep(4.,5.,UV.y);
	float tremor=sin(phase+TIME*5.7-stem.y*5.)+.38*sin(TIME*9.1+phase);
	VERTEX.xz+=across*plume*flex*tremor*.027;
	VERTEX.y-=plume*flex*(.007+.006*tremor);
	NORMAL.xz-=across*plume*flex*tremor*.34;
	if(midrib){
		vec3 root=vec3(UV2.x,sedge ? -.008 : 0.,UV2.y);
		float arc=CUSTOM0.w-4.;
		mat3 axes=mat3(MODEL_MATRIX);
		vec2 slope=sedge ? (INSTANCE_CUSTOM.rg-.5)*2. : vec2(0.);
		float sy=length(axes[1]);
		float sx=length(axes[0]);
		vec3 anchor=root+vec3(0.,dot(slope,(axes*root).xz)/sy,0.);
		if(arc<.00001){
			VERTEX=anchor+stem-root;
		}else{
			// Move the midrib and rotate the two margins together. A folded
			// blade straightens towards its arc length even against its lean.
			vec3 mid=CUSTOM0.xyz;
			vec3 rest=axes*(mid-root);
			float reach=length(rest);
			// When a low camera brushes through the tips, part only the
			// nearest foliage. Never stamp the grazing or footprint field.
			vec3 gap=MODEL_MATRIX[3].xyz+axes*anchor-CAMERA_POSITION_WORLD;
			gap.y+=sedge ? .48 : .26;
			float brush=1.-smoothstep(.36,1.12,length(gap));
			if(brush>0.){
				float bias=smoothstep(-.17,.17,brush-marks.r)*smoothstep(0.,.16,brush);
				marks.ba=mix(marks.ba,.5+.5*gap.xz/max(.12,length(gap.xz)),bias);
				marks.r=max(marks.r,brush);
			}
			float height=(1.-.64*marks.g)*(.59+.41*browse);
			gust+=VERTEX-stem;
			vec3 swung=rest+axes*gust*(1.-marks.r);
			if(marks.r>.001){
				vec2 push=marks.ba*2.-1.;
				float drive=smoothstep(.01,.24,length(push));
				push/=max(.01,length(push));
				vec2 dir=normalize(push+.38*rest.xz/reach+vec2(.0001));
				vec3 target=normalize(vec3(dir.x,dot(slope,dir)+.075+.22*(1.-UV.y),dir.y));
				float load=smoothstep(0.,.93,marks.r)*drive;
				float spring=smoothstep(0.,.075,marks.r)*(1.-smoothstep(.075,.19,marks.r));
				swung.xz-=push*reach*.105*spring*drive*UV.y*(1.-snow);
				swung=mix(swung,target*reach,load*(.77+.23*smoothstep(.05,.5,UV.y)));
				// Meadow instances vary their height independently. Use the
				// stretched chord to estimate their local arc scale.
				float metres=sedge ? sx : reach/max(.00001,length(mid-root));
				reach=mix(reach,arc*metres,load);
			}
			swung.y=max(swung.y,dot(slope,swung.xz)+.025*reach);
			vec3 from=normalize(rest);
			vec3 to=normalize(swung);
			vec3 axis=cross(from,to);
			float inv=1./max(.001,1.+dot(from,to));
			// Roll both margins about the moved rib with the same angle.
			// Wet tips and blades pinned by a hoof have little free twist.
			vec3 edge=turn_bloom(axes*(stem-mid),axis,inv);
			float loose=smoothstep(.13,.94,UV.y)*(1.-marks.r)*(1.-.68*damp);
			float phase_lag=phase-UV.y*1.81;
			float roll=flex*loose*(.48*sin(phase_lag+TIME*4.53)+.19*sin(.67*phase_lag+TIME*7.8));
			vec3 twist_axis=to*sin(roll);
			float twist_inv=1./(1.+cos(roll));
			edge=turn_bloom(edge,twist_axis,twist_inv);
			mat3 local=transpose(axes);
			vec3 scale2=vec3(sx*sx,sy*sy,sx*sx);
			VERTEX=anchor+local*(to*reach*height+edge)/scale2;
			vec3 blade_normal=turn_bloom(axes*(NORMAL/scale2),axis,inv);
			NORMAL=normalize(local*turn_bloom(blade_normal,twist_axis,twist_inv));
		}
	}
	VERTEX=meadow_edge(VERTEX,INSTANCE_CUSTOM,MODEL_MATRIX[3].xyz,CAMERA_POSITION_WORLD);
	NORMAL=normalize(NORMAL+vec3(0.,.69,0.));
}
void fragment(){
	float beads=blade_beads(stem,blade_water,max(length(dFdx(stem)),length(dFdy(stem))))*(1.-snow);
	float luma=dot(COLOR.rgb,vec3(.21,.72,.07));
	vec3 blade=mix(COLOR.rgb,vec3(1.22,1.02,.70)*luma,dormancy)*.70;
	float distance_fade=1.-smoothstep(.001,.009,max(length(dFdx(stem)),length(dFdy(stem))));
	float edge=abs(UV.x);
	float vein=1.-smoothstep(.025,.17,edge);
	float rim=smoothstep(.76,.99,edge);
	float streaks=sin(21.*UV.x+UV.y*2.8)*.036+sin(41.*UV.x-1.2*UV.y)*.027;
	if(UV.y>.01 && UV.y<1.5){
		float fresh=smoothstep(.09,.73,UV.y);
		blade*=mix(vec3(.68,.73,.67),vec3(1.08,1.05,.96),fresh);
		blade*=1.+distance_fade*(vein*.26+rim*.15+streaks-.082*UV.x);
	}else if(UV.y>=2. && UV.y<=3.){
		float t=UV.y-2.;
		float branch=sin(19.*UV.x+1.8*t+2.*sin(6.*UV.x))*sin(3.14*t);
		blade*=.69+.34*smoothstep(.05,.86,t);
		blade*=1.+distance_fade*(.098*vein+.072*rim+.095*branch+streaks);
		blade*=mix(vec3(1.,.73,.48),vec3(1.),smoothstep(.04,.54,t));
	}else if(UV.y>1.5){
		blade*=1.22+distance_fade*(vein*.12+streaks);
	}
	blade=mix(mix(blade,vec3(.63,.67,.65),snow*.72),vec3(.54,.65,.64),beads*.65);
	blade*=1.-.12*damp;
	ALBEDO=OUTPUT_IS_SRGB ? blade : pow(blade,vec3(2.2));
	EMISSION=ALBEDO*.035;
	BACKLIGHT=ALBEDO*vec3(.28,.40,.16)*(1.-snow*.65);
	ROUGHNESS=mix(mix(.94,.48,damp),.12,beads);
	SPECULAR=mix(mix(.10,.32,damp),.76,beads);
}

void light(){
	float incidence=dot(NORMAL,LIGHT);
	vec3 transmission=vec3(.18+.53*abs(incidence))+BACKLIGHT*max(0.,-incidence);
	DIFFUSE_LIGHT+=LIGHT_COLOR*ATTENUATION*transmission/PI;
	if(ROUGHNESS<.95){
		float shine=pow(max(0.,dot(NORMAL,normalize(LIGHT+VIEW))),26.);
		SPECULAR_LIGHT+=LIGHT_COLOR*ATTENUATION*shine*(.95-ROUGHNESS)*.2;
	}
}

