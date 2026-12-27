extends RefCounted
## Both the wrist and the grip are solved from the moving shaft, never from a
## separate animation clock. The gameplay record remains the source of cargo.
const Baskets=preload("res://atlas/porter_baskets.gd")
const Fingers=preload("res://atlas/resident_fingers.gd")
const HAND=Basis(Vector3.BACK,Vector3.DOWN,Vector3.RIGHT)
const GRIP_Z=-.268

# For a fixed work surface the shoulder blade glides toward the tool before
# the elbow straightens. The stride rebuilds the shoulder anchor every frame.
static func work_reach(arm:Node3D,goal:Vector3,orientation:Basis,pole:Vector3):
	var hinge:Node3D=arm.get_meta("elbow")
	var palm:Node3D=arm.get_meta("wrist")
	var maximum=-(hinge.position.y+palm.position.y)*arm.scale.y
	var delta=goal-arm.position
	var onset=delta.length()-(maximum-.045)
	var slide=clampf(onset*.65,.0,.035)
	arm.position+=delta.normalized()*slide
	reach(arm,goal,orientation,pole)

static func reach(arm:Node3D,goal:Vector3,orientation:Basis,elbow_axis:=Vector3(-.37,-1.,.08)):
	var elbow:Node3D=arm.get_meta("elbow")
	var wrist:Node3D=arm.get_meta("wrist")
	var delta=goal-arm.position
	var length=delta.length()
	var axis=delta/length
	var pole=elbow_axis.slide(axis).normalized()
	var upper=-elbow.position.y
	var lower=-wrist.position.y
	# Limb breadth and height vary separately with body build and age.
	# Solve the elbow within the scaled shoulder frame before aiming it.
	var h=arm.scale.y
	var w=arm.scale.x
	var lo=-1.
	var hi=1.
	for i in 16:
		var c=(lo+hi)*.5
		var along=h*(upper+lower*c)
		if along*along+lower*lower*w*w*(1.-c*c)<length*length:lo=c
		else:hi=c
	var along=clampf(h*(upper+lower*(lo+hi)*.5)/length,-1.,1.)
	arm.quaternion=Quaternion(Vector3.DOWN,(axis*along+pole*sqrt(1.-along*along)).normalized())
	var local=arm.basis.inverse()*delta-elbow.position
	elbow.quaternion=Quaternion(Vector3.DOWN,local.normalized())
	wrist.basis=(arm.basis*elbow.basis).inverse()*orientation

static func present(row:Array,t:float,carrying:bool,nearby:bool,gait,product:String):
	var actor:Node3D=row[0]
	var load_node=actor.get_node_or_null("ShoulderPole")
	var arm:Node3D=row[4][0]
	var wrist:Node3D=arm.get_meta("wrist")
	for part in actor.get_meta("burden"):part.visible=carrying and not nearby
	if not nearby:
		if load_node and load_node.visible:
			load_node.hide()
			load_node.time=-INF
			wrist.get_node("Knuckles").close(.0)
		return
	if not load_node:
		load_node=Baskets.new()
		load_node.name="ShoulderPole"
		actor.add_child(load_node)
	load_node.cargo(product)
	load_node.show()
	var tilt=.011*sin(t*2.3)
	if gait and gait.enabled:tilt+=.038*sin(gait.phase*TAU-.65)*gait.strength
	load_node.position=arm.position+Vector3(-.008,.060,-.018)
	load_node.rotation.x=tilt
	load_node.update(t)
	var pose=load_node.basis*HAND
	var grip=load_node.transform*(Vector3.BACK*GRIP_Z)
	reach(arm,grip-pose*Fingers.GRIP,pose)
	Fingers.fit(wrist,-1).close(1.)
