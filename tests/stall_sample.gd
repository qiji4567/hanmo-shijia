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
		var tightest=2.
		var tips=[2.,2.,2.,2.,2.]
		var furthest=0.
		var frames=0
		for i in 300:
			model.trade_rest=model.to_local(item.rest-Vector3.UP*item.support_height)
			model.follow(i/30.,stand.position,0.,Vector2.ZERO,false)
			item.present(model,true)
			if item.held and model.trade_beat>2. and model.trade_beat<3.65:
				var r=model.rig
				var to_item=item.global_transform.affine_inverse()*model.global_transform
				var shape:Vector3=[Vector3(.063,.053,.063),Vector3(.068,.069,.068),Vector3(10.,.054,.054)][item.kind]
				for digit in 5:
					var first=r.digit_base(1,digit)
					var a=to_item*r.get_bone_global_pose(first).origin
					var b=to_item*r.get_bone_global_pose(first+1)
					var c=b*(Vector3.DOWN*r.FINGER_LENGTH[digit]*.48)
					var padded=shape+Vector3.ONE*(.011 if digit==4 else .009)
					var gap=minf(item.Grip.distance_to_axis(a,b.origin,padded),item.Grip.distance_to_axis(b.origin,c,padded))
					tips[digit]=minf(tips[digit],gap)
					tightest=minf(tightest,gap)
					furthest=maxf(furthest,gap)
				frames+=1
			nearest=minf(nearest,(model.palm(1)+Vector3.UP*item.support_height).distance_to(item.rest))
			if item.lifts>0 and model.trade_beat>4.4 and item.position.is_equal_approx(item.rest):returned=true
		print(style," sample ",item.lifts," lifted ",item.highest," m; nearest ",nearest," m, returned ",returned)
		print("held frames ",frames," envelope min ",tightest," max ",furthest," fingers ",tips)
		assert(frames>35 and tightest>=.9999 and furthest<1.012)
		assert(item.lifts>0 and item.highest>.2 and returned)
		item.present(null,false)
		assert(not item.visible and not item.held)
		item.free()
		stand.free()
		await process_frame
	print("PASS picking up, displaying and returning goods")
	quit()
