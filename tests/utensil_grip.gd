extends SceneTree
const Fingers=preload("res://atlas/resident_fingers.gd")
const Meal=preload("res://atlas/resident_meal.gd")

func _initialize():run.call_deferred()

func run():
	for side in [-1,1]:
		var wrist=Node3D.new()
		wrist.add_child(MeshInstance3D.new())
		root.add_child(wrist)
		var rig=Fingers.fit(wrist,side)
		rig.close(1.)
		var pole=rig.get_bone_pose_rotation(13)
		rig.hold_spoon()
		var a=rig.hand.mesh.surface_get_arrays(0)
		var bones=[]
		for i in rig.get_bone_count():
			bones.append(rig.get_bone_global_pose(i)*rig.hand.skin.get_bind_pose(i))
		var gaps=[1.,1.,1.,1.,1.,1.]
		var near=0
		var minimum=INF
		var positions=[]
		for i in a[Mesh.ARRAY_VERTEX].size():
			var v=a[Mesh.ARRAY_VERTEX][i]
			var p=Vector3.ZERO
			var group=5
			for k in 4:
				var b=a[Mesh.ARRAY_BONES][4*i+k]
				var w=a[Mesh.ARRAY_WEIGHTS][4*i+k]
				p+=w*(bones[b]*v)
				if w>.45 and b>0:group=int((b-1)/3.)
			var q=p-Fingers.SPOON_GRIP
			var r=Vector2(q.y,q.z)
			positions.append(r)
			var gap=r.length()-Fingers.SPOON_RADIUS
			if absf(q.x)<.044:
				gaps[group]=minf(gaps[group],gap)
				if gap<.002:near+=1
		# A face can penetrate a cylindrical shaft even if its vertices pass.
		# Check projected triangle edges as well as the six nearest samples.
		var indices=a[Mesh.ARRAY_INDEX]
		for k in range(0,indices.size(),3):
			for j in 3:
				var x=positions[indices[k+j]]
				var y=positions[indices[k+(j+1)%3]]
				var q=Geometry2D.get_closest_point_to_segment(Vector2.ZERO,x,y)
				minimum=minf(minimum,q.length()-Fingers.SPOON_RADIUS)
		print("Side ",side," pad clearance (m) ",gaps," near ",near," minimum edge ",minimum)
		assert(gaps.max()<.0008 and gaps.min()>-.0002 and near>15)
		assert(minimum>-.001)
		rig.close(1.)
		assert(pole.angle_to(rig.get_bone_pose_rotation(13))<.001)
		wrist.free()
	print("PASS spoon pad contact and restored load grip")
	quit()
