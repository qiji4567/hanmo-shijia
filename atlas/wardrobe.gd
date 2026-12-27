extends RefCounted

const TOTAL := 100000
const SAVE_PATH := "user://town_wardrobe.cfg"
const CUTS := ["短褐", "圆领袍", "窄袖襦裙", "半臂襦裙", "广袖衫裙", "圆领缺胯袍", "圆领长袍", "齐胸襦裙", "翻领胡服", "交领短襦"]
const DYES := ["靛青","朱砂","黛紫","栀黄","松青","赭石","烟灰","月白","枣红","栗褐"]
const DYE_COLORS := ["#3b5872","#aa4c39","#6d5877","#c69c50","#4d7266","#ac6d4e","#808385","#d4ccb9","#793b49","#715445"]
const WEAVES := ["素织","细条","菱格","折线","散珠","井纹","水波","错斜","麦穗","连环"]
const EDGES := ["玄黑","赤铜","朱红","玉白","青碧","藤紫","靛蓝","草黄","桑褐","银灰"]
const EDGE_COLORS := ["#302d29","#b87544","#bc5044","#e6dbbd","#579383","#8b6c93","#466584","#c6a85b","#80694b","#b0b7ae"]
const BELTS := ["素绦","长绦","双绦","结绦","单囊","双囊","环佩","双环","竹牍","囊佩"]
const OPTIONS := [CUTS,DYES,WEAVES,EDGES,BELTS]
# A cut changes the hem height, hem width, cuff width and sleeve length (metres).
const PROPORTIONS := [
	Vector4(.78,.212,.057,.448), Vector4(.43,.249,.058,.465), Vector4(.17,.297,.049,.450),
	Vector4(.16,.312,.052,.449), Vector4(.125,.346,.117,.490), Vector4(.52,.224,.055,.452),
	Vector4(.25,.271,.076,.476), Vector4(.115,.338,.067,.459), Vector4(.51,.233,.058,.46),
	Vector4(.71,.214,.057,.442)
]
# Internal travelling cut. Encoded wardrobe numbers still use 0..9.
const ROAD_CUT := 10
const ROAD_PROPORTIONS := Vector4(.458,.246,.069,.476)
const ROUND_NECK_CUTS := [1,5,6,ROAD_CUT]
const SKIRT_RISE := {2:1.069,3:1.108,4:1.131,7:1.207}
const SHADER = preload("res://atlas/wardrobe_cloth.gdshader")
static var meshes := {}
static var materials := {}
static var block := BoxMesh.new()
static var bead := SphereMesh.new()
static var trousers: ArrayMesh
static var cloth_materials:Dictionary={}
static var binding_materials:Dictionary={}
static var sleeve_skin:Skin
static var cloth_wind := Vector2(1.6, 0.35)
static var cloth_wet := 0.
# In the compatibility renderer, GL reserves a full instance block for
# every sleeve, cuff, ear and garment. A capital can exceed the hardware
# limit even at the first city gate. Share textures, but keep the animated
# material with its wearer. The signal disconnects when that material dies.
class ClothingWeather:
	signal changed(parameter:StringName, value:Variant)

static var weather_bus := ClothingWeather.new()
static var material_motion := RenderingServer.get_current_rendering_method() == "gl_compatibility"
const ELBOW_Y := -.247
const STITCH_LENGTH := .007

static func decode(number:int) -> PackedInt32Array:
	var n := clampi(number,1,TOTAL)-1
	return PackedInt32Array([n / 1000 % 10, n % 10, n / 10 % 10, n / 100 % 10, n / 10000])

static func encode(parts:PackedInt32Array) -> int:
	return 1+parts[0]*1000+parts[1]+parts[2]*10+parts[3]*100+parts[4]*10000

static func solid(color:Color) -> StandardMaterial3D:
	if not materials.has(color):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = .84
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		materials[color] = mat
	return materials[color]

static func fold_at(a:float,y:float,pleats:int)->float:
	var twist:=.28*sin(3.2*y+a*2.)+.14*cos(7.1*y-a)
	var hanging:=smoothstep(.08,.16,y)*(1.-smoothstep(.38,.98,y))+smoothstep(.03,.22,-y)*.35
	var flutes:=(.023+.033*hanging)*cos(a*pleats+twist)+.012*cos(a*(pleats+4)-twist*.77)
	var tension:=.012*sin(y*37.+2.5*sin(a*2.)+a*3.)*(.55+.45*cos(a-1.7))
	return 1.+flutes+tension

