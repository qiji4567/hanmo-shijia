extends RefCounted
## Keep the citizen's existing shoes, body measurements, outfit and UVs.
## One set of weighted trouser and shoe surfaces is shared by every district.
const HIP=Vector3(0.,.10,0.)
const UPPER=.365
const LOWER=.305
const ANKLE=.080
const BALL=Vector3(0.,-.059,-.096)
const STEP=.465
const CONTACT=1.08
const DOWN=Vector3.DOWN
static var bindings:Skin
static var pants:ArrayMesh
static var shoes:ArrayMesh
var rigs:Array[Skeleton3D]=[]
var plants=[Vector3.INF,Vector3.INF]
var last_step=[2.,2.]
var phase:=0.
var previous:=Vector3.INF
var clock:=-INF
var yaw:=0.
var strength:=0.
var neutral=[]
var attire:Node3D
var drape:Skeleton3D
var enabled:=false
var contacts=0
var restarts=0
var max_reach=0.
var head:Node3D
var neck:Node3D
var torso:Node3D
var anticipation:=0.
var turning:=0.
var focus:=0.
var load_bias:=false
var controlled:=false
var travel_twist:=0.
var reply_twist:=0.
# A stationary job may load the hips and bend the spine independently.
# Its feet still go through the same floor and two-link IK as walking.
var work_shift:=Vector3.ZERO
var work_bend:=Vector3.ZERO
var work_stance:=Vector2.ZERO
var sprint:=0.
var contact:=CONTACT
var step_length:=STEP
var body_offset:=Vector3.ZERO
var character_phase:=0.
var free_curls=[]
var cloth_legs:Array[MeshInstance3D]=[]
var knee_pressure=[0.,0.]
var ankle_pressure=[0.,0.]
var support_y=[0.,0.]
var ground_shade


static func tailor(source:Mesh,shoe:bool,folds:=false)->ArrayMesh:
	var mesh=ArrayMesh.new()
	var a=[]
	var shapes:Array[Array]=[]
	if folds:
		var panels=preload("res://atlas/trouser_folds.gd").geometry(mesh)
		a=panels[0]
		shapes=panels[1]
	else:a=source.surface_get_arrays(0)
	var vertices:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var bones=PackedInt32Array()
	var weights=PackedFloat32Array()
	bones.resize(vertices.size()*4)
	weights.resize(vertices.size()*4)
	for i in vertices.size():
		var y=vertices[i].y
		var lower=1. if shoe else 1.-smoothstep(-.353,-.176,y)
		var foot=1.-smoothstep(-.573,-.515,y) if shoe else 0.
		bones[4*i+1]=1
		bones[4*i+2]=2
		weights[4*i]=1.-lower
		weights[4*i+1]=lower-foot
		var forefoot=foot*(1.-smoothstep(-.102,-.069,vertices[i].z))
		bones[4*i+3]=3
		weights[4*i+2]=foot-forefoot
		weights[4*i+3]=forefoot
	a[Mesh.ARRAY_BONES]=bones
	a[Mesh.ARRAY_WEIGHTS]=weights
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,shapes)
	return mesh

static func mount(leg:Node3D)->Skeleton3D:
	var rig=Skeleton3D.new()
	rig.name="Stride"
	var rest=[HIP,DOWN*UPPER,DOWN*LOWER,BALL]
	for i in rest.size():
		rig.add_bone(["Thigh","Knee","Ankle","Ball"][i])
		if i>0:rig.set_bone_parent(i,i-1)
		rig.set_bone_rest(i,Transform3D(Basis.IDENTITY,rest[i]))
	rig.reset_bone_poses()
	leg.add_child(rig)
	if not bindings:
		bindings=Skin.new()
		for i in rest.size():bindings.add_bind(i,rig.get_bone_global_rest(i).affine_inverse())
	var trousers=leg.get_node("Trousers")
	var boot=leg.get_node("ClothShoe")
	if not pants:pants=tailor(trousers.mesh,false,true)
	if not shoes:shoes=tailor(boot.mesh,true)
	trousers.mesh=pants
	boot.mesh=shoes
	for piece in [trousers,boot]:
		piece.skin=bindings
		piece.skeleton=NodePath("../Stride")
		piece.extra_cull_margin=.44
	return rig

