extends SceneTree
const Person=preload("res://luoyang/person.gd")

func _initialize():
	call_deferred("run")

func run():
	for i in 5:
		var actor=Person.new()
		root.add_child(actor)
		actor.build(i,19+i,false)
		var rig=actor.rig
		assert(rig.get_bone_count()==39)
		assert(rig.binding.get_bind_count()==39)
		for j in 2:
			for finger in 5:
				var knuckle=rig.digit_base(j,finger)
				assert(rig.get_bone_parent(knuckle)==actor.limbs[j]+3)
				assert(rig.get_bone_parent(knuckle+1)==knuckle)
		var blends=0
		var shoulder_mix=[0,0]
		for mesh in rig.body_parts:
			assert(mesh.get_node(mesh.skeleton)==rig)
			for part in mesh.mesh.get_surface_count():
				var a=mesh.mesh.surface_get_arrays(part)
				var weights=a[Mesh.ARRAY_WEIGHTS]
				assert(weights.size()==4*a[Mesh.ARRAY_VERTEX].size())
				for k in range(0,weights.size(),4):
					assert(absf(weights[k]+weights[k+1]+weights[k+2]+weights[k+3]-1.)<.002)
					if weights[k+3]>.04:
						var joint_id=a[Mesh.ARRAY_BONES][k+2]
						assert(joint_id in actor.limbs and a[Mesh.ARRAY_BONES][k+3]==joint_id+1)
						shoulder_mix[actor.limbs.find(joint_id)]+=1
					if weights[k]>.05 and weights[k]<.95: blends+=1
		assert(blends>300 and shoulder_mix[0]>30 and shoulder_mix[1]>30)
		var max_travel=0.
		var max_error=0.
		var floor_min=1.
		var acts=["carry","sell","farm","eat","read","weave","light"]
		for j in 300:
			actor.activity=acts[mini(j/40,6)]
			actor.position.z=minf(1.8,j/60.)
			actor.pose(j/60.,j*.095,1. if j<108 else 0.,0.)
			for k in 10:assert(actor.fabric.offsets[k].is_zero_approx())
			for v in actor.fabric.offsets:
				assert(v.is_finite())
				max_travel=maxf(max_travel,v.length())
			for point in actor.fabric.points:floor_min=minf(point.y,floor_min)
			if j>=20 and j<40:
				max_error=maxf(max_error,actor.to_local(actor.palm(1)).distance_to(actor.wrist_targets[1]))
		print("style ",i," blended ",blends," max displacement ",max_travel," min height ",floor_min," load grip error ",max_error)
		assert(max_travel>.025 and max_travel<.66 and floor_min>.025)
		assert(max_error<.091)
		actor.free()
		await process_frame
	print("PASS weighted meshes, load reach and pinned cloth for all five cuts")
	quit()
