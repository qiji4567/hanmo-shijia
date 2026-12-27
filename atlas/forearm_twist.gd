extends Skeleton3D
## Progressive pronation between the original elbow and the hand.
## The near-end joint is fixed. The distal joint shares the palm frame.
const REACH=.221
const FRACTIONS=[.0,.24,.46,.63,.76,.85,.925,1.]
const RINGS=[
	Vector3(.027,.015,.030),Vector3(.033,.101,.036),Vector3(.039,.177,.043),
	Vector3(.042,.268,.044),Vector3(.041,.36,.043),Vector3(.038,.49,.037),
	Vector3(.034,.63,.032),Vector3(.030,.71,.028),Vector3(.027,.79,.024),
	Vector3(.025,.85,.0215),Vector3(.026,.896,.022),Vector3(.026,.935,.020),
	Vector3(.024,.967,.018),Vector3(.024,.992,.0184),Vector3(.023,1.016,.017),
	Vector3(.0224,1.038,.0164)
]
static var meshes:Dictionary={}
static var binds:Skin
var previous:=Basis.IDENTITY
var wrist:Node3D
var piece:MeshInstance3D
var roll:=.0
var flex:=.0
var fresh:=true

static func build_skin(side:int):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in RINGS.size()-1:
		for k in 32:
			for q in [0,2,1,1,2,3]:
				var ring=RINGS[j+(q>>1)]
				var u=ring.y
				var h=(k+(q%2))/32.
				var a=TAU*h
				# Extensor group, tendons and the two small wrist prominences.
				var ridge=exp(-pow((u-.55)*4.6,2.))*.0025
				var tendon=exp(-pow((u-.862)*9.2,2.))*.00116
				var bump=exp(-pow((u-.907-.021*side*cos(a))*32.,2.))*.0024
				var radius=ridge*cos(3.*a-side*u*.53)+tendon*cos(7.*a)*maxf(.0,-sin(a))
				radius+=bump*pow(absf(cos(a)),5.)
				var point=Vector3((ring.x+radius)*cos(a),-REACH*u,(ring.z+radius)*sin(a))
				point.x+=side*.0042*exp(-pow((u-.354)*4.15,2.))
				var joint=0
				while joint<FRACTIONS.size()-2 and FRACTIONS[joint+1]<u:joint+=1
				var w=clampf(inverse_lerp(FRACTIONS[joint],FRACTIONS[joint+1],u),.0,1.)
				st.set_bones(PackedInt32Array([joint,joint+1,0,0]))
				st.set_weights(PackedFloat32Array([1.-w,w,.0,.0]))
				st.set_uv(Vector2(-u,h))
				st.add_vertex(point)
	st.generate_normals()
	st.index()
	return st.commit()

static func fit(hand:Node3D,side:int):
	if not hand.has_meta("forearm"):return
	var elbow=hand.get_parent()
	if elbow.has_meta("wrist_twist"):return
	var rig=new()
	rig.name="WristBlend"
	rig.wrist=hand
	rig.piece=hand.get_meta("forearm")
	elbow.add_child(rig)
	elbow.set_meta("wrist_twist",rig)
	for i in FRACTIONS.size():
		rig.add_bone("Radius_%d"%i)
		var p=Vector3.DOWN*REACH*FRACTIONS[i]
		rig.set_bone_rest(i,Transform3D(Basis.IDENTITY,p))
	rig.reset_bone_poses()
	if not binds:
		binds=Skin.new()
		for i in FRACTIONS.size():binds.add_bind(i,rig.get_bone_global_rest(i).affine_inverse())
	if not meshes.has(side):meshes[side]=build_skin(side)
	rig.piece.mesh=meshes[side]
	rig.piece.skeleton=NodePath("../WristBlend")
	rig.piece.skin=binds
	rig.piece.extra_cull_margin=.21
	rig.track()

func track():
	var frame=wrist.basis
	if not fresh and frame.is_equal_approx(previous):return
	previous=frame
	var q=frame.orthonormalized().get_rotation_quaternion()
	if q.w<.0:q=-q
	var spin=wrapf(2.*atan2(q.y,q.w),-PI,PI)
	var pronation=Quaternion(Vector3.UP,spin)
	var swing=q*pronation.inverse()
	if swing.w<.0:swing=-swing
	flex=swing.get_angle()
	# Follow a smooth roll through the cut at +/-PI during a hand-off.
	var turn=spin if fresh else roll+angle_difference(roll,spin)
	roll=turn if absf(turn)<PI*1.19 else spin
	fresh=false
	var distal=frame.get_scale()
	for i in range(1,FRACTIONS.size()):
		var u=FRACTIONS[i]
		var w=smoothstep(.765,1.,u)
		var rotation_=Quaternion.IDENTITY.slerp(swing,w)*Quaternion(Vector3.UP,roll*smoothstep(.025,.982,u))
		var center=Vector3.DOWN*REACH*u
		var bent=wrist.transform*(Vector3.UP*REACH*(1.-u))
		set_bone_pose_position(i,center.lerp(bent,.72*w))
		set_bone_pose_rotation(i,rotation_)
		set_bone_pose_scale(i,Vector3.ONE.lerp(distal,w))