static func cloth_profile(rings:Array,pleats:int,binding:bool=false,sleeve_side:int=0,vent:float=0.,trouser:bool=false) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 64
	var first:Vector3=rings[0]
	var last:Vector3=rings[-1]
	var stitches:=roundf(PI*(first.x+first.z)/STITCH_LENGTH)
	var samples:Array[Vector3]=[]
	for r in range(rings.size()-1):
		var start:Vector3=rings[r]
		var finish:Vector3=rings[r+1]
		var count:=maxi(1,ceili(absf(finish.y-start.y)/.031))
		for step in count: samples.append(start.lerp(finish,float(step)/count))
	samples.append(rings[-1])
	for row in range(samples.size()-1):
		for i in SIDES:
			for corner in [0,1,2,1,3,2]:
				var ring:Vector3 = samples[row + (corner >> 1)]
				var u := float(i+(corner%2))/SIDES
				# Both sides of the UV cut share exactly the same point
				# and weights, including when the cloth is under tension.
				var a := .0 if u==1. else TAU*u
				var fold:=fold_at(a,ring.y,pleats)
				var uv:=Vector2(u,ring.y)
				if binding:
					uv=Vector2(u*stitches,clampf(inverse_lerp(first.y,last.y,ring.y),0.,1.))
				tool.set_uv(uv)
				# UV2 stores the free fraction of the cloth. Keep room for the
				# wrist and shin, including during gusts and a folded elbow.
				var free:=1.-.97*smoothstep(.55,.88,ring.y)
				if trouser:
					free=.025+.115*smoothstep(-.53,-.28,ring.y)
				elif sleeve_side!=0 or (binding and ring.y<0.):
					free=.025+.07*smoothstep(.056,.124,ring.z)
				tool.set_uv2(Vector2(1.,free))
				var center_x:float=0.
				if sleeve_side!=0:
					var bend:=1.-smoothstep(ELBOW_Y-.065,ELBOW_Y+.070,ring.y)
					tool.set_bones(PackedInt32Array([0,1,0,0]))
					tool.set_weights(PackedFloat32Array([1.-bend,bend,0.,0.]))
					center_x=-sleeve_side*(.052*smoothstep(-.132,.044,ring.y)+.013*smoothstep(.018,.052,ring.y))
				var y:=ring.y+vent*exp(-pow(sin(a)/.16,2.))*(1.-smoothstep(first.y,first.y+.19,ring.y))
				if sleeve_side!=0:y-=.0065*smoothstep(.018,.052,ring.y)
				tool.add_vertex(Vector3(center_x+cos(a)*ring.x*fold,y,sin(a)*ring.z*fold))
	tool.generate_normals()
	tool.index()
	return tool.commit()

static func make_trousers() -> ArrayMesh:
	if trousers==null:
		trousers=cloth_profile([Vector3(.05,-.55,.055),Vector3(.064,-.47,.069),Vector3(.078,-.34,.082),
			Vector3(.075,-.32,.087),Vector3(.084,-.30,.093),Vector3(.099,-.21,.105),
			Vector3(.105,.015,.111),Vector3(.094,.09,.10)],7,false,0,0.,true)
	return trousers

# Project the overlapping ribbon edges onto the same rings as the torso.
static func torso_radii(y:float,rings:Array) -> Vector2:
	for j in range(1,rings.size()):
		var lo:Vector3=rings[j-1]
		var hi:Vector3=rings[j]
		if y <= hi.y:
			var t:=clampf(inverse_lerp(lo.y,hi.y,y),0.,1.)
			return Vector2(lerpf(lo.x,hi.x,t),lerpf(lo.z,hi.z,t))
	var end:Vector3=rings[-1]
	return Vector2(end.x,end.z)

static func collar_point(x:float,y:float,rings:Array,pleats:int) -> Vector3:
	var radii:=torso_radii(y,rings)
	var a:float = -acos(clampf(x/radii.x,-.998,.998))
	var fold:=fold_at(a,y,pleats)
	return Vector3(x*fold,y,sin(a)*radii.y*fold-.006)

