extends Skeleton3D
## A folded hand towel. Skin each ply to the same small grid so the layers
## travel together. The centre stays under the palm while the hem lags.
const Wardrobe=preload("res://atlas/wardrobe.gd")
const ACROSS=13
const DEEP=11
const HALF=Vector3(.103,0.,.078)
const HEIGHT=.012
const COMPRESS=.0019
static var model:ArrayMesh
static var binds:Skin
static var linen_finish:ShaderMaterial
var rest=PackedVector3Array()
var freedom=PackedFloat32Array()
var slack=PackedVector3Array()
var velocity=PackedVector3Array()
var last:=Vector3.INF
var previous:=Vector3.ZERO
var clock:=-INF

# Leave both edges of the towel soft while the palm and fingertips press
# the two layers against the worktop. X is across the worker's right hand.
static func margin(x:float,z:float)->float:
	var w=smoothstep(-.041,-.016,z)
	var free_end=smoothstep(.062,.078,-z)
	var free_side=smoothstep(.048+.038*w,.103,-x)
	return maxf(maxf(free_end,free_side),maxf(smoothstep(.042,.100,x),smoothstep(.048,.078,z)))

static func pad_vertex(uv:Vector2,ply:int,top:int):
	var u=uv.x*2.-1.
	var v=uv.y*2.-1.
	var corner=u*u*v*v
	var r=smoothstep(.43,1.,maxf(absf(u),absf(v)))
	var x=u*HALF.x*(1.-.053*corner)+.004*sin(v*3.+.97)*r
	var z=v*HALF.z*(1.-.061*corner)+.003*cos(6.*u+.63)*r
	var ripple=.5+.5*cos(x*221.+3.9*sin(z*27.))
	var bend=.0018*margin(x,z)*(.37+.63*ripple)
	var y=.00075+ply*.0058+top*.00545+bend
	if ply==0:
		x-=.006
		z+=.004*(1.+v*.62)
	return Vector3(x,y,z)

static func cloth():
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx=24
	var nz=20
	for ply in 2:
		for j in nz+1:
			for i in nx+1:
				var uv=Vector2(i/float(nx),j/float(nz))
				var u=uv.x*(ACROSS-1)
				var v=uv.y*(DEEP-1)
				var h=mini(floori(u),ACROSS-2)
				var k=mini(floori(v),DEEP-2)
				var a=u-h
				var b=v-k
				var start=k*ACROSS+h
				var bones=PackedInt32Array([start,start+1,start+ACROSS,start+ACROSS+1])
				var weights=PackedFloat32Array([(1.-a)*(1.-b),a*(1.-b),(1.-a)*b,a*b])
				for top in 2:
					st.set_bones(bones)
					st.set_weights(weights)
					st.set_uv(uv*Vector2(.28,.16)+Vector2(.34,.26+ply*.26))
					st.set_uv2((uv*2.-Vector2.ONE)*Vector2(HALF.x,HALF.z))
					st.add_vertex(pad_vertex(uv,ply,top))
		var line=(nx+1)*2
		for j in nz:
			for i in nx:
				var q=(ply*(nz+1)+j)*line+2*i
				for k in [0,line,2,2,line,line+2,1,3,line+1,3,line+3,line+1]:st.add_index(q+k)
				if i==0:for k in [0,1,line,line,1,line+1]:st.add_index(q+k)
				if i==nx-1:for k in [2,line+2,3,3,line+2,line+3]:st.add_index(q+k)
				if j==0:for k in [0,2,1,1,2,3]:st.add_index(q+k)
				if j==nz-1:for k in [0,1,2,1,3,2]:st.add_index(q+line+k)
	st.generate_normals()
	return st.commit()

func fit(parent:Node3D):
	name="FoldedLinen"
	parent.add_child(self)
	for j in DEEP:
		for i in ACROSS:
			var id=add_bone("Weft_%d_%d"%[i,j])
			var u=i*2./(ACROSS-1)-1.
			var v=j*2./(DEEP-1)-1.
			var origin=Vector3(u*HALF.x,0.,v*HALF.z)
			set_bone_rest(id,Transform3D(Basis.IDENTITY,origin))
			rest.append(origin)
			freedom.append(margin(origin.x,origin.z))
			slack.append(Vector3.ZERO)
			velocity.append(Vector3.ZERO)
	reset_bone_poses()
	if not model:
		model=cloth()
		binds=Skin.new()
		for i in rest.size():binds.add_bind(i,get_bone_global_rest(i).affine_inverse())
	if not linen_finish:
		linen_finish=ShaderMaterial.new()
		linen_finish.shader=preload("res://atlas/linen_wipe.gdshader")
		linen_finish.set_shader_parameter("flax",preload("res://atlas/surfaces/ramie.jpg"))
	var linen=Wardrobe.mesh_part(self,model,linen_finish)
	linen.name="Linen"
	linen.skin=binds
	linen.skeleton=NodePath("..")
	linen.extra_cull_margin=.12

func rub(target:Vector3,angle:float,t:float,pressure:=.0):
	var dt=t-clock
	var reset=not visible or dt>.20 or dt<.0 or not last.is_finite() or last.distance_squared_to(target)>.09
	visible=true
	position=target
	rotation.y=angle
	if not reset and dt<.00001:return
	var force=Vector3.ZERO
	if reset:
		slack.fill(Vector3.ZERO)
		velocity.fill(Vector3.ZERO)
		previous=Vector3.ZERO
	else:
		var speed=(target-last)/dt
		force=basis.inverse()*(-speed*6.5-(speed-previous).limit_length(dt*3.8)/dt)
		previous=speed
	var steps=1 if reset else ceili(dt*90.)
	var h=.0 if reset else dt/steps
	for i in rest.size():
		var d=slack[i]
		var v=velocity[i]
		for k in steps:
			v+=(freedom[i]*force-d*220.-v*20.)*h
			# A fold can bunch at the edge, but must not turn the last
			# grid cell inside out onto the worker's thumb.
			d=(d+v*h).limit_length(.013*freedom[i])
		d.y=.0
		slack[i]=d
		velocity[i]=v
		var lift=clampf(-d.dot(rest[i].normalized())*.34,.0,.006)*freedom[i]
		set_bone_pose_scale(i,Vector3(1.,1.-(1.-freedom[i])*pressure*COMPRESS/HEIGHT,1.))
		set_bone_pose_position(i,rest[i]+d+Vector3.UP*lift)
	last=target
	clock=t
