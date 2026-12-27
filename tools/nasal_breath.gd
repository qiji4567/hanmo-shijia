extends SceneTree
## Hold the campaign clock and follow the actual head bone through a breath.
const Archive=preload("res://atlas/atlas_save.gd")
var out:=OS.get_environment("HANMO_OUT")
func _initialize():run.call_deferred()
func run():
	if out.is_empty():out="user://nasal_breath"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.set_process(false)
	atlas.automatic=false
	var slot:=OS.get_environment("HANMO_DEN_SLOT")
	if slot.is_empty():
		atlas.advance_time(24.*60.)
		atlas.visit(atlas.scenario.cities.find_custom(func(c):return c[0]=="邺"))
	elif not Archive.new(slot).load_atlas(atlas):
		quit(1)
		return
	var d=atlas.district
	d.set_clean_view(true)
	var w=d.nature.wildlife
	assert(w.population.day==60 and w.pups.size()==2)
	for f in 6:atlas._process(1./24.)
	var cam=d.camera
	var pup=w.pups[0].rig
	var before:Transform3D=pup.global_transform*pup.get_bone_global_pose(pup.HEAD)
	var match_aim:=before*Vector3(.07,.012,.071)
	cam.global_position=match_aim+before.basis*Vector3(.438,.18,.92)
	cam.look_at(match_aim)
	cam.fov=34.
	for step in 3:await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(out.path_join("同机位.png"))==OK)
	await process_frame
	# The first adult has a mouthful of food and cannot show its nasal rim.
	var subjects={"幼狼":w.pups[0],"成狼":w.wolves[1],"鹿":w.animals[0]}
	for label in subjects:
		var rig=subjects[label].rig
		rig.breath_phase=0.
		for f in 42:
			rig.pose(f/24.-rig.offset,1./24.,0.,0.,0.,.24,false,Callable(),.28)
			var head:Transform3D=rig.global_transform*rig.get_bone_global_pose(rig.HEAD)
			var aim:Vector3=rig.global_transform*rig.muzzle_point()+head.basis*Vector3(-.065,.022,.017)
			cam.global_position=aim+head.basis*Vector3(.396,.077,.298)
			cam.look_at(aim)
			cam.fov=28.
			await RenderingServer.frame_post_draw
			if f in [0,8,26]:
				assert(root.get_texture().get_image().save_png(out.path_join(label+str(f)+".png"))==OK)
				print(label," ",f," ",rig.coat.get_shader_parameter("nasal_flare"))
			await process_frame
	atlas.queue_free()
	await process_frame
	quit()
