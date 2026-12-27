extends Skeleton3D
## The near face and the throat share one indexed shell. Keep the original
## eyes, lip split, brow and ears in head space. Replace only the underside
## of the jaw with a sweep ending inside the collar in chest space.
const SIDES=96
const STRIDE=97
const RIM=12
const HEIGHT=.135
const SEGMENTS=10
const PIVOT=Vector3(0.,-.066,0.)
static var shaped={}
static var binding:Skin
var normal:Mesh
var surface:Mesh
var original_layers:int
var original_margin:float
var original_rig:NodePath
var enabled=false
var latest:=Transform3D.IDENTITY

static func interpolate_column(base:PackedVector3Array,i:int,j:int,y:float)->Vector3:
	var index=j*STRIDE+i
	while base[index+STRIDE].y<y:index+=STRIDE
	var a=base[index]
	var b=base[index+STRIDE]
	return a.lerp(b,clampf(inverse_lerp(a.y,b.y,y),0.,1.))

static func tailor(source:Mesh):
	if shaped.has(source):return shaped[source]
	var a=source.surface_get_arrays(0)
	var base=a[Mesh.ARRAY_VERTEX]
	var p=base.duplicate()
	var uv2=a[Mesh.ARRAY_TEX_UV2]
	var normals=a[Mesh.ARRAY_NORMAL]
	var joints=PackedInt32Array()
	var weights=PackedFloat32Array()
	joints.resize(base.size()*4)
	weights.resize(base.size()*4)
	for k in base.size():weights[k*4]=1.
	var rim_y=base[RIM*STRIDE].y
	for i in STRIDE:
		var angle=TAU*(i%SIDES)/SIDES
		var side=cos(angle)
		var back=sin(angle)
		var front=smoothstep(.12,.78,-back)
		var rise=(1.-front)*lerp(.037,.029,smoothstep(.0,.88,back))
		for j in range(RIM,41):
			var k=j*STRIDE+i
			var y=base[k].y
			if y>=-.023 or rise==.0:break
			var amount=clampf(inverse_lerp(-.023,rim_y,y),.0,1.)
			p[k]=interpolate_column(base,i,j,y+rise*amount*amount)
		var top=p[RIM*STRIDE+i]
		var bottom=Vector3(side*.053,-.190,back*.048)
		var lower=Vector3(side*.043,-.151,back*(.054 if back>.0 else .043))
		var throat=Vector3(side*.050,lerpf(-.106,-.111,front),back*(.055 if back>.0 else .030))
		for j in RIM:
			var k=j*STRIDE+i
			var u=j/float(RIM)
			var at=bottom.bezier_interpolate(lower,throat,top,u)
			var sternum=absf(side)-(.37+.58*u)
			var tendon=exp(-pow(sternum/.17,2.))*(1.-smoothstep(.08,.54,back))
			var adams=exp(-pow((u-.57)/.083,2.)-pow(side/.34,2.))*maxf(.0,-back)
			at+=Vector3(side,0.,back)*.0037*tendon*sin(PI*u)
			at.z-=.0029*adams
			p[k]=at
			var lengthwise=clampf(inverse_lerp(top.y,-.169,at.y),.0,1.)
			# Weight down each meridian starting under its own jawline.
			# The short back of the neck unwinds earlier than the larynx.
			var unload=lengthwise*(1.-lengthwise)*smoothstep(-.77,.48,back)
			var layer=(lengthwise+0.55*unload)*SEGMENTS
			var sub=mini(SEGMENTS-1,floori(layer))
			joints[k*4]=sub+1 if sub else 0
			joints[k*4+1]=sub+2
			weights[k*4]=1.-(layer-sub)
			weights[k*4+1]=layer-sub
			uv2[k]=Vector2(1.,u-1.)
	for j in 35:
		for i in STRIDE:
			var k=j*STRIDE+i
			if j>RIM and p[k]==base[k] and p[k-STRIDE]==base[k-STRIDE]:continue
			var vertical=p[k+STRIDE]-p[maxi(0,j-1)*STRIDE+i]
			var across=p[j*STRIDE+(i+1)%SIDES]-p[j*STRIDE+posmod(i-1,SIDES)]
			normals[k]=vertical.cross(across).normalized()
	a[Mesh.ARRAY_VERTEX]=p
	a[Mesh.ARRAY_NORMAL]=normals
	a[Mesh.ARRAY_TEX_UV2]=uv2
	a[Mesh.ARRAY_BONES]=joints
	a[Mesh.ARRAY_WEIGHTS]=weights
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	shaped[source]=mesh
	return mesh

static func attach(face:MeshInstance3D,neck):
	if face.has_meta("continuous_nape"):return face.get_meta("continuous_nape")
	var rig=new()
	rig.name="NapeSurface"
	face.add_child(rig)
	rig.normal=face.mesh
	rig.surface=tailor(face.mesh)
	rig.original_layers=neck.layers
	rig.original_margin=face.extra_cull_margin
	rig.original_rig=face.skeleton
	for id in ["Skull","Unscale"]:rig.add_bone(id)
	for i in range(1,SEGMENTS+1):
		rig.add_bone("Cervical%d"%i)
		rig.set_bone_parent(i+1,1)
	rig.reset_bone_poses()
	if not binding:
		binding=Skin.new()
		for j in rig.get_bone_count():binding.add_bind(j,rig.get_bone_global_rest(j).affine_inverse())
	face.set_meta("continuous_nape",rig)
	return rig

func disable(neck):
	if not enabled:return
	enabled=false
	var face=get_parent()
	face.skeleton=original_rig
	face.extra_cull_margin=original_margin
	face.skin=null
	face.mesh=normal
	neck.layers=original_layers

func follow(neck,pose:Transform3D):
	var face=get_parent()
	if not enabled:
		face.mesh=surface
		face.skeleton=NodePath("NapeSurface")
		face.skin=binding
		face.extra_cull_margin=.13
		enabled=true
		neck.layers=0
	elif latest.is_equal_approx(pose):return
	latest=pose
	# Factor out nonuniform head widths before inverting the attachment.
	# The collar stays in the frame of the upper coat even on a deep turn.
	var scale=pose.basis.get_scale()
	set_bone_pose_scale(1,Vector3.ONE/scale)
	var turn=pose.basis.orthonormalized().transposed().get_rotation_quaternion()
	var pivot=scale*PIVOT
	# Separate axial twist from tilt. The skin under the ear follows
	# the jaw a little longer during a sideways glance than a nod.
	var spin=Quaternion(.0,turn.y,.0,turn.w)
	spin=spin.normalized() if spin.length_squared()>1e-9 else Quaternion.IDENTITY
	var bend=turn*spin.inverse()
	var travel=turn*(Vector3.UP*HEIGHT-pose.origin+PIVOT)-pivot
	for i in range(1,SEGMENTS+1):
		var f=i/float(SEGMENTS)
		var release=f-.22*f*(1.-f)
		var rot=Quaternion.IDENTITY.slerp(bend,f)*Quaternion.IDENTITY.slerp(spin,release)
		var width=scale.lerp(Vector3.ONE,f)
		set_bone_pose_rotation(i+1,rot)
		set_bone_pose_position(i+1,pivot+travel*f-rot*(PIVOT*width))
		set_bone_pose_scale(i+1,width)
