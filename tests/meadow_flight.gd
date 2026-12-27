extends SceneTree
const Aviary=preload("res://atlas/meadow_raptors.gd")
const Rig=preload("res://atlas/meadow_flight.gd")
func _initialize():run.call_deferred()
func run():
	var a:=Aviary.new()
	root.add_child(a)
	a.bind({},10)
	assert(a.flock[0].rig.mesh_node.mesh==a.flock[1].rig.mesh_node.mesh)
	assert(a.flock[0].rig.mesh_node.mesh!=a.hawk.rig.mesh_node.mesh)
	for bird in [a.flock[0],a.hawk]:
		var rig:Rig=bird.rig
		var skin:=rig.mesh_node.skin
		assert(rig.get_bone_count()==11 and skin.get_bind_count()==11)
		for i in 11:assert((rig.get_bone_global_rest(i)*skin.get_bind_pose(i)).is_equal_approx(Transform3D.IDENTITY))
		var arrays:=rig.mesh_node.mesh.surface_get_arrays(0)
		var weights:PackedFloat32Array=arrays[Mesh.ARRAY_WEIGHTS]
		var joints:PackedInt32Array=arrays[Mesh.ARRAY_BONES]
		var seen:={}
		var blends:=0
		for i in range(0,weights.size(),4):
			assert(absf(weights[i]+weights[i+1]-1.)<.0001)
			if weights[i]>.001:seen[joints[i]]=true
			if weights[i+1]>.001:seen[joints[i+1]]=true
			if weights[i]>.01 and weights[i]<.99:blends+=1
		assert(seen.size()==11 and blends>70)
		var feet:=rig.get_bone_global_pose(Rig.FEET)
		var tip:=Vector3(.057,.023,0.) if rig.hawk else Vector3(.064,.029,0.)
		var local:=tip-rig.anchors[Rig.HEAD]
		rig.pose(0.,0.,0.,false,1.,0.)
		var peck:Vector3=rig.get_bone_global_pose(Rig.HEAD)*local
		print("Hawk ",rig.hawk," peck clearance ",peck.y+.038," blended ",blends)
		assert(rig.get_bone_global_pose(Rig.FEET).is_equal_approx(feet))
		assert(peck.y<-.027 and peck.y>-.043)
		rig.pose(1.,1./24.,.57,true,0.,0.)
		assert(rig.spread>0. and rig.spread<1.)
		for i in 5:rig.pose(1.,1./24.,.57,true,0.,0.)
		var left:=rig.get_bone_global_pose(Rig.OUTER_L).origin
		var right:=rig.get_bone_global_pose(Rig.OUTER_R).origin
		assert(absf(left.y-right.y)<.001 and left.z<0. and right.z>0.)
		assert(absf(rig.get_bone_pose_rotation(Rig.WRIST_L).x)>.035)
		assert(absf(rig.get_bone_pose_rotation(Rig.FEET).z)>.35)
		rig.pose(1.,0.,.51,true,0.,0.,true)
		assert(absf(rig.get_bone_pose_rotation(Rig.FEET).z)<.04)
	a.free()
	print("PASS independent feet, neck, folded wing, wrist, primaries, talons, shared meshes and bind weights")
	quit()
