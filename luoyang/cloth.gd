extends RefCounted
## Coarse mass lattice in the actor's frame. Bilinear interpolation in the
## vertex shader transfers offsets to the embroidered edge and the main cloth.
const N=10
const ROWS=4
const H=1./60.
var rest:=PackedVector3Array()
var points:=PackedVector3Array()
var previous:=PackedVector3Array()
var down:=PackedFloat32Array()
var around:=PackedFloat32Array()
var offsets:=PackedVector3Array()
var left:=0.
var anchor:=Vector3.INF
var velocity:=Vector3.ZERO
var foot:=PackedVector3Array()
var knee:=PackedVector3Array()
var hip:=PackedVector3Array()
var leg_axes:=PackedVector3Array()
var heading:=Vector3.ZERO
var spin:=0.
var contacts:=0
var ground_hits:=0
var floor_active:=false
var floor_ring:=PackedFloat32Array()
var guard:=PackedFloat32Array()
var hem:float
var elapsed:=0.
var wind:=Vector3(1.7,0,.4)

func setup(style:int,mat:ShaderMaterial):
	hem=[.414,.126,.306,.245,.137][style]
	var waist=.129 if style in [1,4] else .155
	for k in ROWS+1:
		var u=float(k)/ROWS
		for i in N:
			var a=TAU*i/N
			rest.append(Vector3((waist+.119*pow(u,.74))*sin(a),lerpf(1.021,hem,u),(.111+.111*pow(u,1.17))*cos(a)-.006))
	points=rest.duplicate()
	previous=rest.duplicate()
	offsets.resize(rest.size())
	floor_ring.resize(N)
	guard.resize(N)
	for i in rest.size():
		down.append(rest[i].distance_to(rest[maxi(0,i-N)]))
		around.append(rest[i].distance_to(rest[i+1 if i%N<N-1 else i+1-N]))
	mat.set_shader_parameter("hem",hem)
	mat.set_shader_parameter("cloth",offsets)

func update(dt:float,world:Transform3D,pose:Node3D,mat:ShaderMaterial,bend:float,seed_value:float):
	if dt<=0.:return
	var loc=world.origin
	if anchor==Vector3.INF or loc.distance_squared_to(anchor)>1. or dt>.14:
		anchor=loc
		heading=world.basis.z.normalized()
		spin=0.
		velocity=Vector3.ZERO
		points=rest.duplicate()
		previous=rest.duplicate()
	var forward=world.basis.z.normalized()
	var omega=clampf(heading.signed_angle_to(forward,Vector3.UP)/dt,-4.,4.)
	heading=forward
	# Initial angular acceleration causes the hem to trail the belt.
	spin=lerpf(spin,omega,1.-exp(-dt*12.))
	var speed=(loc-anchor)/dt
	anchor=loc
	var inv=world.basis.orthonormalized().transposed()
	var inertial=inv*((velocity-speed)/dt).limit_length(14.)
	velocity=speed
	var eye=pose.get_viewport().get_camera_3d() if pose.is_inside_tree() else null
	var distance_sq=0.
	if eye!=null:
		var facing=loc+Vector3.UP*.94-eye.global_position
		distance_sq=facing.length_squared()
		# Leave the walking clock alone. Only suspend the fine cloth solve
		# for actors outside the view, with a margin for camera turns.
		if distance_sq>5. and -eye.global_basis.z.dot(facing)<.46*sqrt(distance_sq):
			left=0.
			return
	var distant=distance_sq>8.*8.
	left=minf(left+dt,H*5.)
	if distant and left<.049:return
	if distant:
		# One bounded step per distant update. Legs are sampled at the
		# current pose, independent of how many wind steps were skipped.
		left=H
	elif distance_sq>16.:
		left=minf(left,2.*H)
	knee.clear()
	hip.clear()
	leg_axes.clear()
	foot.clear()
	var local=world.affine_inverse()*pose.global_transform if pose.is_inside_tree() else Transform3D.IDENTITY
	for b in pose.limbs:
		hip.append(local*pose.rig.get_bone_global_pose(b+4).origin)
		knee.append(local*pose.rig.get_bone_global_pose(b+5).origin)
		foot.append(local*pose.rig.get_bone_global_pose(b+6).origin)
		leg_axes.append(hip[-1])
		leg_axes.append(knee[-1])
		leg_axes.append(foot[-1])
	mat.set_shader_parameter("leg_axes",leg_axes)
	contacts=0
	if left+1.e-8<H:
		project_ground(world,pose,mat,distance_sq)
		return
	var force=Vector3.DOWN*9.81+inertial+inv*wind*(.64+.43*sin(elapsed*2.75+seed_value))
	while left+1.e-8>=H:
		left=maxf(0.,left-H)
		elapsed+=H
		advance(force,bend,1 if distant else (2 if distance_sq>16. else 3))
	project_ground(world,pose,mat,distance_sq)
	for i in range(N,points.size()):
		var p=points[i]
		if pose.seated>0.:
			# The rear panel is caught by the cushion. The front travels out
			# over the thighs and folds down at the knees. Keep the moving
			# lattice alive underneath so its velocity survives standing up.
			var s=float(i/N)/ROWS
			var az=TAU*(i%N)/N
			var turn=smoothstep(.0,.58,s)
			var front=smoothstep(-.32,.6,cos(az))
			var fall=smoothstep(.47,1.,s)
			var rear_z=-.116-.057*turn-.104*fall
			var front_z=.111+.393*turn-.045*fall
			var depth=lerpf(rear_z,front_z,.5+.5*cos(az))
			var side=(.148+.103*turn+.016*fall)*sin(az)
			var drop=lerpf(.194-.039*fall,(.572-hem*.78)*fall,front)
			var y=1.021-drop-.028*turn+.03*front*sin(PI*s)
			var slack=clampf(p.x-rest[i].x,-.04,.04)*.46*s
			var lap=Vector3(side+slack,y,depth)
			if depth<.09 and absf(side)<.248:lap.y=maxf(lap.y,.811)
			p=p.lerp(lap,pose.seated)
			p.y=maxf(p.y,local.origin.y+.034)
		if pose.kneel>0.:
			# Shape the free cloth over the folded thighs at render time.
			# Keep the running simulation intact so rising never adds an impulse.
			var u=floorf(float(i)/N)/ROWS
			var a=TAU*(i%N)/N
			var lap=Vector3((.158+.126*u)*sin(a),lerpf(1.021,.681,u)+.039*sin(PI*u),(.114+.263*u)*cos(a)+.165*u)
			p=p.lerp(lap,pose.kneel)
			p.y=maxf(p.y,local.origin.y+.023)
		offsets[i]=p-rest[i]
	mat.set_shader_parameter("cloth",offsets)

