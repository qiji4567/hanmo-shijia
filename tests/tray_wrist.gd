extends SceneTree
## Measure both bend and residual forearm roll after solving the trough grip.
## Reconstruct the skinned wrist surface at the joint to catch collapsed wrists.
func _initialize():run.call_deferred()

func run():
	var bend=0.
	var roll=0.
	var radius=1.
	var step=0.
	for style in [1,0]:
		var body=preload("res://luoyang/person.gd").new()
		root.add_child(body)
		body.build(style,"lin_po".hash(),false)
		body.activity="sift"
		var rig=body.rig
		var samples=[[],[]]
		var previous=[null,null]
		for j in 2:
			var wrist=body.limbs[j]+3
			var arm=rig.get_node("Hand_"+str(j*2-1)+("_narrow" if style==1 else ""))
			var a=arm.mesh.surface_get_arrays(0)
			var coverage=0.
			for k in a[Mesh.ARRAY_VERTEX].size():
				if a[Mesh.ARRAY_BONES][k*4]!=wrist-1:continue
				var delta=a[Mesh.ARRAY_VERTEX][k]-rig.rest_points[wrist]
				coverage=maxf(coverage,delta.y)
				if absf(delta.y)<.0001:samples[j].append([delta,a[Mesh.ARRAY_WEIGHTS][k*4+1]])
			assert(coverage>.16 and samples[j].size()>=12)
		for i in 180:
			body.pose(i/24.,0.,0.,0.)
			if i<16:continue
			for j in 2:
				var wrist=body.limbs[j]+3
				var q=rig.get_bone_pose_rotation(wrist)
				bend=maxf(bend,Vector3.DOWN.angle_to(q*Vector3.DOWN))
				roll=maxf(roll,absf(wrapf(2.*atan2(q.y,q.w),-PI,PI)))
				var fore=rig.get_bone_global_pose(wrist-1).basis.get_rotation_quaternion()
				if previous[j]!=null:step=maxf(step,fore.angle_to(previous[j]))
				previous[j]=fore
				for pair in samples[j]:
					var v=pair[0]
					radius=minf(radius,v.lerp(q*v,pair[1]).length())
		body.free()
	print("peak bend ",rad_to_deg(bend)," residual twist ",rad_to_deg(roll)," min radius ",radius," forearm step ",rad_to_deg(step))
	assert(rad_to_deg(bend)<70. and rad_to_deg(roll)<60.)
	assert(radius>.016 and step<.32)
	print("PASS both wrist meshes, elbow continuity and palm support")
	quit()
