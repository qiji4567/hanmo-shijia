extends SceneTree
## Check the actual bone segments and the unconstrained spaces between rings.
func _initialize():call_deferred("run")
func run():
	for style in 5:
		var actor=load("res://luoyang/person.gd").new()
		root.add_child(actor)
		actor.build(style,23,false)
		var cloth=actor.fabric
		var hits=0
		var closest=1.
		for k in 96:
			actor.rotation.y=.85*sin(k*.054)
			actor.position.z=k*.013
			actor.pose(k/60.,k*.091,1.,0.)
			if k<3:continue
			var axes=actor.folds.get_shader_parameter("leg_axes")
			assert(axes.size()==6)
			hits+=cloth.contacts
			for leg in 2:
				for joint in 3:
					var bone=actor.rig.get_bone_global_pose(actor.limbs[leg]+4+joint).origin
					assert(actor.skirt.to_global(axes[leg*3+joint]).distance_to(actor.to_global(bone))<.014)
				for j in range(cloth.N,cloth.points.size()):
					var p=cloth.points[j]
					for m in [leg*3,leg*3+1]:
						var axis=Geometry3D.get_closest_point_to_segment(p,axes[m],axes[m+1])
						closest=minf(closest,p.distance_to(axis))
		print(style," contacts ",hits," minimum particle clearance ",closest)
		assert(hits>0 and closest>.083)
		actor.free()
	print("PASS moving leg capsules, local-space garment and contact response")
	quit()
