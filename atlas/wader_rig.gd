extends Skeleton3D
## Local +X is the bill direction. Ankles stay planted while the neck strikes.
## All birds share indexed geometry and bind poses, never their pose state.
const Builder = preload("res://atlas/local_mesh_builder.gd")
enum { BREAST, NECK, SKULL, TAIL, LEFT, LEFT_TIP, RIGHT, RIGHT_TIP, LEGS, MANDIBLE,
	HIP_L, HOCK_L, FOOT_L, HIP_R, HOCK_R, FOOT_R, FAN_L, FAN_R=19, GRIP_L=22, GRIP_R=25 }
const JOINTS := [
	["breast",-1,Vector3.ZERO], ["neck",BREAST,Vector3(.108,.015,0)],
	["skull",NECK,Vector3(.292,.144,0)], ["tail",BREAST,Vector3(-.16,.055,0)],
	["arm_l",BREAST,Vector3(.102,.048,-.065)], ["wrist_l",LEFT,Vector3(.118,.056,-.353)],
	["arm_r",BREAST,Vector3(.102,.048,.065)], ["wrist_r",RIGHT,Vector3(.118,.056,.353)],
	["legs",-1,Vector3(-.04,-.039,0)], ["mandible",SKULL,Vector3(.361,.13,0)],
	["hip_l",LEGS,Vector3(-.018,-.03,-.042)], ["hock_l",HIP_L,Vector3(-.094,-.164,-.042)],
	["foot_l",HOCK_L,Vector3(-.053,-.305,-.042)],
	["hip_r",LEGS,Vector3(-.018,-.03,.042)], ["hock_r",HIP_R,Vector3(-.094,-.164,.042)],
	["foot_r",HOCK_R,Vector3(-.053,-.305,.042)],
	["trail_l",LEFT_TIP,Vector3(.028,.048,-.395)],
	["middle_l",LEFT_TIP,Vector3(.072,.048,-.412)],
	["lead_l",LEFT_TIP,Vector3(.120,.048,-.426)],
	["trail_r",RIGHT_TIP,Vector3(.028,.048,.395)],
	["middle_r",RIGHT_TIP,Vector3(.072,.048,.412)],
	["lead_r",RIGHT_TIP,Vector3(.120,.048,.426)],
	["toes_l",FOOT_L,Vector3(-.041,-.306,-.042)],
	["claws_l",GRIP_L,Vector3(-.021,-.307,-.042)],
	["hallux_l",FOOT_L,Vector3(-.063,-.306,-.042)],
	["toes_r",FOOT_R,Vector3(-.041,-.306,.042)],
	["claws_r",GRIP_R,Vector3(-.021,-.307,.042)],
	["hallux_r",FOOT_R,Vector3(-.063,-.306,.042)]
]
static var geometry: ArrayMesh
static var binds: Skin
var phase := 0.
var beat := 0.
var dip := 0.
var lift := 0.
var spread := 0.

func build(seed_phase:float) -> void:
	phase = seed_phase
	beat = phase
	for joint in JOINTS:
		var idx := add_bone(joint[0])
		var pivot:Vector3 = joint[2]
		if joint[1] >= 0:
			set_bone_parent(idx,joint[1])
			pivot -= JOINTS[joint[1]][2]
		set_bone_rest(idx,Transform3D(Basis.IDENTITY,pivot))
	reset_bone_poses()
	if geometry == null:
		geometry = make_mesh()
		binds = create_skin_from_rest_transforms()
	var plumage := MeshInstance3D.new()
	plumage.mesh = geometry
	plumage.skin = binds
	plumage.skeleton = NodePath("..")
	plumage.custom_aabb = AABB(Vector3(-.74,-.48,-.97), Vector3(1.4,1.48,1.94))
	add_child(plumage)
	pose(0.,0.,0.,false,false)

# Each strip has a gently arched shaft, a pale vane and a tapered tip.
static func vane(b,p:Vector3,s:float,t:float,tint:Color)->void:
	b.surface.set_uv(Vector2(s,t))
	b.surface.set_color(tint)
	b.surface.add_vertex(p)