func project_ground(world:Transform3D,pose,mat:ShaderMaterial,dist2:float):
	if dist2>121. or not pose.ground_height.is_valid() or (pose.kneel<=0. and not pose.uneven_ground and pose.grade.length_squared()<.003):
		if floor_active:
			mat.set_shader_parameter("raised_ground",false)
			floor_active=false
		return
	if not floor_active:mat.set_shader_parameter("raised_ground",true)
	floor_active=true
	var scale_y=maxf(world.basis.y.y,.1)
	for j in N:
		var i=N*ROWS+j
		var pos=world*points[i]
		var height:float=pose.ground_height.call(pos.x,pos.z)
		floor_ring[j]=points[i].y+(height+.022-pos.y)/scale_y
	for j in N:
		var i=N*ROWS+j
		var p=points[i]
		# Reserve room for the fine folds between adjacent particles.
		var adjacent=maxf(floor_ring[(j+1)%N],floor_ring[(j+N-1)%N])
		guard[j]=maxf(floor_ring[j],lerpf(floor_ring[j],adjacent,.24))
		if p.y<guard[j]:
			ground_hits+=1
			var slip=(p-previous[i])*.58
			p.y=guard[j]
			previous[i]=p-Vector3(slip.x,maxf(0.,slip.y),slip.z)
			points[i]=p
			offsets[i]=p-rest[i]
	mat.set_shader_parameter("floor_ring",guard)

func advance(force:Vector3,bend:float,iterations:int):
	for i in range(N,points.size()):
		var p=points[i]
		var delta=(p-previous[i])*.923
		previous[i]=p
		var expect=rest[i]+Vector3(0,.21,.345)*bend*(1.-rest[i].y)
		var pull=(expect-p)*103.
		# Fold memory resists collapsing the tube onto the calves.
		pull.x*=2.45
		pull+=Vector3(-p.z,0.,p.x)*spin*(2.+12.*(1.-rest[i].y))
		points[i]=p+delta+(force+pull)*H*H
	for iteration in iterations:
		for i in range(N,points.size()):
			var p=points[i]
			var d=p-points[i-N]
			var diff=d*(1.-down[i]/maxf(.0001,d.length()))
			if i<2*N:p-=diff*.94
			else:
				p-=diff*.47
				points[i-N]+=diff*.47
			var j=i+1 if i%N<N-1 else i+1-N
			d=p-points[j]
			diff=d*(1.-around[i]/maxf(.0001,d.length()))*.32
			p-=diff
			points[j]+=diff
			points[i]=p
		# Project after all neighbour constraints. Later links must not
		# push an already-corrected particle back through a leg.
		for i in range(N,points.size()):
			var p=points[i]
			var facing=signf(rest[i].z)
			var extent=absf(rest[i].z)*.79
			for leg in 2:
				var joint=knee[leg]
				var thigh=Geometry3D.get_closest_point_to_segment(p,hip[leg],joint)
				var shin=Geometry3D.get_closest_point_to_segment(p,joint,foot[leg])
				var upper=p.distance_squared_to(thigh)<p.distance_squared_to(shin)
				var at=thigh if upper else shin
				var delta=p-at
				var radius=.124 if upper else .113
				var len_sq=delta.length_squared()
				if len_sq<radius*radius:
					var normal=delta.normalized() if len_sq>.000001 else Vector3(0.,0.,facing)
					p=at+normal*radius
					contacts+=1
					# Absorb inward normal velocity, retain tangential slip.
					var velocity_in=(p-previous[i]).dot(normal)
					if velocity_in<0.:previous[i]+=normal*velocity_in
				extent=maxf(extent,(at.z*facing+radius)*(1.-smoothstep(.058,.213,absf(p.x-at.x))))
			if absf(rest[i].z)>.08:p.z=facing*maxf(p.z*facing,extent)
			p.y=maxf(p.y,.057+.23*bend)
			points[i]=p