func fit(row:Array):
	var actor=row[0]
	for leg in row[3]:
		rigs.append(mount(leg))
		cloth_legs.append(leg.get_node("Trousers"))
	head=actor.get_node_or_null("Head")
	neck=actor.get_node_or_null("Neck")
	torso=actor.get_node_or_null("Torso")
	load_bias=row.size()>5 and row[5]=="脚夫"
	character_phase=float(actor.get_meta("resident_index",0))*2.398
	for j in 2:
		var wrist=row[4][j].get_meta("wrist")
		free_curls.append(preload("res://atlas/resident_fingers.gd").fit(wrist,2*j-1))
	attire=actor.get_node("Attire")
	ground_shade=actor.get_node_or_null("SoleOcclusion")
	if not ground_shade:
		ground_shade=preload("res://atlas/foot_shade.gd").new()
		ground_shade.fit(actor)
	for node in actor.get_children():
		if node is Node3D and node not in row[3] and node!=attire and node!=ground_shade:
			neutral.append([node,node.position])

func relax():
	if not enabled:return
	enabled=false
	if is_instance_valid(ground_shade):ground_shade.hide()
	for digits in free_curls:digits.close(0.)
	if head:head.rotation.z=0.
	if neck:neck.rotation=Vector3.ZERO
	if torso:torso.rotation=Vector3.ZERO
	anticipation=0.
	turning=0.
	focus=0.
	sprint=0.
	contact=CONTACT
	step_length=STEP
	reply_twist=0.
	work_shift=Vector3.ZERO
	work_bend=Vector3.ZERO
	work_stance=Vector2.ZERO
	body_offset=Vector3.ZERO
	for rig in rigs:rig.reset_bone_poses()
	for j in cloth_legs.size():
		knee_pressure[j]=.0
		ankle_pressure[j]=.0
		cloth_legs[j].set_blend_shape_value(0,.0)
		cloth_legs[j].set_blend_shape_value(1,.0)
	for item in neutral:
		if is_instance_valid(item[0]):item[0].position=item[1]
	if is_instance_valid(attire):attire.position=Vector3.ZERO
	if is_instance_valid(drape):drape.rest()
	previous=Vector3.INF
	plants.fill(Vector3.INF)
	strength=0.

# Solve the knee in the forward plane. The ankle rotation cancels the
# shin's pitch so the sole only rolls during heel strike and toe-off.
func solve(j:int,offset:Vector3,aim:Vector3,roll:Basis):
	var rig=rigs[j]
	var side=j*2.-1.
	var root=HIP+offset
	var delta=aim-root
	max_reach=maxf(max_reach,delta.length())
	var axis=delta.normalized()
	var length=clampf(delta.length(),.072,UPPER+LOWER-.00015)
	var pole=Vector3(.094*side,0.,-1.).slide(axis).normalized()
	var run=(UPPER*UPPER-LOWER*LOWER+length*length)/(2.*length)
	var upper=axis*run+pole*sqrt(maxf(0.,UPPER*UPPER-run*run))
	var thigh=Quaternion(DOWN,upper.normalized())
	var shin=Quaternion(DOWN,(axis*length-upper).normalized())
	rig.set_bone_pose_position(0,root)
	rig.set_bone_pose_rotation(0,thigh)
	rig.set_bone_pose_rotation(1,thigh.inverse()*shin)
	rig.set_bone_pose_rotation(2,shin.inverse()*roll.get_rotation_quaternion())

func gather(j:int,dt:float,reset:bool):
	var rig=rigs[j]
	var knee=.70*smoothstep(.08,1.20,rig.get_bone_pose_rotation(1).get_angle())
	var foot=.47*smoothstep(.15,.91,rig.get_bone_pose_rotation(2).get_angle())
	# The tightened seam responds rapidly. Released folds take longer to fall.
	var k=1. if reset else 1.-exp(-dt*(24. if knee>knee_pressure[j] else 11.))
	var f=1. if reset else 1.-exp(-dt*(18. if foot>ankle_pressure[j] else 9.))
	knee_pressure[j]=lerpf(knee_pressure[j],knee,k)
	ankle_pressure[j]=lerpf(ankle_pressure[j],foot,f)
	cloth_legs[j].set_blend_shape_value(0,knee_pressure[j])
	cloth_legs[j].set_blend_shape_value(1,minf(1.-knee_pressure[j],ankle_pressure[j]))