static func collar(rings:Array,pleats:int,underlap:bool=false,waist:float=1.,wide:bool=false) -> ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tucked:bool in [true,false]:
		var start:=Vector2(.027,1.406) if tucked else Vector2(-.028,1.406)
		var finish:=Vector2(.009,1.267) if tucked else Vector2(.133,waist+.006)
		if wide: finish=Vector2(.005 if tucked else -.006,1.146)
		var stitches:=start.distance_to(finish)/STITCH_LENGTH
		var depth:=(.003 if underlap else .008)-(.0015 if tucked else 0.)
		for i in 30:
			for column in 4:
				for n in [0,1,2,1,3,2]:
					var step:=float(i+(n>>1))/30.
					var p:=start.lerp(finish,step)
					p.x-=.014*sin(PI*step)*signf(finish.x-start.x)
					var width:=(.027 if underlap else .019)*(.76+.24*sin(PI*step))
					if wide:
						p.x+=signf(start.x)*.020*sin(PI*step)
						width+=.055*sin(PI*step)*(.8 if tucked else 1.)
					if tucked: width*=1.-.48*smoothstep(.74,1.,step)
					var across:=float(column+n%2)/4.
					var v:=collar_point(p.x+(across-.5)*width,p.y,rings,pleats)
					st.set_uv(Vector2(step*stitches,across))
					st.add_vertex(v+Vector3.FORWARD*depth)
	st.generate_normals()
	st.index()
	return st.commit()

static func inner_collar(rings:Array,pleats:int)->ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 16:
		for column in 12:
			for k:int in [0,1,2,1,3,2]:
				var u:=(column+k%2)/12.
				var v:=(row+(k>>1))/16.
				var y:=lerpf(1.251,1.404,v)
				var x:=lerpf(-.029,.027,u)*(sin(v*PI)*.28+v)
				st.set_uv(Vector2(u*.24,v*.29))
				st.add_vertex(collar_point(x,y,rings,pleats))
	st.generate_normals()
	st.index()
	return st.commit()

static func fitted_band(rings:Array,pleats:int,bottom:float,top:float,lift:float) -> ArrayMesh:
	var rim:Array[Vector3]=[]
	for i in 5:
		var t:=float(i)/4.
		var height:=lerpf(bottom,top,t)
		var padding:=lift*(1.+.5*sin(PI*t))
		var radii:=torso_radii(height,rings)+Vector2(padding,padding)
		rim.append(Vector3(radii.x,height,radii.y))
	return cloth_profile(rim,pleats,true)

static func shoulder_closure(rings:Array,pleats:int) -> ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 20:
		for k:int in [0,1,2,1,3,2]:
			var t:=(row+(k>>1))/20.
			var across:=float(k%2)
			var x:=lerpf(.030,.154,1.-pow(1.-t,2.))+(across-.5)*.009
			var y:=lerpf(1.396,1.267,pow(t,1.35))
			st.set_uv(Vector2(t*24.,across))
			st.add_vertex(collar_point(x,y,rings,pleats)+Vector3.BACK*.003)
	st.generate_normals()
	st.index()
	return st.commit()

static func jacket_opening(y:float)->float:
	return .338+.127*smoothstep(1.153,1.314,y)-.09*smoothstep(1.31,1.40,y)

static func jacket_at(rings:Array,pleats:int,y:float,angle:float,edge:=.0)->Vector3:
	# Make room above the front overlap. The rest of the over-jacket lies
	# closer to the back and shoulder without exposing the inner shirt.
	var front:=smoothstep(.25,.87,-sin(angle))
	var lift:=.009+.011*front+edge
	var r:=torso_radii(y,rings)*fold_at(angle,y,pleats)+Vector2(lift,lift)
	return Vector3(cos(angle)*r.x,y,sin(angle)*r.y)

