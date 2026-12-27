extends RefCounted
## Local-space mass points below the elbow. A sewn edge shares the sleeve
## weights. One immutable mesh and skin per cut, simulation per nearby arm.
const N=10
const ROWS=4
const ANCHOR=.067
const WRIST=.221
static var patterns:Dictionary={}
static var skin:Skin
var rig:Skeleton3D
var elbow:Node3D
var wrist:Node3D
var pane:MeshInstance3D
var binding:MeshInstance3D
var rest:PackedVector3Array
var spans:PackedFloat32Array
var hoops:PackedFloat32Array
var positions:=PackedVector3Array()
var speeds:=PackedVector3Array()
var widths:=PackedFloat32Array()
var out:PackedVector3Array
var prev:=Vector3.INF
var velocity:=Vector3.ZERO
var last:=-INF
var active:=false
var contacts:=0
var swing:=.0
var current:=Vector3.ZERO
var on_bench:=false
var up:=Vector3.ZERO
var toward:=Vector3.ZERO
var level:=.0
var edge:=.0
var supported:=0

static func joint(row:int,i:int)->int:
	return 1 if row==0 else 2+(row-1)*N+i%N

static func tailor(source:Mesh,y0:float,length:float,cuff:bool)->ArrayMesh:
	var a=source.surface_get_arrays(0)
	var p:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var b:PackedInt32Array=a[Mesh.ARRAY_BONES] if not cuff else PackedInt32Array()
	var w:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS] if not cuff else PackedFloat32Array()
	var uv2:PackedVector2Array=a[Mesh.ARRAY_TEX_UV2]
	b.resize(4*p.size())
	w.resize(4*p.size())
	for k in p.size():
		if cuff:p[k].y+=y0
		uv2[k].x=1.25
		var v=clampf((y0-p[k].y-ANCHOR)/(length-ANCHOR),.0,1.)*ROWS
		if v<=.0:continue
		var u=fposmod(atan2(p[k].z,p[k].x)/TAU,1.)*N
		var row=mini(ROWS-1,floori(v))
		var slot=floori(u)
		var x=u-slot
		var y=v-row
		for corner in 4:
			b[4*k+corner]=joint(row+(corner>>1),slot+(corner&1))
			w[4*k+corner]=(x if corner&1 else 1.-x)*(y if corner>1 else 1.-y)
		# The simulated part is already pushed by the local wind.
		uv2[k].y*=1.-smoothstep(.0,.68,v/ROWS)
	a[Mesh.ARRAY_VERTEX]=p
	a[Mesh.ARRAY_BONES]=b
	a[Mesh.ARRAY_WEIGHTS]=w
	a[Mesh.ARRAY_TEX_UV2]=uv2
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	return mesh

static func pattern(source:Mesh,trim:Mesh,y0:float):
	if patterns.has(source):return patterns[source]
	var points=source.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var length=y0-source.get_aabb().position.y
	var outer=PackedVector3Array()
	var base=PackedVector3Array()
	var radial=PackedFloat32Array()
	var down=PackedFloat32Array()
	var hoop=PackedFloat32Array()
	for j in ROWS+1:
		var y=-lerpf(ANCHOR,length,j/float(ROWS))
		for i in N:
			var a=TAU*i/N
			var axis=Vector3(cos(a),.0,sin(a))
			outer.append(axis)
			var closest=INF
			var radius=.060
			for point in points:
				if point.y>y0-.044:continue
				var offset=Vector3(point.x,.0,point.z)
				var cost=absf(point.y-y0-y)+.071*(1.-axis.dot(offset.normalized()))
				if cost<closest:
					radius=offset.length()
					closest=cost
			base.append(Vector3.UP*y+axis*radius)
			radial.append(radius)
	for k in base.size():
		var next=k+1 if k%N<N-1 else k+1-N
		down.append(base[k].distance_to(base[k-N]) if k>=N else .0)
		hoop.append(base[k].distance_to(base[next]))
	patterns[source]={"base":base,"radial":radial,"out":outer,"spans":down,"hoops":hoop,
		"pane":tailor(source,y0,length,false),"trim":tailor(trim,y0,length,true)}
	return patterns[source]

