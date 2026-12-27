extends SceneTree
var slope:=Vector2.ZERO
func terrain(x:float,z:float):return slope.dot(Vector2(x,z))
func _initialize():call_deferred("run")
func run():
	var root_actor=Node3D.new()
	root.add_child(root_actor)
	var body=load("res://luoyang/person.gd").new()
	root_actor.add_child(body)
	body.build(3,29,false)
	body.ground_height=terrain
	var frame=0
	for tangent in [Vector2(.12,.20),Vector2(-.07,-.16),Vector2(.15,0.)]:
		slope=tangent
		var maximum=0.
		var samples=0
		for k in 180:
			var z=-frame*.92/60.
			root_actor.position=Vector3(0.,terrain(0,z),z)
			body.follow(frame/60.,root_actor.position,0.,Vector2.ZERO,true)
			frame+=1
			if k<16:continue
			for j in 2:
				var u=fposmod(body.phase/PI+(1-j),2.)
				if u<.16 or u>.73:continue
				var foot=body.global_transform*body.rig.get_bone_global_pose(body.limbs[j]+6)
				for point in [Vector3(-.044,-.08,.176),Vector3(.044,-.08,-.064)]:
					var sole=foot*point
					maximum=maxf(maximum,absf(sole.y-terrain(sole.x,sole.z)))
					samples+=1
		print("grade ",slope," worst support plane error m ",maximum," n ",samples)
		assert(maximum<.003 and samples>100)
	print("PASS toe and heel planting uphill, downhill and on a cross slope")
	quit()
