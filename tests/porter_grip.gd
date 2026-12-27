extends SceneTree
const Person=preload("res://luoyang/person.gd")
func _initialize():run.call_deferred()
func run():
	for style in [0,3]:
		var actor=Node3D.new()
		root.add_child(actor)
		actor.scale=Vector3.ONE*(.97 if style==0 else 1.039)
		var body=Person.new()
		actor.add_child(body)
		body.build(style,31+style,false)
		var pole=Node3D.new()
		actor.add_child(pole)
		var worst=0.
		var angle=0.
		var distance=0.
		for k in 201:
			var t=k/24.
			actor.rotation.y=PI*smoothstep(2.6,4.5,t)
			var go=t<2.6 or t>4.5
			if go:actor.position-=actor.basis.z*.7/24.
			body.activity="carry"
			body.follow(t,actor.position,0.,Vector2.ZERO,go)
			body.carry_pole(pole)
			var hand=body.rig.get_bone_global_pose(body.limbs[1]+3)
			var grip=body.global_transform*(hand*body.POLE_CENTER)
			var local=pole.to_local(grip)-body.POLE_REST
			var wrist=body.rig.get_bone_pose_rotation(body.limbs[1]+3)
			angle=maxf(angle,(wrist*Vector3.DOWN).angle_to(Vector3.DOWN))
			worst=maxf(worst,Vector2(local.x,local.y).length())
			distance=maxf(distance,absf(local.z))
			assert(absf(local.z)>.295 and absf(local.z)<.34)
			assert(body.haft_active and body.hold.y==1.)
		print("porter style ",style," error mm ",1000.*worst," grip ",distance," wrist ",rad_to_deg(angle))
		assert(worst<.0002 and angle<deg_to_rad(48.))
		body.activity=""
		body.carry_pole(pole)
		assert(not body.haft_active)
		actor.free()
	print("PASS loaded shoulder hand contact, stop, turn, cuffs, both porter styles")
	quit()
