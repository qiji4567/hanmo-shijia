extends SceneTree
const Sickle=preload("res://atlas/harvest_sickle.gd")
func _initialize():call_deferred("run")
func run():
	for style in 5:
		var body=preload("res://luoyang/person.gd").new()
		root.add_child(body)
		body.build(style,11+style,false)
		body.activity="reap"
		var tool=MeshInstance3D.new()
		tool.mesh=Sickle.mesh()
		root.add_child(tool)
		var previous=Vector3.INF
		var longest=0.
		var low=INF
		var high=-INF
		var span=INF
		var draw=0.
		var support=0
		var reach=-INF
		for k in 142:
			if k==119:body.activity="carry_sickle"
			body.pose(k/24.,k*.15,1.,0.)
			Sickle.hold(body,tool)
			assert(tool.global_position.distance_to(body.palm(0))<.001)
			var tip=tool.to_global(Sickle.TIP)
			var heel=tool.to_global(Sickle.HEEL)
			if previous!=Vector3.INF:longest=maxf(longest,tip.distance_to(previous))
			previous=tip
			if k<12 or k>=119:continue
			low=minf(low,tip.y)
			high=maxf(high,tip.y)
			var near=Geometry3D.get_closest_point_to_segment(body.palm(1),tip,heel)
			span=minf(span,near.distance_to(body.palm(1)))
			if body.gather_grip>.8 and body.palm(1).y>tip.y+.16:
				support+=1
				reach=maxf(reach,tip.x)
				draw=maxf(draw,reach-tip.x)
		print("style ",style," blade ",low," .. ",high," support ",support," space ",span," sweep ",draw," max delta ",longest)
		assert(support>21 and span>.19 and draw>.19 and longest<.17)
		assert(low>.07 and low<.56 and high-low>.14)
		tool.free()
		body.free()
	print("PASS reaping arc, stem hand, carry transition and grip")
	quit()