static func plume(b, root:Vector3, end:Vector3, width:Vector3, tint:Color, primary:float=-1.) -> void:
	b.surface.set_uv2(Vector2(primary,0.))
	var axis := end - root
	var prev := root
	var last:=0.
	var prev_w := width*.29
	var ridge := root
	var arch := minf(.016,axis.length()*.07)
	# The rachis and two vanes bend together. The inner vane is wider.
	for t:float in [.23,.49,.73,.87,.95,1.]:
		var wave := sin(PI*t)
		var p := root + t*axis + Vector3.UP*(arch*wave) + width*(.29*t*t)
		var w := width*sqrt(maxf(0.,wave))*(1.04-.14*t)
		var mid := p + Vector3.UP*(.25*arch*wave)
		var shade := tint.lerp(Color("#d6e0dd"),.13*t)
		for signum:float in [-1.,1.]:
			var side := 1.07 if signum>0. else -.86
			var col := shade.darkened(.115) if signum>0. else shade
			vane(b,prev+prev_w*side,signum,last,col)
			vane(b,mid,0.,t,col)
			vane(b,ridge,0.,last,col)
			if t<1.:
				vane(b,prev+prev_w*side,signum,last,col)
				vane(b,p+w*side,signum,t,col)
				vane(b,mid,0.,t,col)
		if width.length()>.022 and t<1.:
			b.surface.set_uv(Vector2(0.,t))
			var line := width*.038
			var pale := shade.lerp(Color("#fff4d7"),.31)
			var high := Vector3.UP*.0007
			b.tri(ridge+high-line,mid+high-line,ridge+high+line,pale)
			b.tri(ridge+high+line,mid+high-line,mid+high+line,pale)
		ridge = mid
		prev = p
		prev_w = w
		last=t

static func append_skin(all:SurfaceTool, b, bone:int) -> void:
	var arrays:Array = b.finish().surface_get_arrays(0)
	for i:int in arrays[Mesh.ARRAY_INDEX]:
		var p:Vector3 = arrays[Mesh.ARRAY_VERTEX][i]
		var a := bone
		var other := bone
		var w := 0.
		var fan:=0
		var load:=0.
		var mix_fan:=0.
		if bone == BREAST:
			if p.x < .215:
				other = NECK
				w = smoothstep(.073,.19,p.x)
			else:
				a = NECK
				other = SKULL
				w = smoothstep(.239,.315,p.x)
		elif bone in [FOOT_L,FOOT_R]:
			var grip:=GRIP_L if bone==FOOT_L else GRIP_R
			var x:float=p.x-JOINTS[bone][2].x
			if x<0.:
				other=grip+2
				w=smoothstep(.004,.016,-x)
			elif x<.022:
				other=grip
				w=smoothstep(.006,.018,x)
			else:
				a=grip
				other=grip+1
				w=smoothstep(.024,.040,x)
		elif bone in [LEFT,RIGHT]:
			other = bone+1
			w = smoothstep(.273,.431,absf(p.z))
			# Only the long outer primaries flex beyond the wrist. Each
			# vane and its shaft use the same two adjacent fan bones.
			var primary:float=arrays[Mesh.ARRAY_TEX_UV2][i].x
			if primary>=0.:
				var pair:=mini(1,floori(primary*2.))
				fan=(FAN_L if bone==LEFT else FAN_R)+pair
				mix_fan=primary*2.-pair
				load=w*smoothstep(.394,.717,absf(p.z))
		all.set_bones(PackedInt32Array([a,other,fan,fan+1]))
		all.set_weights(PackedFloat32Array([1.-w,w-load,load*(1.-mix_fan),load*mix_fan]))
		all.set_normal(arrays[Mesh.ARRAY_NORMAL][i])
		var tint:Color = arrays[Mesh.ARRAY_COLOR][i]
		if bone==BREAST:
			var line := .011+.135*smoothstep(.095,.303,p.x)
			var shade := smoothstep(-.057,.054,p.y-line)
			tint = Color("#fff5db").lerp(Color("#627989"),shade)
		# Keep vane coordinates anchored to the feather through the wrist
		# blend. For down use the original surface before bone deformation.
		var wing:=bone in [LEFT,RIGHT,TAIL]
		all.set_uv(arrays[Mesh.ARRAY_TEX_UV][i] if wing else Vector2(p.x,p.y))
		all.set_uv2(Vector2(p.z,1. if bone==BREAST else (2. if wing else (3. if bone==SKULL else (4. if bone==MANDIBLE else 0.)))))
		all.set_color(tint)
		all.add_vertex(p)

