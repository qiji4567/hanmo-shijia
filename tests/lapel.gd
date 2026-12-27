extends SceneTree
func _initialize():call_deferred("run")

func run():
	for style in 5:
		var body=preload("res://luoyang/person.gd").new()
		root.add_child(body)
		body.build(style,24+style,false)
		var r=body.rig
		var tunic=r.body_parts[0].mesh
		var surface=1 if style<3 else 0
		var a=tunic.surface_get_arrays(surface)
		var original=body.meshes["Tunic"+str(style)].surface_get_arrays(surface)[0].size()
		var points=a[Mesh.ARRAY_VERTEX]
		var weights=a[Mesh.ARRAY_WEIGHTS]
		var bones=a[Mesh.ARRAY_BONES]
		var peak=0.
		var nape=0
		for i in range(original,points.size()):
			var p=points[i]
			if p.y<1.48:continue
			nape+=1
			assert(bones[i*4]==r.CHEST and bones[i*4+1]==r.NECK)
			assert(weights[i*4]>.55 and weights[i*4+1]>.3)
		assert(nape>26)
		body.activity="show_goods"
		body.customer.target=Vector3(1.,1.73,1.7)
		for k in 154:
			body.pose(k/24.,0.,0.,0.)
			assert(body.palm(1).is_finite())
			var chest=r.get_bone_global_pose(r.CHEST)*r.binding.get_bind_pose(r.CHEST)
			var neck=r.get_bone_global_pose(r.NECK)*r.binding.get_bind_pose(r.NECK)
			for i in range(original,points.size(),6):
				var p=points[i]
				var delta=(chest*p).distance_to(neck*p)*weights[i*4+1]
				peak=maxf(peak,delta)
		print(style," nape ",nape," offset ",peak)
		assert(peak>.0001 and peak<.015)
		body.free()
	print("PASS collar skin follows chest and neck on five tunics")
	quit()