static func short_jacket(rings:Array,pleats:int,bottom:float,trim:=false) -> ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Use the actual shoulder and collar heights even near a change of slope.
	var levels=PackedFloat32Array([bottom])
	for ring in rings:
		var end=minf(1.403,ring.y)
		var start=levels[-1]
		if end<=start:continue
		var steps=ceili((end-start)/.016)
		for j in steps:levels.append(lerpf(start,end,(j+1.)/steps))
	for row in levels.size()-1:
		for col in (12 if trim else 80):
			for k:int in [0,1,2,1,3,2]:
				var y=levels[row+(k>>1)]
				var gap=jacket_opening(y)
				var u=(col+k%2)/80.
				var angle=lerpf(-PI*.5+gap,PI*1.5-gap,u)
				var lift=.0
				var uv=Vector2(u,y)
				if trim:
					var side=1. if col<6 else -1.
					var across=(col%6+k%2)/6.
					var width=.015-.004*smoothstep(1.337,1.401,y)
					var a=-PI*.5+side*gap
					var scale_x=torso_radii(y,rings).x+.02
					angle=a+side*width*(across-.21)/scale_x
					lift=.0024+.0016*sin(across*PI)
					uv=Vector2((y-bottom)/STITCH_LENGTH,across)
				st.set_uv(uv)
				st.set_uv2(Vector2(1.,.012))
				st.add_vertex(jacket_at(rings,pleats,y,angle,lift))
	st.generate_normals()
	st.index()
	return st.commit()

