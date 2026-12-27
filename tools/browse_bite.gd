extends SceneTree
## Film the buck currently tracked by the wildlife menu, without posing it.
func _initialize():run.call_deferred()

func run():
	var out:=OS.get_environment("HANMO_OUT")
	if out.is_empty():out="user://browse_bite"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.set_process(false)
	atlas.automatic=false
	atlas.visit(0)
	var d=atlas.district
	d.fill_animal_menu()
	d.follow_animal(0)
	d.set_clean_view(true)
	var deer:Dictionary=d.nature.wildlife.animals[0]
	var body:Node3D=deer.body
	var rig=deer.rig
	var frames:=0
	var last:Vector3=Vector3.INF
	for f in 144:
		atlas._process(1./24.)
		var nose:Vector3=body.to_global(rig.muzzle_point())
		var focus:=nose+Vector3.UP*.059-body.global_basis.x*.052
		last=focus if not last.is_finite() else last.lerp(focus,.34)
		var pull:=smoothstep(77.,142.,f)
		var arm:=Vector3(.56,.17,-.46).lerp(Vector3(.86,.57,-2.04),pull)
		d.camera.global_position=last+body.global_basis*arm
		d.camera.look_at(last+Vector3.UP*.28*pull-body.global_basis.x*.52*pull)
		d.camera.near=.035
		d.camera.fov=36.
		var leaves=rig.get_node_or_null("Browse")
		var carrying:bool=leaves!=null and leaves.visible
		if carrying:frames+=1
		if f%6==0:
			if carrying:
				print("lips ",leaves.global_position," uv ",d.camera.unproject_position(leaves.global_position)," span ",leaves.length_left," axis ",leaves.global_basis.z," drawn ",leaves.is_visible_in_tree())
			print(f," ",deer.activity," pad ",nose.y," cropped ",d.nature.tracks.cropped(nose)," carry ",carrying)
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(out.path_join(str(f)+".png"))==OK)
		await process_frame
	print("carrying ",frames," / 144")
	atlas.queue_free()
	await process_frame
	quit()
