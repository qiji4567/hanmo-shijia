extends SceneTree
func _initialize():call_deferred("run")

func run():
	for style in 5:
		var stand=Node3D.new()
		root.add_child(stand)
		stand.position=Vector3(11,0,-.445)
		stand.scale=Vector3.ONE*.993
		stand.rotation.y=PI
		var model=preload("res://luoyang/person.gd").new()
		stand.add_child(model)
		model.build(style,17+style,false)
		model.rotation.y=PI
		var item=preload("res://atlas/stall_sample.gd").new()
		root.add_child(item)
		item.setup(style%3,Vector3(11.148,.894,.121))
		model.activity="show_goods"
		var returned=false
		var nearest=1.
		for i in 300:
			model.trade_rest=model.to_local(item.rest-Vector3.UP*.039)
			model.follow(i/30.,stand.position,0.,Vector2.ZERO,false)
			item.present(model,true)
			nearest=minf(nearest,(model.palm(1)+Vector3.UP*.039).distance_to(item.rest))
			if item.lifts>0 and model.trade_beat>4.4 and item.position.is_equal_approx(item.rest):returned=true
		print(style," sample ",item.lifts," lifted ",item.highest," m; nearest ",nearest," m, returned ",returned)
		assert(item.lifts>0 and item.highest>.2 and returned)
		item.present(null,false)
		assert(not item.visible and not item.held)
		item.free()
		stand.free()
		await process_frame
	print("PASS picking up, displaying and returning goods")
	quit()