static func cut_meshes(cut:int) -> Dictionary:
	if meshes.has(cut): return meshes[cut]
	var s:Vector4 = ROAD_PROPORTIONS if cut==ROAD_CUT else PROPORTIONS[cut]
	var skirt:bool=SKIRT_RISE.has(cut)
	var waist:float=SKIRT_RISE.get(cut,1.001)
	var pleats:=5+cut%3 if not skirt else 9+cut%3
	var round_collar:=cut in ROUND_NECK_CUTS
	var hip_height:=lerpf(s.x,waist,.61)
	var lower_rings:=[Vector3(s.y,s.x,s.y*.65),Vector3(s.y*.99,s.x+.035,s.y*.654),
		Vector3(lerpf(s.y,.194,.59),hip_height,lerpf(s.y*.65,.128,.57)),
		Vector3(.172,waist-.068,.140),Vector3(.155,waist-.017,.135)]
	var torso:=[Vector3(.150,1.001,.123),Vector3(.164,1.079,.133),Vector3(.179,1.179,.135),
		Vector3(.189,1.276,.129),Vector3(.185,1.316,.120),Vector3(.166,1.342,.109),Vector3(.134,1.362,.097),
		Vector3(.091,1.381,.075),Vector3(.056,1.394,.059),Vector3(.051,1.406,.056),Vector3(.048,1.412,.053)]
	if skirt:
		var skirt_top:=torso_radii(waist,torso)+Vector2(.011,.015)
		lower_rings[-2]=Vector3(skirt_top.x+.023,waist-.073,skirt_top.y+.021)
		lower_rings[-1]=Vector3(skirt_top.x+.010,waist-.023,skirt_top.y+.009)
		lower_rings.append(Vector3(skirt_top.x,waist+.008,skirt_top.y))
	else:
		lower_rings.append_array(torso)
	var vent:=.103 if cut==ROAD_CUT else .115 if cut==5 else 0.
	var coat:=cloth_profile(lower_rings,pleats,false,0,vent)
	var edge:=cloth_profile([Vector3(s.y*.972,s.x,s.y*.640),Vector3(s.y*1.016,s.x-.002,s.y*.664),
		Vector3(s.y*1.017,s.x+.004,s.y*.668),Vector3(s.y*1.010,s.x+.014,s.y*.664),
		Vector3(s.y*1.002,s.x+.019,s.y*.660)],pleats,true,0,vent)
	var cuff_end:=-s.w-ELBOW_Y
	var elbow_width:=lerpf(s.z,.067,.65)
	var upper:=[Vector3(elbow_width,ELBOW_Y+.025,elbow_width*.90),Vector3(.071,-.138,.070),
		Vector3(.071,-.080,.071),Vector3(.069,-.038,.070),Vector3(.063,-.004,.065),
		Vector3(.052,.023,.056),Vector3(.028,.038,.036),Vector3(.005,.046,.008)]
	var lower:=[Vector3(s.z,cuff_end+ELBOW_Y,s.z*.88),Vector3(s.z*1.015,cuff_end+ELBOW_Y+.021,s.z*.91),
		Vector3(lerpf(elbow_width,s.z,.63),cuff_end+ELBOW_Y+.052,lerpf(elbow_width,s.z*.91,.63)),
		Vector3(elbow_width*.95,ELBOW_Y-.032,elbow_width*.89),Vector3(elbow_width*.97,ELBOW_Y,elbow_width*.90)]
	lower.append_array(upper)
	var cuff:=cloth_profile([Vector3(s.z*.94,cuff_end,s.z*.84),Vector3(s.z*1.024,cuff_end-.003,s.z*.92),
		Vector3(s.z*1.044,cuff_end+.003,s.z*.94),Vector3(s.z*1.040,cuff_end+.016,s.z*.95)],8,true)
	var rolls:=[Vector3(.051,ELBOW_Y-.123,.049),Vector3(.064,ELBOW_Y-.115,.060),Vector3(.067,ELBOW_Y-.103,.062),
		Vector3(.060,ELBOW_Y-.092,.057),Vector3(elbow_width*.98,ELBOW_Y-.059,elbow_width*.91),Vector3(elbow_width,ELBOW_Y,elbow_width*.91)]
	rolls.append_array(upper)
	var sleeves:=[cloth_profile(lower,8,false,-1),cloth_profile(lower,8,false,1)]
	var rolled:=[cloth_profile(rolls,8,false,-1),cloth_profile(rolls,8,false,1)]
	var top_rings:=torso if skirt else lower_rings
	var neck:=fitted_band(top_rings,pleats,1.390,1.411,.0025)
	var closure:=shoulder_closure(top_rings,pleats) if round_collar else null
	var lining:=inner_collar(top_rings,pleats) if not round_collar else null
	var lapel:=collar(top_rings,pleats,true,waist,cut==8) if not round_collar else null
	var cross:=collar(top_rings,pleats,false,waist,cut==8) if not round_collar else null
	var jacket:ArrayMesh
	if skirt:
		var trimmed:Array[Vector3]=[]
		var top_begin:=waist-.032
		var radii:=torso_radii(top_begin,torso)
		trimmed.append(Vector3(radii.x,top_begin,radii.y))
		for ring:Vector3 in torso:
			if ring.y>top_begin: trimmed.append(ring)
		jacket=cloth_profile(trimmed,pleats)
	var waist_rings:=lower_rings if skirt else top_rings
	var sash:=fitted_band(waist_rings,pleats,waist-.049,waist+.006,.006)
	var over_sleeves:Array[ArrayMesh]=[]
	var over_jacket:ArrayMesh
	var jacket_trim:ArrayMesh
	var upper_trim:ArrayMesh
	if cut==3:
		var over:=[Vector3(.078,-.181,.074),Vector3(.080,-.175,.078),Vector3(.078,-.151,.076),
			Vector3(.077,-.118,.075),Vector3(.077,-.085,.077),Vector3(.076,-.049,.075),
			Vector3(.070,-.007,.072),Vector3(.058,.027,.066),Vector3(.032,.046,.044),Vector3(.012,.052,.015)]
		upper_trim=cloth_profile([Vector3(.079,-.183,.076),Vector3(.0825,-.180,.079),
			Vector3(.083,-.173,.080),Vector3(.082,-.167,.079),Vector3(.08,-.165,.078)],8,true,1)
		over_sleeves.assign([cloth_profile(over,8,false,-1),cloth_profile(over,8,false,1)])
		over_jacket=short_jacket(top_rings,pleats,waist-.023)
		jacket_trim=short_jacket(top_rings,pleats,waist-.023,true)
	meshes[cut]={"panels":lower_rings,"torso":torso,"coat":coat,"collar":cross,"neck":neck,"inner":lining,"lapel":lapel,"jacket":jacket,
		"hem":edge,"sleeves":sleeves,"over_sleeves":over_sleeves,"over_jacket":over_jacket,"jacket_trim":jacket_trim,"upper_trim":upper_trim,"closure":closure,
		"cuff":cuff,"sash":sash,"rolled":rolled,
		"tie":cloth_profile([Vector3(.065,-.119,.062),Vector3(.070,-.117,.065),Vector3(.070,-.104,.066)],8,true),"waist":waist}
	return meshes[cut]

static func mesh_part(parent:Node3D, mesh:Mesh, mat:Material, pos:=Vector3.ZERO, stretch:=Vector3.ONE) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = mat
	part.position = pos
	part.scale = stretch
	part.extra_cull_margin = .16
	parent.add_child(part)
	return part

static func band(parent:Node3D, box:Mesh, mat:Material, a:Vector3, b:Vector3, width:float, depth:float) -> void:
	var line := mesh_part(parent,box,mat,(a+b)/2.,Vector3(width,a.distance_to(b),depth))
	line.quaternion = Quaternion(Vector3.UP,(b-a).normalized())

