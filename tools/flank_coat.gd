extends SceneTree
## Inspect the same living animal from its shoulder to the whole flank.
func _initialize():run.call_deferred()
func run():
	var out:=OS.get_environment("HANMO_OUT")
	if out.is_empty():out="user://flank_coat"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.visit(0)
	atlas.set_process(false)
	atlas.automatic=false
	var d=atlas.district
	d.select_view(7)
	d.set_clean_view(true)
	var w=d.nature.wildlife
	var cam:Camera3D=d.camera
	var quick:=OS.has_environment("HANMO_COAT_STILLS")
	for key in ["鹿","狼"]:
		var animal:Dictionary=w.animals[0] if key=="鹿" else w.wolves[0]
		var body:Node3D=animal.body
		var height:=.915 if key=="鹿" else .718
		for f in 84:
			atlas._process(1./24.)
			if quick and f%12!=0:continue
			var blend:=smoothstep(6.,81.,f)
			var aim:=Vector3(.205,height,.145).lerp(Vector3(.046,height-.024,0.),blend)
			var arm:=Vector3(.136,.112,.428).lerp(Vector3(.71,.57,3.47),blend)
			cam.global_position=body.to_global(aim+arm)
			cam.look_at(body.to_global(aim))
			cam.fov=36.
			cam.near=.016
			if f%12==0:
				print(key," ",f," ",animal.activity," distance ",arm.length())
				await RenderingServer.frame_post_draw
				assert(root.get_texture().get_image().save_png(out.path_join(key+str(f)+".png"))==OK)
			await process_frame
	atlas.queue_free()
	await process_frame
	quit()