static func make_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var b := Builder.new()
	var pearl := Color("#fff5db")
	var slate := Color("#627989")
	var ink := Color("#222c39")
	var gold := Color("#df973c")
	# Taper continuously from rump through breast into an S-shaped throat.
	b.loft([Vector4(-.236,.044,.012,.012),Vector4(-.19,.036,.051,.049),
		Vector4(-.12,.024,.089,.081),Vector4(-.036,.014,.109,.097),
		Vector4(.042,.011,.109,.093),Vector4(.091,.017,.096,.08),
		Vector4(.137,.027,.074,.061),Vector4(.171,.048,.056,.049),
		Vector4(.198,.071,.049,.041),Vector4(.216,.096,.045,.035),
		Vector4(.235,.122,.043,.032),Vector4(.26,.14,.038,.032),
		Vector4(.29,.148,.041,.036),Vector4(.313,.149,.041,.04),
		Vector4(.334,.148,.03,.034)],slate,pearl,22)
	append_skin(surface,b,BREAST)
	b = Builder.new()
	b.surface.set_uv(Vector2.ZERO)
	b.surface.set_uv2(Vector2(-1.,0.))
	b.ellipsoid(Vector3(.325,.149,0),Vector3(.071,.052,.047),pearl,20)
	b.ellipsoid(Vector3(.315,.175,0),Vector3(.065,.03,.044),ink,18)
	b.loft([Vector4(.36,.15,.02,.031),Vector4(.4,.15,.013,.019),Vector4(.567,.135,.001,.001)],Color("#ae5f25"),gold,10)
	for s in [-1,1]:
		var eye := Vector3(.347,.157,.044*s)
		b.ellipsoid(eye,Vector3(.014,.011,.005),ink,12)
		b.ellipsoid(eye+Vector3(0,0,s*.003),Vector3(.009,.009,.004),gold,12)
		b.ellipsoid(eye+Vector3(.001,0,s*.006),Vector3(.005,.006,.003),Color("#131211"))
		b.ellipsoid(eye+Vector3(.003,.002,s*.009),Vector3.ONE*.0017,Color.WHITE,6)
		b.tube(eye,Vector3(.284,.159,s*.038),.007,.011,ink,8)
		for k in 3:
			plume(b,Vector3(.30,.18,.014*s*k),Vector3(.163+.017*k,.167-.009*k,s*.024*k),Vector3(0,.007,.004),ink)
	append_skin(surface,b,SKULL)
	b = Builder.new()
	b.loft([Vector4(.362,.132,.01,.023),Vector4(.405,.133,.007,.016),Vector4(.56,.133,.001,.001)],gold,Color("#eec773"),9)
	append_skin(surface,b,MANDIBLE)
	b = Builder.new()
	for k in range(-5,6):
		plume(b,Vector3(-.107,.054,.004*k),Vector3(-.335+.002*k*k,.033,.012*k),Vector3(0,.005,.019),ink.lerp(slate,absf(k)*.13))
	append_skin(surface,b,TAIL)
	for s in [-1,1]:
		b = Builder.new()
		for k in 12:
			var t := k/11.
			var tip := Vector3(-.145-.026*sin(PI*t)+.007*sin(k*2.6),.032,.12+.397*t)
			plume(b,Vector3(.119,.052,.064+.297*t)*Vector3(1,1,s),tip*Vector3(1,1,s),Vector3(.007,.003,.032*s),slate.darkened(.05*(k%3)))
		for k in 11:
			var t := k/10.
			var end := Vector3(-.176+.276*t,.011+.029*t,s*(.501+.303*sin(t*1.95)+.009*cos(k*2.2)))
			plume(b,Vector3(.05+.077*t,.055,.322*s),end,Vector3(.032,.002,.017*s),ink.lerp(slate,.28*t),t)
		for row in 3:
			for k in 15:
				var t := (k+.42*(row%2))/15.
				var origin := Vector3(.126+.013*row,.064+.012*row,s*(.058+.368*t))
				var tip := Vector3(-.114+.051*row+.077*t+.007*sin(k*4.1+row),.079+.009*row,s*(.116+.399*t))
				var tone := slate.lightened(.077*row+.035*sin(k*1.97))
				plume(b,origin,tip,Vector3(.004,.002,.021*s),tone)
		append_skin(surface,b,LEFT if s<0 else RIGHT)
	for hip in [HIP_L,HIP_R]:
		var knee:Vector3 = JOINTS[hip+1][2]
		var foot:Vector3 = JOINTS[hip+2][2]
		b = Builder.new()
		b.tube(JOINTS[hip][2],knee,.024,.009,Color("#847762"))
		b.ellipsoid(knee,Vector3.ONE*.011,Color("#66523e"))
		append_skin(surface,b,hip)
		b = Builder.new()
		b.tube(knee,foot,.008,.005,Color("#816548"))
		b.ellipsoid(foot,Vector3.ONE*.006,Color("#916c40"))
		append_skin(surface,b,hip+1)
		b = Builder.new()
		for j in [-1,0,1]:
			var toe := foot+Vector3(.074-.014*absf(j),-.004,.03*j)
			var pad:=foot.lerp(toe,.18)
			var joint:=foot.lerp(toe,.46)
			b.tube(foot,pad,.006,.0048,Color("#a8804b"))
			b.tube(pad,joint,.0048,.0037,Color("#ad8552"))
			b.tube(joint,toe,.0037,.002,Color("#a8804b"))
			b.tube(toe,toe+Vector3(.009,-.002,.004*j),.002,.0003,ink)
		var rear:=foot+Vector3(-.01,-.001,0)
		b.tube(foot,rear,.004,.003,Color("#876645"))
		b.tube(rear,foot+Vector3(-.034,-.004,0),.003,.001,Color("#876645"))
		append_skin(surface,b,hip+2)
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://atlas/wader_plumage.gdshader")
	surface.set_material(mat)
	surface.index()
	return surface.commit()

