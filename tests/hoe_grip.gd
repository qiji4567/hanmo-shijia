extends SceneTree
func _initialize():call_deferred("run")
func run():
	for style in [0,1,3]:
		var body=load("res://luoyang/person.gd").new()
		root.add_child(body)
		body.build(style,4,false)
		body.activity="hoe"
		var tool=Node3D.new()
		root.add_child(tool)
		var edge=Vector3(0,-.176,-.87)
		var lowest=1.
		var highest=0.
		var error=0.
		var grip=0.
		var span=1.
		for k in 192:
			body.pose(k/60.,0.,0.,0.)
			body.grip_hoe(tool,edge)
			if k<42:continue
			var tip=tool.to_global(edge)
			highest=maxf(highest,tip.y)
			lowest=minf(lowest,tip.y)
			error=maxf(error,absf(tip.y-body.blade_clearance))
			span=minf(span,body.palm(0).distance_to(body.palm(1)))
			for j in 2:
				var local=tool.to_local(body.palm(j))
				grip=maxf(grip,local.distance_to(Vector3(0.,0.,clampf(local.z,-.9,.25))))
		print("style ",style," height ",lowest," to ",highest," error ",error," grip ",grip," span ",span)
		assert(span>.14 and grip<.038 and lowest>-.018 and lowest<.032 and highest>.28)
		body.free()
		tool.free()
	print("PASS two-handed hoe stroke, grip span, soil contact and recovery")
	quit()