static func wearable(source:ShaderMaterial) -> ShaderMaterial:
	if not material_motion: return source
	var local := source.duplicate() as ShaderMaterial
	weather_bus.changed.connect(local.set_shader_parameter)
	return local

static func set_motion(part:MeshInstance3D, key:StringName, value:float) -> void:
	if material_motion:
		(part.material_override as ShaderMaterial).set_shader_parameter(key,value)
	else:
		part.set_instance_shader_parameter(key,value)

static func motion_value(part:MeshInstance3D, key:StringName) -> Variant:
	if material_motion: return (part.material_override as ShaderMaterial).get_shader_parameter(key)
	return part.get_instance_shader_parameter(key)

static func dyed_cloth(dye:int,pattern:int,tinted_shirt:bool=false,silk:bool=false) -> ShaderMaterial:
	var key:=Vector4i(dye,pattern,int(tinted_shirt),int(silk))
	if cloth_materials.has(key): return wearable(cloth_materials[key])
	var dye_color := Color(DYE_COLORS[dye])
	if tinted_shirt:
		dye_color=dye_color.lerp(Color("#d5c5ab"),.64)
	var thread_color := dye_color.lightened(.41) if dye_color.get_luminance()<.50 else dye_color.darkened(.38)
	var cloth := ShaderMaterial.new()
	cloth.shader = SHADER
	cloth.set_shader_parameter("dye",dye_color)
	cloth.set_shader_parameter("thread",thread_color)
	cloth.set_shader_parameter("weave",pattern)
	cloth.set_shader_parameter("silk",silk)
	cloth.set_shader_parameter("drapery",preload("res://atlas/surfaces/robe_drapery.jpg"))
	cloth.set_shader_parameter("flax",preload("res://atlas/surfaces/ramie.jpg"))
	cloth.set_shader_parameter("weather_wind",cloth_wind)
	cloth.set_shader_parameter("wetness",cloth_wet)
	cloth_materials[key]=cloth
	return wearable(cloth)

static func woven_binding(color:Color) -> ShaderMaterial:
	if binding_materials.has(color): return wearable(binding_materials[color])
	var cloth:=ShaderMaterial.new()
	cloth.shader=SHADER
	cloth.set_shader_parameter("dye",color)
	cloth.set_shader_parameter("thread",color.lightened(.30) if color.get_luminance()<.42 else color.darkened(.32))
	cloth.set_shader_parameter("binding",true)
	cloth.set_shader_parameter("flax",preload("res://atlas/surfaces/ramie.jpg"))
	cloth.set_shader_parameter("weather_wind",cloth_wind)
	cloth.set_shader_parameter("wetness",cloth_wet)
	binding_materials[color]=cloth
	return wearable(cloth)

static func sleeve_mount(arm:Node3D,elbow:Node3D,mesh:Mesh,material:Material) -> Skeleton3D:
	var rig:=Skeleton3D.new()
	rig.name="Attire"
	rig.add_bone("Shoulder")
	rig.add_bone("Elbow")
	rig.set_bone_parent(1,0)
	var rest:=Transform3D(Basis.IDENTITY,Vector3(0,ELBOW_Y,0))
	rig.set_bone_rest(1,rest)
	rig.reset_bone_poses()
	if elbow: rig.set_bone_pose_rotation(1,elbow.quaternion)
	if not sleeve_skin:
		sleeve_skin=Skin.new()
		sleeve_skin.add_bind(0,Transform3D.IDENTITY)
		sleeve_skin.add_bind(1,rest.affine_inverse())
	arm.add_child(rig)
	var sleeve:=mesh_part(rig,mesh,material)
	sleeve.skin=sleeve_skin
	sleeve.skeleton=NodePath("..")
	sleeve.extra_cull_margin=.26
	return rig

static func cloth_amp(speed:float,loose:float=1.) -> float:
	return loose*(.012+minf(speed,14.)*.0072)

static func set_wind(wind:Vector2) -> void:
	cloth_wind=wind
	weather_bus.changed.emit(&"weather_wind",wind)
	for mat:ShaderMaterial in cloth_materials.values():
		mat.set_shader_parameter("weather_wind",wind)
	for mat:ShaderMaterial in binding_materials.values():
		mat.set_shader_parameter("weather_wind",wind)
	preload("res://atlas/resident_workwear.gd").set_wind(wind)
	preload("res://atlas/resident_head.gd").set_wind(wind)

