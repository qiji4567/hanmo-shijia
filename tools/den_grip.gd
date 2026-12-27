extends SceneTree
## Follow the carrying parent, then watch both pups return to the food.
const Archive=preload("res://atlas/atlas_save.gd")
var out:=OS.get_environment("HANMO_OUT")
func _initialize():run.call_deferred()
func run():
	if out.is_empty():out="user://den_grip"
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
	var cam=d.camera
	var rig=w.wolves[0].rig
	for f in 168:
		atlas._process(1./24.)
		var head:Transform3D=rig.global_transform*rig.get_bone_global_pose(rig.HEAD)
		var nose:Vector3=rig.global_transform*rig.muzzle_point()
		var clump:Vector3=w.to_global(w.DEN_TABLE)
		var open:=smoothstep(10.,34.,f)
		var family:=smoothstep(34.,75.,f)
		var jaw:=nose+head.basis*Vector3(-.084,-.008,.012)
		var near:=jaw+head.basis*Vector3(.54,.06,.62)
		var center:=clump+Vector3(0.,.155+.14*family,0.)
		var offset:=Vector3(1.23+.87*family,.47+.24*family,-.42+1.04*family)
		cam.global_position=near.lerp(center+offset,open)
		cam.look_at(jaw.lerp(center,open))
		cam.fov=32.+7.*family
		await RenderingServer.frame_post_draw
		if f in [0,5,10,16,21,25,27,29,31,33,36,44,56,70,88,112,140,164]:
			assert(root.get_texture().get_image().save_png(out.path_join(str(f)+".png"))==OK)
			print(f," ",w.drop_age," ",w.wolves[0].activity," ",w.pups[0].activity," ",w.pack_fullness)
		await process_frame
	atlas.queue_free()
	await process_frame
	quit()
