extends MeshInstance3D
## The collar end stays on the chest. The nape turns in two stages toward
## the head without dragging the base across the collar during a glance.
const MID=Vector3(0.,.023,.004)
const TOP=Vector3(0.,.074,.010)
const RINGS=[
	Vector4(-.065,.054,.050,.047), Vector4(-.049,.051,.045,.045),
	Vector4(-.033,.047,.043,.044), Vector4(-.017,.046,.043,.046),
	Vector4(-.006,.047,.042,.048), Vector4(.006,.051,.041,.052),
	Vector4(.019,.051,.040,.055), Vector4(.032,.050,.039,.058),
	Vector4(.047,.050,.040,.061), Vector4(.061,.052,.041,.060),
	Vector4(.076,.054,.043,.059), Vector4(.087,.051,.040,.054),
	Vector4(.096,.040,.032,.045)]
static var throat:Mesh
static var weights:Skin
var bones:Skeleton3D
var last_q:=Quaternion.IDENTITY
var last_at:=TOP
var bridge
var spacing=Vector3.UP*.135
const Socket=preload("res://atlas/continuous_nape.gd")

static func shape():
	if throat:return throat
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in RINGS.size()-1:
		for i in 36:
			for corner in [0,1,2,1,3,2]:
				var r=RINGS[j+(corner>>1)]
				var u=(i+(corner&1))/36.
				var a=TAU*u
				var h=smoothstep(-.019,.072,r.x)
				var root=1.-smoothstep(-.016,.039,r.x)
				var skull=smoothstep(.013,.081,r.x)
				# Two diagonal tendons, narrow below the jaw, and the larynx.
				var side=cos(a)
				var front=sin(a)
				var line=exp(-pow((absf(side)-(.38+.56*h))/.16,2.))*(1.-smoothstep(.1,.62,front))
				var push=(.001+.0033*h)*line
				var p=Vector3((r.y+push)*side,r.x,(r.z if front<0. else r.w)*front+front*push)
				p.z-=.0032*exp(-pow((r.x-.007)/.013,2.)-pow(side/.36,2.))*maxf(0.,-front)
				st.set_uv(Vector2(u,inverse_lerp(-.065,.096,r.x)))
				st.set_bones(PackedInt32Array([0,1,2,0]))
				st.set_weights(PackedFloat32Array([root,1.-root-skull,skull,0.]))
				st.add_vertex(p)
	st.generate_normals()
	st.index()
	throat=st.commit()
	return throat

static func attach(head:Node3D,material:ShaderMaterial):
	var neck=new()
	neck.name="Neck"
	head.get_parent().add_child(neck)
	neck.mesh=shape()
	neck.material_override=material
	neck.position=Vector3(0.,1.42,0.)
	neck.extra_cull_margin=.13
	neck.spacing=head.position-neck.position
	head.set_meta("nape",neck)
	return neck

func fit():
	bones=Skeleton3D.new()
	bones.name="Cervical"
	add_child(bones)
	for j in 3:
		bones.add_bone(["Collar","Nape","Atlas"][j])
		if j:bones.set_bone_parent(j,j-1)
		bones.set_bone_rest(j,Transform3D(Basis.IDENTITY,[Vector3.ZERO,MID,TOP-MID][j]))
	bones.reset_bone_poses()
	if not weights:
		weights=Skin.new()
		for j in 3:weights.add_bind(j,bones.get_bone_global_rest(j).affine_inverse())
	skeleton=NodePath("Cervical")
	skin=weights

func align_head(head:Node3D):
	# Pivot under the ears. Rotating around the centre of the skull
	# leaves the back of the neck trailing behind a deep nod.
	head.position=transform*socket(head)-head.basis*Socket.PIVOT

func socket(head:Node3D)->Vector3:
	var size=head.scale
	var up=basis.transposed()*head.basis.y.normalized()
	var shift=Vector3(up.x,.0,up.z)
	var height=maxf(.0,maxf(size.z,size.y)-1.)
	var forward=shift*(0.033+.036*height)*smoothstep(.16,.93,shift.length())
	return spacing+Socket.PIVOT*size+forward+Vector3.UP*(.108*height+0.005*shift.length_squared())

func follow(head:Node3D):
	align_head(head)
	if not bones:fit()
	var pose=transform.affine_inverse()*head.transform
	var yaw=pose.basis.orthonormalized().get_rotation_quaternion()
	var end=pose*Vector3(0.,-.029,.010)
	if end.distance_squared_to(last_at)>=.000000001 or not yaw.is_equal_approx(last_q):
		last_q=yaw
		last_at=end
		var half=Quaternion.IDENTITY.slerp(yaw,.42)
		var at=MID+(end-TOP)*.29
		bones.set_bone_pose_rotation(1,half)
		bones.set_bone_pose_position(1,at)
		bones.set_bone_pose_rotation(2,half.inverse()*yaw)
		bones.set_bone_pose_position(2,half.inverse()*(end-at))
	var camera=get_viewport().get_camera_3d() if is_inside_tree() else null
	var limit=8.5 if bridge and bridge.enabled else 7.5
	if camera and head.global_position.distance_squared_to(camera.global_position)<limit*limit:
		if not bridge:bridge=preload("res://atlas/continuous_nape.gd").attach(head.get_node("Face"),self)
		bridge.follow(self,pose)
	elif bridge:bridge.disable(self)