func drive(row:Array,t:float,walking:bool,ground,look:Vector2=Vector2.ZERO,running:bool=false):
	var actor:Node3D=row[0]
	var dt=t-clock
	var reset=not previous.is_finite() or dt>.36 or dt<0.
	var origin:Vector3=actor.global_position if controlled else actor.position
	var ds=0. if reset else Vector2(origin.x-previous.x,origin.z-previous.z).length()
	if ds>(1.6 if controlled else .73) or ds>maxf(.03,dt*(9. if controlled else 4.6)):
		reset=true
		ds=0.
	var next_yaw=actor.rotation.y
	if reset:
		dt=0.
		strength=1. if walking else 0.
		phase=0.
		yaw=next_yaw
		plants.fill(Vector3.INF)
		last_step.fill(2.)
		restarts+=1
	else:
		strength=move_toward(strength,1. if walking and ds>.0001 else 0.,dt*5.8)
		if walking or strength>.01:
			yaw=rotate_toward(yaw,next_yaw,dt*4.8)
			actor.rotation.y=yaw
		else:yaw=next_yaw
	var lead=wrapf(atan2(-look.x,-look.y)-yaw,-PI,PI) if not look.is_zero_approx() else 0.
	anticipation=lerpf(anticipation,clampf(lead,-.85,.85),1.-exp(-6.1*dt))
	var glance=sin(t*.91+character_phase)*.092+.03*sin(t*2.83+character_phase)
	focus=lerpf(focus,anticipation*.62+glance,1.-exp(-9.5*dt))
	turning=lerpf(turning,anticipation,1.-exp(-4.*dt))
	previous=origin
	clock=t
	enabled=true
	# Use the actor's true travelled distance, including scaled child steps.
	if controlled:
		var push=1. if running and walking else .0
		sprint=push if reset else move_toward(sprint,push,dt*4.6)
		# A run replaces double support with a flight interval. Keep stance
		# travel within reach as each stride lengthens.
		step_length=lerpf(.555,1.155,sprint)
		contact=.578/step_length
	var stride=step_length*minf(actor.scale.y,actor.scale.z)
	phase=fposmod(phase+ds/stride,2.)
	var weight=strength
	var support=sin(phase*PI)
	var roll=cos(phase*PI)
	var sway=-.023*support*weight
	var fall=(.019+.041*roll*roll)*weight
	if controlled:
		var compression=.5+.5*cos((phase-contact*.5)*TAU)
		fall=.010+lerpf(.024+.055*roll*roll,.026+.078*compression,sprint)*weight
		sway*=1.-.32*sprint
	var offset=Vector3(sway,-fall,.01*support*roll*weight)+work_shift
	body_offset=offset
	for item in neutral:
		if is_instance_valid(item[0]):item[0].position=item[1]+offset
	if not is_instance_valid(attire):attire=actor.get_node_or_null("Attire")
	if attire:attire.position=offset
	for j in 2:
		var side=j*2.-1.
		var leg:Node3D=row[3][j]
		leg.position.y=.65
		leg.rotation=Vector3.ZERO
		var u=fposmod(phase+j,2.)
		var lift=clampf((u-contact)/(2.-contact),0.,1.)
		var swing=sin(lift*PI)
		var toe=smoothstep(.76,1.13,u)*(1.-smoothstep(1.14,1.65,u))
		var heel=smoothstep(1.66,1.98,u) if u>1.4 else 1.-smoothstep(.0,.22,u)
		# Match velocity at toe-off and landing; the free foot passes
		# the stance leg, then slows before the heel reaches the paving.
		var path=u-contact*.5-2.*smoothstep(0.,1.,lift)
		if controlled:
			toe=smoothstep(.65,1.05,u/contact)*(1.-smoothstep(.12,.65,lift))
			heel=smoothstep(.68,.97,lift) if u>contact else 1.-smoothstep(.0,.26,u/contact)
		var pitch=(.132*heel-(.42+.36*sprint)*toe)*weight
		var frame=leg.global_basis
		var turn=-side*(.063*weight+work_stance.x*2.6*(1.-weight))
		var outward=Basis(Vector3.UP,turn)
		var orientation=outward*Basis(Vector3.RIGHT,pitch)
		var flex=maxf(.0,-pitch)*(1.-smoothstep(.0,.23,lift))
		var longitudinal=path*stride/frame.z.length()
		if controlled and absf(longitudinal)>.29:
			longitudinal=signf(longitudinal)*(.29+.037*tanh((absf(longitudinal)-.29)/.037))
		var local=Vector3(side*.012*swing,-.65,longitudinal*weight)
		# Stand with the working foot forward and a broad supporting base.
		# Inverse kinematics absorbs the weight shift above these anchors.
		local+=Vector3(work_stance.x,.0,-work_stance.y)*side*(1.-weight)
		var candidate=leg.to_global(local)
		if u<contact and weight>.96:
			var held:Vector3=plants[j]
			if u<last_step[j] or not held.is_finite() or held.distance_to(candidate)>.098:
				plants[j]=candidate
			else:
				var saved=leg.to_local(held)
				local.x=saved.x
				local.z=saved.z
				contacts+=1
		else:plants[j]=Vector3.INF
		last_step[j]=u
		var pivot=Vector3(0.,-ANKLE,(-.148 if pitch<0. else .077))
		# During push-off the heel rises over the metatarsals. Keep the
		# front of the sole planted until the foot is leaving the street.
		var joint=Basis(Vector3.RIGHT,flex)
		var rock=outward*pivot-orientation*(BALL+joint*(pivot-BALL))
		var air=.063*swing*swing
		if controlled:
			var heel_lift=sin(PI*pow(lift,.75))
			air=lerpf(air,.217*heel_lift*heel_lift,sprint)
		local+=Vector3.UP*(ANKLE+air*weight)+rock
		var where=leg.to_global(local)
		var elevation:float=ground.height_at(where.x,where.z)
		support_y[j]=elevation
		local.y+=clampf((elevation-origin.y)/frame.y.length(),-.072,.084)
		var hip_offset=Vector3(offset.x/leg.scale.x,offset.y,offset.z/leg.scale.z)
		if controlled:
			# The leading leg starts descending before the body has landed.
			# Lift the swing target along gravity until the ankle is reachable.
			var delta=local-(HIP+hip_offset)
			var horizontal=Vector2(delta.x,delta.z)
			var reach=UPPER+LOWER-.002
			var drop=sqrt(maxf(.001,reach*reach-horizontal.length_squared()))
			local.y=maxf(local.y,HIP.y+hip_offset.y-drop)
		solve(j,hip_offset,local,orientation)
		rigs[j].set_bone_pose_rotation(3,joint.get_rotation_quaternion())
		gather(j,dt,reset)
	ground_shade.soles(row[3],rigs,support_y)
	if attire:
		if not is_instance_valid(drape):
			drape=preload("res://atlas/resident_drape.gd").fit(actor)
		drape.drive(self,row[3],t)
		balance(row,t,walking,weight)

