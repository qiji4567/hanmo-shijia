extends SceneTree
const Rig=preload("res://atlas/woodland_rig.gd")
func _initialize():run.call_deferred()
func run():
	for canine in [false,true]:
		var actor:=Node3D.new()
		root.add_child(actor)
		var rig:=Rig.new()
		actor.add_child(rig)
		rig.build(canine,false,.4)
		var n:=rig.WITHERS
		assert(rig.get_bone_parent(n)==rig.RIBS)
		rig.pose(0.,0.,0.,0.,1.)
		var half_turn:=rig.get_bone_pose_rotation(n)
		assert((half_turn*half_turn).angle_to(rig.get_bone_pose_rotation(rig.NECK))<.002)
		for mesh in [rig.animal.mesh,rig.guard.mesh]:
			var data:Array=mesh.surface_get_arrays(0)
			var bones:PackedInt32Array=data[Mesh.ARRAY_BONES]
			var weights:PackedFloat32Array=data[Mesh.ARRAY_WEIGHTS]
			var linked:=0
			for i in bones.size():
				if bones[i]==n and weights[i]>.2:linked+=1
			assert(linked>20)
		var excursion:=0.
		for i in 120:
			rig.pose(i/60.,1./60.,.8,0.,0.)
			var slide:=rig.get_bone_pose_position(10).x-rig.get_bone_pose_position(14).x
			excursion=maxf(excursion,absf(slide))
		assert(excursion>.045 and excursion<.16)
		rig.pose(2.,.1,0.,0.,0.)
		assert(rig.get_bone_pose_position(10).is_equal_approx(rig.get_bone_rest(10).origin))
		actor.free()
	print("PASS intermediate withers skin and guard hair, alternating scapular glide")
	quit()
