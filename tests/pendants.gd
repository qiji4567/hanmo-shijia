extends SceneTree
const Drop=preload("res://luoyang/pendants.gd")
func _initialize():run.call_deferred()
func run():
	var materials=[]
	for style in [1,4,1,3]:
		var actor=preload("res://luoyang/person.gd").new()
		root.add_child(actor)
		actor.build(style,33,false)
		var drops=actor.pendants
		if style==3:
			assert(drops==null)
			actor.free()
			continue
		assert(drops.metal.size()==2)
		for m in drops.metal:
			assert(m not in materials and m.get_shader_parameter("ear_jewels")==true)
			materials.append(m)
		actor.activity="thread"
		var max_swing=0.
		var split=0.
		var max_error=0.
		for k in 130:
			actor.position.x=.056*sin(k*.17)
			actor.pose(k/24.,0.,0.,0.)
			var head=actor.global_transform*actor.rig.get_bone_global_pose(actor.rig.HEAD)*actor.face.transform
			for j in 2:
				var side=j*2-1
				var v=Drop.Rest*Vector3(side,1.,1.)
				var anchor=head*Drop.anchor(side)
				var b:Basis=drops.turns[j]
				var target:Basis=drops.metal[0].get_shader_parameter("drop_left" if j==0 else "drop_right")
				assert(b.is_equal_approx(target) and b.is_conformal())
				assert((b*v).x*side>0.)
				var world=head.basis*(b*v)
				max_error=maxf(max_error,absf(world.length()-(head.basis*v).length()))
				max_swing=maxf(max_swing,world.angle_to(Vector3.DOWN))
				assert(anchor.distance_to(drops.previous[j])<.0001)
			split=maxf(split,drops.turns[0].get_rotation_quaternion().angle_to(drops.turns[1].get_rotation_quaternion()))
		print("style ",style," max angle ",rad_to_deg(max_swing)," split ",rad_to_deg(split)," length error ",max_error)
		assert(split>.02 and max_swing>.12 and max_swing<1.45 and max_error<.004)
		actor.position.z+=9.
		actor.pose(130./24.,0.,0.,0.)
		assert(drops.velocity[0].is_zero_approx() and drops.velocity[1].is_zero_approx())
		actor.free()
	print("PASS separate earring pivots, consistent length, material isolation and teleport reset")
	quit()