func balance(row:Array,t:float,walking:bool,weight:float):
	var beat=phase*PI
	var breath=sin(t*1.81+character_phase)+.24*sin(t*3.29+character_phase)
	var shift=sin(beat-.14)*weight
	var drive_yaw=cos(beat-.22)*weight
	var pelvis=Vector3(.013*cos(2.*beat)*weight,-.071*drive_yaw,-.039*shift)
	var effort=1. if load_bias else .0
	var forward=-(.038+.145*sprint)*weight-.008*breath-.038*effort
	var bend=Vector3(forward*.79,.092*drive_yaw+.128*turning,.048*shift-.025*effort)
	var chest=Vector3(forward*.21,.075*drive_yaw*(1.-.43*effort)+.133*anticipation,.026*shift+.049*effort)
	if not controlled or not work_bend.is_zero_approx():
		bend.y+=reply_twist*.40
		chest.y+=reply_twist*.60
		pelvis+=work_bend*Vector3(.59,.15,.22)
		bend+=work_bend*Vector3(.33,.43,.47)
		chest+=work_bend*Vector3(.08,.42,.31)
	if controlled:
		bend.y+=travel_twist*.36
		chest.y+=travel_twist*.64
	var links=drape.posture(pelvis,bend,chest,.0035*breath)
	if neck:
		neck.position=links[1]*neck.position
		neck.basis=links[1].basis.orthonormalized()
	if torso:
		torso.position=links[0]*torso.position
		torso.basis=links[0].basis.orthonormalized()
	if head:
		head.position=links[1]*head.position
		head.rotation.z=.022*shift-.037*turning+.006*breath
		if walking:
			head.rotation.y=focus+.014*drive_yaw
			head.rotation.x=-.052-.009*cos(2.*beat-.52)*weight+.007*breath
	for j in 2:
		var side=2.*j-1.
		var arm:Node3D=row[4][j]
		arm.position=links[1]*arm.position
		if not walking:continue
		var elbow:Node3D=arm.get_meta("elbow")
		var wrist:Node3D=arm.get_meta("wrist")
		var swing=side*cos(beat-.18)*weight
		var slack=side*cos(beat-.61)*weight
		var opening=.152+.043*smoothstep(.78,.16,drape.bottom)
		arm.rotation=Vector3((.326+.21*sprint)*swing-.072-.30*sprint,side*.042,side*(opening+.025*shift))
		elbow.rotation=Vector3(.275+.132*slack+.765*sprint,-side*.125,-side*.06)
		wrist.rotation=Vector3(.055*slack,-side*(1.31+.13*swing),.071*side)
		var curl=.14+.25*sprint+.065*(.5+.5*sin(t*2.+j+character_phase))+.028*slack
		if not (load_bias and j==0):free_curls[j].close(curl)
