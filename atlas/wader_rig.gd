extends Skeleton3D
## Local +X is the bill direction. Ankles stay planted while the neck strikes.
## All birds share indexed geometry and bind poses, never their pose state.
const Builder = preload("res://atlas/local_mesh_builder.gd")
enum { BREAST, NECK, SKULL, TAIL, LEFT, LEFT_TIP, RIGHT, RIGHT_TIP, LEGS, MANDIBLE }
const JOINTS := [
	["breast",-1,Vector3.ZERO], ["neck",BREAST,Vector3(.108,.015,0)],
	["skull",NECK,Vector3(.292,.144,0)], ["tail",BREAST,Vector3(-.16,.055,0)],
	["arm_l",BREAST,Vector3(.102,.048,-.065)], ["wrist_l",LEFT,Vector3(.118,.056,-.353)],
	["arm_r",BREAST,Vector3(.102,.048,.065)], ["wrist_r",RIGHT,Vector3(.118,.056,.353)],
	["legs",-1,Vector3(-.04,-.039,0)], ["mandible",SKULL,Vector3(.361,.13,0)]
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
static func plume(b, root:Vector3, end:Vector3, width:Vector3, tint:Color) -> void:
	var axis := end - root
	var prev := root
	var prev_w := width*.33
	for t:float in [.35,.74,.91,1.]:
		var p := root + t*axis + Vector3.UP * (.018*sin(PI*t))
		var w := width * sqrt(maxf(0.,sin(t*PI)))
		var shade := tint.lerp(Color("#eee4c9"),.14*t)
		b.tri(prev-prev_w,p-w,prev+prev_w,tint)
		b.tri(prev+prev_w,p-w,p+w,shade)
		prev = p
		prev_w = w

static func append_skin(all:SurfaceTool, b, bone:int) -> void:
	var arrays:Array = b.finish().surface_get_arrays(0)
	for i:int in arrays[Mesh.ARRAY_INDEX]:
		var p:Vector3 = arrays[Mesh.ARRAY_VERTEX][i]
		var a := bone
		var other := bone
		var w := 0.
		if bone == BREAST:
			if p.x < .215:
				other = NECK
				w = smoothstep(.073,.19,p.x)
			else:
				a = NECK
				other = SKULL
				w = smoothstep(.239,.315,p.x)
		elif bone in [LEFT,RIGHT]:
			other = bone+1
			w = smoothstep(.273,.431,absf(p.z))
		all.set_bones(PackedInt32Array([a,other,0,0]))
		all.set_weights(PackedFloat32Array([1.-w,w,0.,0.]))
		all.set_normal(arrays[Mesh.ARRAY_NORMAL][i])
		var tint:Color = arrays[Mesh.ARRAY_COLOR][i]
		if bone==BREAST:
			var line := .011+.135*smoothstep(.095,.303,p.x)
			var shade := smoothstep(-.057,.054,p.y-line)
			tint = Color("#fff5db").lerp(Color("#627989"),shade)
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
			var tip := Vector3(-.193+.024*t,.022,.12+.397*t)
			plume(b,Vector3(.119,.052,.064+.297*t)*Vector3(1,1,s),tip*Vector3(1,1,s),Vector3(.007,.003,.044),slate.darkened(.05*(k%3)))
		for k in 11:
			var t := k/10.
			var end := Vector3(-.224+.308*t,-.011+.029*t,s*(.501+.296*sin(t*1.8)))
			plume(b,Vector3(.05+.077*t,.055,.322*s),end,Vector3(.036,.002,.028*s),ink.lerp(slate,.28*t))
		for k in 16:
			var t := k/15.
			plume(b,Vector3(.139,.062,s*(.067+.365*t)),Vector3(-.11+.082*t,.077,s*(.12+.396*t)),Vector3(0,.004,.031),slate.lightened(.045*(k%4)))
		append_skin(surface,b,LEFT if s<0 else RIGHT)
	b = Builder.new()
	for s in [-1,1]:
		var knee := Vector3(-.079,-.156,.041*s)
		var foot := Vector3(-.053,-.305,.044*s)
		b.tube(Vector3(-.018,-.03,.042*s),knee,.024,.009,Color("#847762"))
		b.ellipsoid(knee,Vector3.ONE*.011,Color("#66523e"))
		b.tube(knee,foot,.008,.005,Color("#816548"))
		for j in [-1,0,1]:
			b.tube(foot,foot+Vector3(.081-.014*absf(j),-.004,.03*j),.006,.001,Color("#a8804b"))
		b.tube(foot,foot+Vector3(-.034,-.004,0),.004,.001,Color("#876645"))
	append_skin(surface,b,LEGS)
	var mat := StandardMaterial3D.new()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = .83
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	surface.set_material(mat)
	surface.index()
	return surface.commit()

func pose(clock:float, dt:float, air:float, feeding:bool, asleep:bool) -> void:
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
	set_bone_pose_rotation(MANDIBLE,Quaternion(Vector3.BACK,-.1*dip))
	set_bone_pose_rotation(TAIL,Quaternion(Vector3.BACK,-.18*dip+.076*sin(t*2.54)-.135*lift))
	set_bone_pose_rotation(LEGS,Quaternion(Vector3.BACK,-1.31*spread))
	for side in [-1,1]:
		var arm := LEFT if side<0 else RIGHT
		var pivot:Vector3 = JOINTS[arm][2]
		pivot.z += side*(1.-spread)*.048
		set_bone_pose_position(arm,pivot)
		var folded := Basis(Vector3.UP,-1.56*side)*Basis(Vector3.BACK,1.76)
		var sweep := -.12-.15*cos(beat)
		var flap := Basis(Vector3.RIGHT,-side*(.19+.74*sin(beat)))*Basis(Vector3.UP,side*sweep)
		set_bone_pose_rotation(arm,folded.get_rotation_quaternion().slerp(flap.get_rotation_quaternion(),spread))
		set_bone_pose_scale(arm,Vector3(.59+.41*spread,.55+.45*spread,.51+.49*spread))
		set_bone_pose_rotation(arm+1,Quaternion(Vector3.RIGHT,side*(.17*(1.-spread)+.48*cos(beat-.21)*spread)))
