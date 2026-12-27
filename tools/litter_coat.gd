extends SceneTree
## Inspect the two siblings in the campaign den. Change only coat maturity for
## the controlled comparison, keeping height, weather and pose identical.
const Archive=preload("res://atlas/atlas_save.gd")
var out:=OS.get_environment("HANMO_OUT")
func _initialize():run.call_deferred()
func run():
	if out.is_empty():out="user://litter_coat"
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
	for i in 2:
		var pup:Dictionary=w.pups[i]
		var rig=pup.rig
		var cam=d.camera
		var head:Transform3D=rig.global_transform*rig.get_bone_global_pose(rig.HEAD)
		var aim:=head*Vector3(.07,.012,.071)
		for side in [1.,-1.]:
			cam.global_position=aim+head.basis*Vector3(.438,.18,.92*side)
			cam.look_at(aim)
			cam.fov=34.
			for age in [20,91,204]:
				rig.set_litter_age(age/210.)
				var name:="%d-%d-%d"%[i,int(side),age]
				for f in 3:await process_frame
				await RenderingServer.frame_post_draw
				var image:=root.get_texture().get_image()
				assert(image.save_png(out.path_join(name+".png"))==OK)
				print(name," ",rig.coat.get_shader_parameter("puppy_coat")," ",rig.coat.get_shader_parameter("wolf_family"))
		rig.set_litter_age(20./210.)
	atlas.queue_free()
	await process_frame
	quit()
