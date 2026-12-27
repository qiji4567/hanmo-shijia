extends RefCounted
## Chain along the imported ponytail, in world metres. The first sample
## sits inside the bun. Keep a little bending memory towards the tip.
const COUNT=7
const STEP=.046
const REST=[-.108,-.12,-.124,-.122,-.122,-.118,-.116]
var position=PackedVector3Array()
var speed=PackedVector3Array()
var offsets=PackedVector3Array()
var rest=PackedVector3Array()
var lengths=PackedFloat32Array()
var material:ShaderMaterial
var last:=-1.
var last_origin:=Vector3.INF
var contacts:=0

func _init(layer:ShaderMaterial):
	material=layer
	material.set_shader_parameter("tied",true)
	for i in COUNT:
		rest.append(Vector3(0.,.12-STEP*i,REST[i]))
	position.resize(COUNT)
	offsets.resize(COUNT)
	speed.resize(COUNT)
	lengths.resize(COUNT)

func update(t:float,head:Transform3D,chest:Transform3D,wind:Vector3):
	var dt=t-last
	if dt==0.:return
	var reset=last<0. or dt<=0. or dt>.13 or head.origin.distance_squared_to(last_origin)>.16
	last=t
	last_origin=head.origin
	var inverse=head.affine_inverse()
	var to_body=chest.affine_inverse()
	var goals=head*rest
	for i in range(1,COUNT):lengths[i]=goals[i].distance_to(goals[i-1])
	if reset:
		position=goals.duplicate()
		speed.fill(Vector3.ZERO)
	var steps=1 if reset else ceili(dt*96.)
	var h=0. if reset else dt/steps
	var root=position[0]
	var carrier=Vector3.ZERO if reset else (goals[0]-root)/dt
	for k in steps:
		position[0]=root.lerp(goals[0],(k+1.)/steps)
		for i in range(1,COUNT):
			var u=i/float(COUNT-1)
			var anchor=position[i-1]
			var old=position[i]
			var stiffness=lerpf(395.,42.,u)
			var force=Vector3.DOWN*9.81+wind.limit_length(5.)*(.6*u)
			force+=(goals[i]-old)*stiffness+(carrier-speed[i])*(10.-5.*u)
			var next=old+(speed[i]+force*h)*h
			# Back contour in the ribcage frame, including the robe collar.
			var q=to_body*next
			var width=1.-smoothstep(.10,.209,absf(q.x))
			var back=lerpf(.148,.095,smoothstep(.09,.259,q.y))
			if q.y<.31 and width>.01 and q.z>-back*width:
				q.z=-back*width
				next=chest*q
				contacts+=1
			var axis=anchor.direction_to(next)
			if axis.is_zero_approx():axis=Vector3.DOWN
			position[i]=anchor+axis*lengths[i]
			if h>0.:speed[i]=((position[i]-old)/h).limit_length(4.8)
	for i in COUNT:offsets[i]=inverse*position[i]-rest[i]
	offsets[0]=Vector3.ZERO
	material.set_shader_parameter("tail_shift",offsets)
