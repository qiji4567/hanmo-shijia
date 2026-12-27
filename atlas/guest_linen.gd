extends Skeleton3D
## A reusable guest towel. The hands pin only the corners. The rest is
## advanced with gravity and short length, shear and bending constraints.
const W=preload("res://atlas/wardrobe.gd")
const WIDTH=.475
const DROP=.316
const NX=9
const NZ=7
const STEP=1./90.
static var shared:ArrayMesh
static var trim:ArrayMesh
static var binds:Skin
var points=PackedVector3Array()
var prior=PackedVector3Array()
var edges=PackedInt32Array()
var lengths=PackedFloat32Array()
var stiffness=PackedFloat32Array()
var clock:=-INF
var last=[Vector3.ZERO,Vector3.ZERO]
var contact:=0
var lip:=.0
var top:=.0
var sag:=0.

static func sew(border:bool):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count_x=(NX-1)*5
	var count_z=(NZ-1)*5
	for j in count_z+1:
		for i in count_x+1:
			var u=i/float(count_x)
			var v=j/float(count_z)
			var rx=u*(NX-1)
			var rz=v*(NZ-1)
			var x=mini(floori(rx),NX-2)
			var z=mini(floori(rz),NZ-2)
			var bx=rx-x
			var bz=rz-z
			var k=z*NX+x
			st.set_bones(PackedInt32Array([k,k+1,k+NX,k+NX+1]))
			st.set_weights(PackedFloat32Array([(1.-bx)*(1.-bz),bx*(1.-bz),(1.-bx)*bz,bx*bz]))
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(.33*u,.51-.317*v))
			st.set_uv2(Vector2(1.,.0))
			var hem=minf(minf(u,1.-u),minf(v,1.-v))
			var fold=.0013*sin(u*TAU*6.4+v*3.7)*sin(v*PI)
			fold+=.0015*exp(-hem*35.)*sin((u+v)*TAU*7.)
			st.add_vertex(Vector3((u-.5)*WIDTH,fold,-v*DROP))
	var stride=count_x+1
	for j in count_z:
		for i in count_x:
			var edge=mini(mini(i,count_x-1-i),mini(j,count_z-1-j))
			if border!=(edge==0 or j==count_z-4):continue
			var at=j*stride+i
			for k in [0,stride,1,1,stride,stride+1]:st.add_index(at+k)
	return st.commit()

func edge(a:int,b:int,rigidity:float):
	edges.append(a)
	edges.append(b)
	lengths.append(get_bone_rest(a).origin.distance_to(get_bone_rest(b).origin))
	stiffness.append(rigidity)

func fit(actor:Node3D):
	name="GuestLinen"
	actor.add_child(self)
	for j in NZ:
		for i in NX:
			var b=add_bone("Fold_%d_%d"%[j,i])
			var p=Vector3((i/float(NX-1)-.5)*WIDTH,.0,-j*DROP/(NZ-1))
			set_bone_rest(b,Transform3D(Basis.IDENTITY,p))
			points.append(p)
			prior.append(p)
			if i:edge(b-1,b,.97)
			if j:edge(b-NX,b,.98)
			if i and j:
				edge(b-NX-1,b,.47)
				edge(b-1,b-NX,.47)
			if i>=2:edge(b-2,b,.21)
			if j>=2:edge(b-NX*2,b,.16)
	reset_bone_poses()
	if not shared:
		shared=sew(false)
		trim=sew(true)
		binds=Skin.new()
		for i in points.size():binds.add_bind(i,get_bone_global_rest(i).affine_inverse())
	for j in 2:
		var panel=W.mesh_part(self,shared if j==0 else trim,W.dyed_cloth(7 if j==0 else 0,0))
		panel.name="Flax" if j==0 else "Selvage"
		panel.skin=binds
		panel.skeleton=NodePath("..")
		panel.extra_cull_margin=1.83
	hide()

func lay(a:Vector3,b:Vector3):
	for j in NZ:
		for i in NX:
			var u=i/float(NX-1)
			var k=j*NX+i
			var p=a.lerp(b,u)+Vector3.FORWARD*(j*DROP/(NZ-1))
			p.y=top+.0046+.0067*(.5+.5*cos(TAU*3.*u+.37*j))
			points[k]=p
			prior[k]=p

