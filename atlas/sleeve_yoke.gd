extends RefCounted
## Move the armhole with the upper part of the coat. A second control
## carries the rounded deltoid between that seam and the rotated arm.
## Cuff and elbow bindings are kept intact, including the rolled pattern.
const SOCKET=Vector3(.175,1.318,0.)
const DEPTH=.153
const CAP_RADIUS=.078
static var bindings={}
static var pieces={}
var frame:Skeleton3D
var arm:Node3D
var side:=1.
var root:int
var cap:int
var active:=false
var lift:=.0
var span:=.0
var seam:=Transform3D.IDENTITY

static func sew(source:Mesh,slot:int)->Mesh:
	var key=[source,slot]
	if pieces.has(key):return pieces[key]
	var a=source.surface_get_arrays(0)
	var points=a[Mesh.ARRAY_VERTEX]
	var bones=a[Mesh.ARRAY_BONES]
	var weights=a[Mesh.ARRAY_WEIGHTS]
	for k in points.size():
		var p=points[k]
		if p.y<=-DEPTH:continue
		var t=smoothstep(-DEPTH,-.030,p.y)
		var fixed=smoothstep(-.065,.039,p.y)
		var b=4*k
		bones[b]=0
		bones[b+1]=slot+1
		bones[b+2]=slot
		bones[b+3]=0
		weights[b]=1.-t
		weights[b+1]=t*(1.-fixed)
		weights[b+2]=t*fixed
		weights[b+3]=.0
	a[Mesh.ARRAY_BONES]=bones
	a[Mesh.ARRAY_WEIGHTS]=weights
	var cloth=ArrayMesh.new()
	cloth.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	pieces[key]=cloth
	return cloth

static func bind(rig:Skeleton3D):
	if rig.has_meta("yoke"):return rig.get_meta("yoke")
	var carrier=rig.get_parent()
	if rig.get_child_count()==0 or not carrier.get_parent().has_node("Attire"):return null
	var yoke=new()
	yoke.frame=rig
	yoke.arm=carrier
	yoke.side=signf(carrier.position.x)
	if carrier.has_meta("sleeve_side"):yoke.side=float(carrier.get_meta("sleeve_side"))
	yoke.root=rig.add_bone("Armhole")
	yoke.cap=rig.add_bone("Deltoid")
	var slot=yoke.root
	for j in [slot,slot+1]:rig.set_bone_rest(j,Transform3D.IDENTITY)
	if not bindings.has(slot):
		var fits=Skin.new()
		for j in rig.get_bone_count():fits.add_bind(j,rig.get_bone_global_rest(j).affine_inverse())
		bindings[slot]=fits
	for child in rig.get_children():
		if not child is MeshInstance3D or not child.skin:continue
		if child.mesh.get_aabb().end.y>-.15:
			child.mesh=sew(child.mesh,slot)
			child.extra_cull_margin=.34
		child.skin=bindings[slot]
	rig.set_meta("yoke",yoke)
	return yoke

func release():
	if not active:return
	active=false
	for i in [root,cap]:frame.reset_bone_pose(i)

func pose(index:int,space:Transform3D):
	frame.set_bone_pose_position(index,space.origin)
	frame.set_bone_pose_rotation(index,space.basis.orthonormalized().get_rotation_quaternion())
	frame.set_bone_pose_scale(index,space.basis.get_scale())

func follow():
	active=true
	var suit=arm.get_parent().get_node("Attire")
	var back=suit.get_node_or_null("Drape")
	var chest=back.chest_pose if back and back.awake else Transform3D.IDENTITY
	var cloth=chest*suit.transform
	var inside=arm.transform.affine_inverse()
	seam=cloth.translated_local(SOCKET*Vector3(side,1.,1.))
	var basis=chest.basis.orthonormalized()
	var down=basis.inverse()*(-arm.basis.y.normalized())
	var angle=acos(clampf(-down.y,-1.,1.))
	lift=smoothstep(.04,1.52,angle)
	var swing=Quaternion(Vector3.DOWN,down)
	var roll=Quaternion.IDENTITY.slerp(swing,.78)
	var origin=seam.origin.lerp(arm.position,.57)
	# Keep the muscle belly from sinking below the shoulder as the cap
	# turns more slowly than the upper arm. Anchor the rim independently.
	var height=minf(.041,CAP_RADIUS*(cos(angle*.78)-cos(angle))+.004*lift)
	origin+=basis*Vector3(.007*side*lift,height,down.z*.009)
	var width=cloth.basis.get_scale().lerp(arm.scale,.58)
	width.y=arm.scale.y
	var cap_frame=Transform3D(basis*Basis(roll)*Basis.from_scale(width),origin)
	pose(root,inside*seam)
	pose(cap,inside*cap_frame)
	span=seam.origin.distance_to(arm.position)