static func set_wet(wet:float) -> void:
	cloth_wet=clampf(wet,0.,1.)
	weather_bus.changed.emit(&"wetness",cloth_wet)
	for mat:ShaderMaterial in cloth_materials.values():
		mat.set_shader_parameter("wetness",cloth_wet)
	for mat:ShaderMaterial in binding_materials.values():
		mat.set_shader_parameter("wetness",cloth_wet)
	preload("res://atlas/resident_workwear.gd").set_wet(cloth_wet)
	preload("res://atlas/resident_head.gd").set_wet(cloth_wet)

static func drive_cloth(actor:Node3D,arms:Array,stride:float,phase:float,work:float=0.,legs:Array=[]) -> void:
	var hosts:Array=[actor]
	for arm:Node3D in arms:
		hosts.append(arm)
		var elbow:=arm.get_node_or_null("Elbow") as Node3D
		if elbow: hosts.append(elbow)
	for host:Node3D in hosts:
		if host==null: continue
		var attire:=host.get_node_or_null("Attire")
		if attire==null: continue
		_drive_parts(attire,stride,phase,work)
	for leg:Node3D in legs:
		if leg: _drive_parts(leg,stride,phase,work)

static func _drive_parts(host:Node,stride:float,phase:float,work:float) -> void:
	for part in host.find_children("*","MeshInstance3D",true,false):
		var mat:=part.material_override as ShaderMaterial
		if mat==null or mat.shader==null: continue
		var path:String=mat.shader.resource_path
		if path.ends_with("wardrobe_cloth.gdshader") or path.ends_with("resident_linen.gdshader"):
			set_motion(part,&"cloth_stride",stride)
			set_motion(part,&"cloth_phase",phase)
			set_motion(part,&"cloth_work",work)
	if host is MeshInstance3D:
		var own:=(host as MeshInstance3D).material_override as ShaderMaterial
		if own!=null and own.shader!=null and str(own.shader.resource_path).ends_with("wardrobe_cloth.gdshader"):
			set_motion(host as MeshInstance3D,&"cloth_stride",stride)
			set_motion(host as MeshInstance3D,&"cloth_phase",phase)
			set_motion(host as MeshInstance3D,&"cloth_work",work)

static func sync_sleeves(arms:Array,clock:float=.0,near:bool=false,top:=Vector4.ZERO) -> void:
	for arm:Node3D in arms:
		var rig:=arm.get_node_or_null("Attire") as Skeleton3D
		var elbow:=arm.get_node_or_null("Elbow") as Node3D
		if rig and elbow and not rig.get_bone_pose_rotation(1).is_equal_approx(elbow.quaternion):
			rig.set_bone_pose_rotation(1,elbow.quaternion)
		if elbow and elbow.has_meta("wrist_twist"):elbow.get_meta("wrist_twist").track()
		if not rig or not elbow:continue
		if near and elbow.is_inside_tree():
			var drape=preload("res://atlas/sleeve_fall.gd").attach(rig,elbow)
			if drape:drape.advance(clock,cloth_wind,cloth_wet,top)
			var shoulder=preload("res://atlas/sleeve_yoke.gd").bind(rig)
			if shoulder:shoulder.follow()
		else:
			if rig.has_meta("fall"):rig.get_meta("fall").release()
			if rig.has_meta("yoke"):rig.get_meta("yoke").release()