static func attach(frame:Skeleton3D,end:Node3D):
	if frame.has_meta("fall"):return frame.get_meta("fall")
	var rim=end.get_node_or_null("Attire")
	if not rim or not rim.get_child_count() or not frame.get_child_count():return null
	var panel=frame.get_child(0)
	if end.position.y-panel.mesh.get_aabb().position.y<.16:return null # tight rolled tie
	var runner=new()
	runner.rig=frame
	runner.elbow=end
	runner.wrist=frame.get_parent().get_meta("wrist")
	runner.pane=panel
	runner.binding=rim.get_child(0)
	runner.mount()
	frame.set_meta("fall",runner)
	return runner

func mount():
	var y0=elbow.position.y
	var pattern_data=pattern(pane.mesh,binding.mesh,y0)
	rest=pattern_data.base
	widths=pattern_data.radial
	out=pattern_data.out
	spans=pattern_data.spans
	hoops=pattern_data.hoops
	positions=rest.duplicate()
	speeds.resize(positions.size())
	for j in ROWS*N:
		var index=rig.add_bone("Fold%02d"%j)
		rig.set_bone_parent(index,1)
		rig.set_bone_rest(index,Transform3D.IDENTITY)
	if not skin:
		skin=Skin.new()
		skin.add_bind(0,Transform3D.IDENTITY)
		for j in 1+N*ROWS:
			skin.add_bind(1+j,Transform3D(Basis.IDENTITY,Vector3.DOWN*y0))
	pane.mesh=pattern_data.pane
	binding.reparent(rig,false)
	binding.name="Cuff"
	binding.mesh=pattern_data.trim
	for piece in [pane,binding]:
		piece.skin=skin
		piece.skeleton=NodePath("..")
		piece.extra_cull_margin=.32

func release():
	if not active:return
	active=false
	last=-INF
	prev=Vector3.INF
	for j in ROWS*N:
		rig.set_bone_pose_position(j+2,Vector3.ZERO)
		rig.set_bone_pose_rotation(j+2,Quaternion.IDENTITY)

func relax(a:int,b:int,limit:float,fixed:bool):
	var d=positions[b]-positions[a]
	var length=d.length()
	if length<.0001:return
	var correction=d*(1.-limit/length)
	if fixed:
		positions[b]-=correction*.84
	else:
		positions[a]+=correction*.38
		positions[b]-=correction*.38

func constrain(i:int,palm:Vector3):
	var point=positions[i]
	var w=(i/N)/float(ROWS)
	var local=rest[i]
	var drop=(point-local).limit_length(.009+w*minf(.069,widths[i]*.69))
	point=local+drop
	point.y=local.y+clampf(drop.y,-.006*w,.036*w)
	# Capsule for the forearm and a second one following the flexed palm.
	var along=clampf(-point.y/WRIST,.0,1.)
	# A vertex between two spokes lies inside the cage by up to several
	# millimetres. Leave room for that chord, the cloth fold and the seam.
	var radius=lerpf(.054,.0385,smoothstep(.24,.84,along))
	var away=Vector3(point.x,0.,point.z)
	if away.length_squared()<radius*radius:
		point+=away.normalized()*(radius-away.length())
		contacts+=1
	var h=point+Vector3.UP*WRIST
	var near=h-palm*clampf(h.dot(palm)/maxf(.00001,palm.length_squared()),.0,1.)
	if near.length_squared()<.041*.041:
		point+=near.normalized()*(.041-near.length())
		contacts+=1
	if on_bench:
		# When the palm is planted, slide the cuff back up the forearm.
		# A straight projection onto the board can pinch cloth into skin.
		var depth=level-up.dot(point)
		var over=toward.dot(point)-edge
		if depth>.0 and over>-.038:
			var press=depth*smoothstep(-.038,-.016,over)
			var slide=minf(.084*w,press*.72/maxf(.42,up.y))
			point.y+=slide
			point+=up*maxf(.0,press-slide*up.y)
			# Retain the inside radius as the cuff gathers on the thicker
			# part of the arm. Offset along the shaft to preserve height.
			var rim=Vector3(point.x,0.,point.z)
			var width=lerpf(.058,.042,smoothstep(.24,.84,-point.y/WRIST))
			if rim.length_squared()<width*width:
				var expand=rim.normalized()*(width-rim.length())
				point+=expand
				point.y+=maxf(.0,-expand.dot(up)/maxf(.32,up.y))
			supported+=1
	positions[i]=point

