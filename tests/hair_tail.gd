extends SceneTree
func _initialize():run.call_deferred()
func run():
	var prior=null
	for style in [0,1,4]:
		var actor=preload("res://luoyang/person.gd").new()
		root.add_child(actor)
		actor.build(style,39,false)
		var tail=actor.hair_tail
		if style==0:
			assert(tail==null)
			actor.free()
			continue
		assert(tail!=null and tail.material!=prior)
		prior=tail.material
		var peak=0.
		var stretch=0.
		var worst=0.
		var movement=0.
		actor.activity="thread"
		for k in 187:
			var t=k/24.
			actor.fabric.wind=Vector3(2.3,0.,.35)
			actor.rotation.y=.42*sin(2.6*t)
			actor.pose(t,0.,0.,0.)
			var pose=actor.global_transform*actor.rig.get_bone_global_pose(actor.rig.CHEST)
			var dx:PackedVector3Array=tail.material.get_shader_parameter("tail_shift")
			assert(dx.size()==7 and dx[0].is_zero_approx() and dx[-1].is_finite())
			peak=maxf(peak,dx[-1].length())
			movement=maxf(movement,absf(dx[-1].x))
			for i in range(1,7):
				var q=pose.affine_inverse()*tail.position[i]
				if q.y<.31:
					var depth=lerpf(.148,.095,smoothstep(.09,.259,q.y))
					worst=maxf(worst,q.z+depth*(1.-smoothstep(.10,.209,absf(q.x))))
				stretch=maxf(stretch,absf(tail.position[i].distance_to(tail.position[i-1])-tail.lengths[i]))
		print(style," displacement ",peak," sideways ",movement," contact ",tail.contacts," penetration ",worst," stretch ",stretch)
		assert(stretch<.0001 and peak<.29 and movement>.012 and worst<.015)
		actor.position+=Vector3.RIGHT*25.
		actor.pose(8.,0.,0.,0.)
		assert(tail.speed[-1].is_zero_approx() and tail.offsets[-1].length()<.28)
		actor.free()
	print("PASS anchored ponytails, yaw, wind, length, back clearance, teleport and material isolation")
	quit()