# Solve in the sagittal plane, then rotate toes independently of the hock.
# Flight effort opens the wings before the foot leaves its support.
func leg(hip:int,ground:float,fold:float,step:float,sway:float,grade:=0.) -> void:
	var a:Vector3 = JOINTS[hip][2]
	var b:Vector3 = JOINTS[hip+1][2]
	var c:Vector3 = JOINTS[hip+2][2]
	var upper := Vector2(b.x-a.x,b.y-a.y)
	var lower := Vector2(c.x-b.x,c.y-b.y)
	var reach := Vector2(c.x-a.x+.019*step,-ground+.006-a.y+.044*step-sway)
	var tucked := Vector2(-.288,-.042)
	reach = reach.lerp(tucked,fold)
	var cosine := (reach.length_squared()-upper.length_squared()-lower.length_squared())/(2.*upper.length()*lower.length())
	var angle := acos(clampf(cosine,-1.,1.))
	var base := reach.angle()-atan2(lower.length()*sin(angle),upper.length()+lower.length()*cos(angle))
	var thigh := base-upper.angle()
	var ankle := angle-upper.angle_to(lower)
	set_bone_pose_position(hip,a-JOINTS[LEGS][2]+Vector3.UP*sway)
	set_bone_pose_rotation(hip,Quaternion(Vector3.BACK,thigh))
	set_bone_pose_rotation(hip+1,Quaternion(Vector3.BACK,ankle))
	set_bone_pose_rotation(hip+2,Quaternion(Vector3.BACK,-thigh-ankle-2.83*fold-.38*step+grade*(1.-fold)))

# Estimate the actual contact along the bill instead of letting a
# fixed neck angle drive the point through uneven ground. Both halves
# close at the bottom of the strike. The skull keeps its relative yaw.
func peck_support(ground:float,height_at:Callable)->void:
	var body:=get_parent() as Node3D
	for iteration in (2 if height_at.is_valid() else 1):
		var pivot:=get_bone_global_pose(NECK).origin
		var tip:=get_bone_global_pose(SKULL)*Vector3(.275,-.009,0.)
		var limit:=-ground+.0015
		if height_at.is_valid():
			var p:=body.transform*tip
			limit=height_at.call(Vector2(p.x,p.z))-body.position.y+.0015
		var reach:=Vector2(tip.x-pivot.x,tip.y-pivot.y)
		var angle:=asin(clampf((limit-pivot.y)/maxf(.001,reach.length()),-.99,.99))-reach.angle()
		angle=clampf(angle,-.22,.43)
		if angle<0.:angle*=smoothstep(.82,1.,dip)
		set_bone_pose_rotation(NECK,Quaternion(Vector3.BACK,angle)*get_bone_pose_rotation(NECK))