func constrain(a:Vector3,b:Vector3,held:bool):
	var count=lengths.size()
	for pass_index in 5:
		var reverse=(pass_index&1)==1
		for k in count:
			var link=count-1-k if reverse else k
			var i=edges[link*2]
			var j=edges[link*2+1]
			var vi=points[i]
			var vj=points[j]
			var d=vj-vi
			var distance=d.length()
			if distance<.00001:continue
			var pin_i=held and (i==0 or i==NX-1)
			var pin_j=held and (j==0 or j==NX-1)
			var shift=d*((distance-lengths[link])/distance*stiffness[link])
			if not pin_i:points[i]=vi+shift*(1. if pin_j else .5)
			if not pin_j:points[j]=vj-shift*(1. if pin_i else .5)
		if held:
			points[0]=a
			points[NX-1]=b
		# Only the top and front of this worktop can touch the towel.
		# The cloth can drape over the edge but must not cut through it.
		for i in points.size():
			var p=points[i]
			if p.y<top+.004 and p.z<lip+.004:
				if prior[i].y<top-.003 and prior[i].z>=lip:
					p.z=lip+.004
				else:
					p.y=top+.004
				points[i]=p
			elif p.z>-.252:
				p.z=-.252
				points[i]=p

func integrate_cloth(a:Vector3,b:Vector3,held:bool,dt:float):
	for i in points.size():
		var p=points[i]
		var velocity=(p-prior[i])*exp(-2.8*dt)
		var on_table=p.y<top+.00425 and p.z<lip
		if on_table:
			velocity.x*=.66
			velocity.z*=.66
			velocity.y=maxf(.0,velocity.y)
		prior[i]=p
		points[i]=p+velocity.limit_length(3.*dt)+Vector3.DOWN*(9.81*dt*dt)
	if held:
		points[0]=a
		points[NX-1]=b
	constrain(a,b,held)

func drape(a:Vector3,b:Vector3,held:bool,t:float):
	var dt=t-clock
	if not visible or dt<.0 or dt>.18:
		lay(a,b)
		if held and a.y>top+.05:
			# Re-entering on a lift must not start from a flat hanging sheet
			# on the floor. Reconstruct a taut leading edge and a loose catenary.
			for i in points.size():
				var row=floori(i/float(NX))
				var u=(i%NX)/float(NX-1)
				var p=a.lerp(b,u)+Vector3.DOWN*(row*DROP/(NZ-1)+.053*sin(PI*u))
				p.y=maxf(top+.004,p.y)
				p.z-=.027*sin(PI*u*3.)+.018*row
				points[i]=p
				prior[i]=p
		constrain(a,b,held)
		prior=points.duplicate()
		show()
	elif dt>.00001:
		var n=ceili(dt/STEP)
		for k in n:
			var f=(k+1.)/n
			integrate_cloth(last[0].lerp(a,f),last[1].lerp(b,f),held,dt/n)
	last[0]=a
	last[1]=b
	clock=t
	contact=0
	sag=(points[0].y+points[NX-1].y)*.5-points[NX>>1].y
	for j in NZ:
		for i in NX:
			var k=j*NX+i
			var p=points[k]
			if p.y<=top+.0045 and p.z<lip:contact+=1
			var right=points[j*NX+mini(i+1,NX-1)]-points[j*NX+maxi(i-1,0)]
			var near=points[maxi(j-1,0)*NX+i]-points[mini(j+1,NZ-1)*NX+i]
			var normal=near.cross(right)
			set_bone_pose_position(k,p)
			if normal.length_squared()>.0000000001:
				var x=right.normalized()
				var y=normal.normalized()
				var aim=Basis(x,y,x.cross(y)).get_rotation_quaternion()
				# Contact normals flatten over one cell. Without this the
				# weighted tangent can bow below an otherwise valid support.
				if p.z<lip+.028:
					var release=smoothstep(.008,.073,p.y-top)
					aim=Quaternion.IDENTITY.slerp(aim,release)
				set_bone_pose_rotation(k,aim)