static func apply(actor:Node3D, arms:Array, number:int,travel:bool=false) -> void:
	for host:Node3D in [actor,arms[0],arms[1],arms[0].get_node_or_null("Elbow"),arms[1].get_node_or_null("Elbow")]:
		if not host: continue
		var old := host.get_node_or_null("Attire")
		if old: old.free()
	var parts := decode(number)
	var pattern:=ROAD_CUT if travel else parts[0]
	var cut := cut_meshes(pattern)
	var edge_color := Color(EDGE_COLORS[parts[3]])
	var silk:bool=parts[0] in [3,4,6,7]
	var cloth := dyed_cloth(parts[1],parts[2],false,silk)
	var shirt:=dyed_cloth(parts[1],0,true,silk) if cut.jacket else cloth
	var edging := solid(edge_color)
	var binding := woven_binding(edge_color)
	var costume := Node3D.new()
	costume.name = "Attire"
	costume.set_meta("pattern",pattern)
	actor.add_child(costume)
	mesh_part(costume,cut.coat,cloth)
	mesh_part(costume,cut.hem,binding)
	if cut.jacket: mesh_part(costume,cut.jacket,shirt).name="Undershirt"
	var top_braid:Material
	if cut.over_jacket:
		top_braid=woven_binding(edge_color.lerp(Color(DYE_COLORS[parts[1]]),.49).darkened(.23))
		mesh_part(costume,cut.over_jacket,cloth).name="ShortJacket"
		mesh_part(costume,cut.jacket_trim,top_braid).name="BoundLapel"
	if cut.inner:
		mesh_part(costume,cut.inner,dyed_cloth(7,0)).name="Lining"
		mesh_part(costume,cut.lapel,woven_binding(edge_color.lerp(Color("#a88f6c"),.26))).name="Underlap"
		mesh_part(costume,cut.collar,binding).name="CrossCollar"
	mesh_part(costume,cut.neck,binding)
	if cut.closure: mesh_part(costume,cut.closure,woven_binding(Color(DYE_COLORS[parts[1]]).darkened(.16)))
	mesh_part(costume,cut.sash,binding)
	var accessories:=Node3D.new()
	accessories.position.y=float(cut.waist)-1.001
	costume.add_child(accessories)
	var style := parts[4]
	var cord := solid(Color("#d3b07b"))
	var leather := solid(Color("#6c4735"))
	var jade := solid(Color("#86af9e"))
	var rolled:bool=actor.get_meta("kitchen_sleeves",false)
	for side in 2:
		var arm:Node3D=arms[side]
		arm.set_meta("sleeve_side",2*side-1)
		var elbow:=arm.get_node_or_null("Elbow") as Node3D
		var dressing:Array=cut.rolled if rolled else cut.sleeves
		var mounting:=sleeve_mount(arm,elbow,dressing[side],shirt)
		if not cut.over_sleeves.is_empty():
			var half_sleeve:=mesh_part(mounting,cut.over_sleeves[side],cloth)
			half_sleeve.skin=sleeve_skin
			half_sleeve.skeleton=NodePath("..")
			var edging_band=mesh_part(mounting,cut.upper_trim,top_braid)
			edging_band.name="BoundSleeve"
			edging_band.skin=sleeve_skin
			edging_band.skeleton=NodePath("..")
		var sleeve_end:=Node3D.new()
		sleeve_end.name="Attire"
		if elbow: elbow.add_child(sleeve_end)
		else:
			mounting.add_child(sleeve_end)
			sleeve_end.position.y=ELBOW_Y
		mesh_part(sleeve_end,cut.tie if rolled else cut.cuff,binding)
	var box := block
	var ball := bead
	if style in [1,2,3]:
		band(accessories,box,edging,Vector3(.035,.986,-.154),Vector3(.09,.68,-.177),.036,.010)
		if style>=2:
			band(accessories,box,edging,Vector3(.022,.987,-.154),Vector3(-.045,.75,-.18),.029,.010)
		if style==3:
			for side in [-1,1]:
				mesh_part(accessories,ball,cord,Vector3(.028+side*.035,.984,-.157),Vector3(.075,.036,.033))
	if style in [4,5,9]:
		mesh_part(accessories,ball,leather,Vector3(.16,.875,-.123),Vector3(.115,.141,.071))
		mesh_part(accessories,ball,cord,Vector3(.16,.94,-.128),Vector3(.058,.027,.062))
		if style==5:
			mesh_part(accessories,ball,leather,Vector3(-.16,.87,-.119),Vector3(.115,.145,.071))
	if style in [6,7,9]:
		var ring := TorusMesh.new()
		ring.inner_radius=.026
		ring.outer_radius=.052
		ring.rings=20
		ring.ring_segments=8
		for i in (2 if style==7 else 1):
			var x := -.13+i*.25
			var drop := Vector3(x,.81,-.15)
			band(accessories,box,cord,Vector3(x*.88,.985,-.13),drop,.012,.01)
			mesh_part(accessories,ring,jade,drop).rotation.x=PI*.5
	if style==8:
		for i in 5:
			mesh_part(accessories,box,cord,Vector3(.118+i*.014,.88,-.122),Vector3(.012,.189,.018))
		band(accessories,box,leather,Vector3(.113,.92,-.14),Vector3(.184,.92,-.14),.014,.012)
	actor.set_meta("outfit",number)