func pose(clock:float, dt:float, air:float, feeding:bool, asleep:bool, height_ratio := -1., ground := .31, height_at:Callable=Callable(),grip:=0.) -> void:
	var t := clock*(1.+.057*sin(phase))+phase
	var scan := sin(t*1.24+.48*sin(t*2.))*.31
	var stroke := maxf(0.,sin(t*3.47+.75*sin(t*1.88)))
	var bite := smoothstep(.29,.96,stroke) if feeding and sin(t*.71) > -.61 else 0.
	var target := smoothstep(0.,.58,air)
	spread = target if dt<=0. else move_toward(spread,target,dt*5.6)
	beat = fposmod(beat+dt*(14.6+1.3*cos(t*1.34)),TAU)
	dip = bite if dt<=0. else move_toward(dip,bite,dt*5.2)
	lift = sin(beat)*spread
	var pitch := -.115*dip+.018*sin(t*2.6)+.039*lift
	set_bone_pose_rotation(BREAST,Quaternion(Vector3.BACK,pitch))
	set_bone_pose_rotation(NECK,Quaternion(Vector3.BACK,-.82*dip+.042*sin(t*2.1)-.33*spread))
	var yaw := (1.91 if asleep else scan)*(1.-dip)*(1.-spread)
	set_bone_pose_rotation(SKULL,Quaternion(Vector3.UP,yaw)*Quaternion(Vector3.BACK,-.283*dip+.22*spread-.24*float(asleep)))
	set_bone_pose_rotation(MANDIBLE,Quaternion(Vector3.BACK,-.093*dip*(1.-smoothstep(.66,.94,dip))))
	set_bone_pose_rotation(TAIL,Quaternion(Vector3.BACK,-.18*dip+.076*sin(t*2.54)-.135*lift))
	var altitude := air if height_ratio<0. else height_ratio
	var sway := -.014*dip-.017*spread*(1.-smoothstep(0.,.07,altitude))
	set_bone_pose_position(BREAST,Vector3.UP*sway)
	if feeding and altitude<.002 and dip>.53:peck_support(ground,height_at)
	for i in 2:
		var fold := smoothstep(.009+.025*i,.18+.06*i,altitude)
		var shuffle := pow(maxf(0.,sin(1.43*t+PI*i)),14.)*(1.-dip)*(1.-spread) if feeding else 0.
		var hip:=HIP_L if i==0 else HIP_R
		var depth:=ground
		var grade:=0.
		if height_at.is_valid() and altitude<.002:
			var body:Node3D=get_parent()
			var ankle:Vector3=body.transform*JOINTS[hip+2][2]
			var toe:=ankle+body.basis.x*.074
			var base:float=height_at.call(Vector2(ankle.x,ankle.z))
			var end:float=height_at.call(Vector2(toe.x,toe.z))
			depth=clampf(body.position.y-base,.282,.329)
			grade=clampf(atan2(end-base,.074),-.34,.34)
		leg(hip,depth,fold,shuffle,sway,grade)
		var toes:=GRIP_L if i==0 else GRIP_R
		var curl:=grip*(1.-fold)
		set_bone_pose_rotation(toes,Quaternion(Vector3.BACK,-.68*curl))
		set_bone_pose_rotation(toes+1,Quaternion(Vector3.BACK,-.885*curl))
		set_bone_pose_rotation(toes+2,Quaternion(Vector3.BACK,.70*curl))
	for side in [-1,1]:
		var arm := LEFT if side<0 else RIGHT
		var pivot:Vector3 = JOINTS[arm][2]
		pivot.z += side*(1.-spread)*.048
		set_bone_pose_position(arm,pivot)
		var folded := Basis(Vector3.UP,-1.56*side)*Basis(Vector3.BACK,1.76)
		var sweep := -.12-.15*cos(beat)
		var flap := Basis(Vector3.RIGHT,-side*(.19+.74*sin(beat)))*Basis(Vector3.UP,side*sweep)
		set_bone_pose_rotation(arm,folded.get_rotation_quaternion().slerp(flap.get_rotation_quaternion(),spread))
		set_bone_pose_scale(arm,Vector3(.50+.50*spread,.55+.45*spread,.51+.49*spread))
		set_bone_pose_rotation(arm+1,Quaternion(Vector3.RIGHT,side*(.17*(1.-spread)+.48*cos(beat-.21)*spread)))
		# The trailing fan follows the leading edge with a slight delay.
		# Spread the fingers on recovery, then close them on the downbeat.
		var start:=FAN_L if side<0 else FAN_R
		for i in 3:
			var lag:=beat-.40-(2-i)*.21
			var bend:float=side*spread*(.21*cos(lag)+.058*sin(2.*lag))
			var fan:float=side*(i-1)*(.058+.058*cos(lag))*spread
			var twist:float=(i-1)*.079*sin(lag)*spread
			set_bone_pose_rotation(start+i,Quaternion.from_euler(Vector3(bend,fan,twist)))