func solve(dt:float,gravity:Vector3,palm:Vector3,wet:float):
	var before=positions.duplicate()
	var damp=exp(-dt*(9.+6.*wet))
	for k in range(N,positions.size()):
		var u=(k/N)/float(ROWS)
		var loose=smoothstep(.043,.112,widths[k])
		var tension=lerpf(360.,141.,loose)*(1.38-.51*u)
		var speed=(speeds[k]+dt*(gravity-(positions[k]-rest[k])*tension))*damp
		positions[k]+=speed.limit_length(.94)*dt
	for pass_id in 2:
		for k in range(N,positions.size()):
			var next=k+1 if k%N<N-1 else k+1-N
			relax(k-N,k,spans[k],k<N*2)
			relax(k,next,hoops[k],false)
			constrain(k,palm)
	for k in range(N,positions.size()):
		speeds[k]=(positions[k]-before[k])/dt

func advance(t:float,wind:Vector2,wet:float,top:=Vector4.ZERO):
	if t==last:return
	var position=elbow.to_global(Vector3.DOWN*.19)
	var dt=t-last
	var reset=not active or dt<=.0 or dt>.145 or not prev.is_finite() or position.distance_squared_to(prev)>.34*.34
	var frame=elbow.global_basis.orthonormalized().transposed()
	on_bench=top!=Vector4.ZERO
	supported=0
	if on_bench:
		var direction=Vector3(top.x,.0,top.y)
		var anchor=elbow.global_position
		# Height and build vary independently. Transform the two planes
		# with the entire basis, including the resident's nonuniform scale.
		var covectors=elbow.global_basis.transposed()
		toward=covectors*direction
		up=covectors*Vector3.UP
		level=(top.w-anchor.y+.0132)/up.length()
		edge=(top.z-anchor.dot(direction))/toward.length()
		toward=toward.normalized()
		up=up.normalized()
	var velocity_now=Vector3.ZERO if reset else (position-prev)/dt
	var acceleration=Vector3.ZERO if reset else ((velocity_now-velocity)/dt).limit_length(26.)
	var gust=Vector3(wind.x,.0,wind.y).limit_length(8.)*(.39+.13*sin(t*3.+position.z))
	var pull=frame*(Vector3.DOWN*9.81+gust*(1.-.7*wet)-.53*acceleration)
	if pull.y<0.:pull.y*=.39
	var palm=wrist.basis*Vector3.DOWN*.082
	contacts=0
	if reset:
		positions=rest.duplicate()
		speeds.fill(Vector3.ZERO)
		for j in 5:solve(1./60.,pull,palm,wet)
	else:
		var steps=clampi(ceili(dt*48.-.00001),1,6)
		for j in steps:solve(dt/steps,pull,palm,wet)
	last=t
	prev=position
	velocity=velocity_now
	active=true
	swing=.0
	current=Vector3.ZERO
	for k in range(N,positions.size()):
		var delta=positions[k]-rest[k]
		# Tilt the shading frame with the local fabric rather than sliding
		# a static normal across a bending sleeve.
		var next=k+1 if k%N<N-1 else k+1-N
		var back=k-1 if k%N!=0 else k+N-1
		var low=k+N if k<ROWS*N else k
		var tangent=positions[next]-positions[back]
		var normal=tangent.cross(positions[low]-positions[k-N]).normalized()
		var base=(rest[next]-rest[back]).cross(rest[low]-rest[k-N]).normalized()
		var q=Quaternion.IDENTITY
		if normal.dot(out[k])>.16:q=q.slerp(Quaternion(base,normal),.71)
		rig.set_bone_pose_position(2+k-N,positions[k]-q*rest[k])
		rig.set_bone_pose_rotation(2+k-N,q)
		if k>=ROWS*N:
			current+=delta/N
			swing=maxf(swing,delta.length())
