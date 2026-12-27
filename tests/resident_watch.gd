extends SceneTree
const Folk=preload("res://atlas/townsfolk.gd")
const Land=preload("res://atlas/district_land.gd")
const Fingers=preload("res://atlas/resident_fingers.gd")
func _initialize():run.call_deferred()

func run():
	var land=Land.new()
	land.build(190,100.)
	var folk=Folk.new()
	root.add_child(folk)
	folk.build("洛阳",land)
	var camera=Camera3D.new()
	root.add_child(camera)
	camera.current=true
	var row=folk.people[37]
	var actor=row[0]
	var head=actor.get_node("Head")
	var right=row[4][1]
	var wrist=right.get_meta("wrist")
	var before=0.
	var glance=0.
	var facing=0.
	var counter=0.
	var gap=0.
	var twist=0.
	var diff=0.
	var lift=0.
	var speed=0.
	var last=0.
	var index=0
	for k in 185:
		var t=k/30.
		camera.position=actor.position+Vector3(-1.,1.3,-3.)
		folk.animate(t,14.25)
		if k<2:continue
		var body=actor.get_meta("stride_driver")
		var cloth=body.drape
		var pelvis=cloth.get_bone_global_pose(0).basis.get_euler().y
		var chest=cloth.get_bone_global_pose(2).basis.get_euler().y
		var neck=actor.get_node("Neck")
		var hand=wrist.get_node("Knuckles")
		var baton=wrist.get_node("Baton")
		assert(cloth.get_bone_name(2)=="Chest" and hand.curl==1.)
		assert(not wrist.get_node("DutyStaff").visible and baton.visible)
		gap=maxf(gap,wrist.to_global(Fingers.GRIP).distance_to(baton.global_position))
		lift=maxf(lift,absf(right.position.z))
		# The torso is tailored to the resident; compare after converting from
		# the non-uniform garment frame into the actor frame.
		var coat=actor.get_node("Attire").basis
		var facing_bone=(coat*cloth.get_bone_global_pose(2).basis*coat.inverse()).orthonormalized()
		diff=maxf(diff,neck.basis.get_rotation_quaternion().angle_to(facing_bone.get_rotation_quaternion()))
		var elbow=right.get_meta("elbow")
		var forearm=wrist.global_position-elbow.global_position
		twist=maxf(twist,forearm.angle_to(-wrist.global_basis.y))
		if t<1.69:
			before=maxf(before,absf(head.rotation.y))
			facing=maxf(facing,absf(actor.rotation.y))
		if t>4.7:
			if pelvis*chest<-.0004:counter+=1
			index+=1
		glance=maxf(glance,absf(head.rotation.y))
		if k>2:speed=maxf(speed,absf(angle_difference(last,head.rotation.y))*30.)
		last=head.rotation.y
	print("Head early ",rad_to_deg(before)," body ",rad_to_deg(facing)," yaw ",rad_to_deg(glance)," speed ",rad_to_deg(speed))
	print("Counter ",counter," / ",index," root ",lift," neck ",rad_to_deg(diff)," hand ",gap," wrist angle ",rad_to_deg(twist))
	assert(gap<.0004 and diff<.02 and twist<.89)
	assert(counter>index*.64 and lift>.028 and before>.15 and facing<.15)
	assert(speed<3.6)
	camera.position+=Vector3(81.,0.,0.)
	folk.animate(6.25,14.25)
	assert(wrist.get_node("DutyStaff").visible and not wrist.get_node("Baton").visible)
	assert(actor.get_node("Neck").rotation.length()<.001)
	land.free()
	print("PASS patrol gaze leads the turn, trunk counter-rotation, hand and distance release")
	quit()
