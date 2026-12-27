extends SceneTree
## Traverse a seeded clump of real sedges outside the main wildlife clearing.
var out:=OS.get_environment("HANMO_OUT")
func _initialize():run.call_deferred()
func run():
	var town:=OS.get_environment("HANMO_BANK")
	if town.is_empty():town="竹里村"
	if out.is_empty():out="user://bank_steps"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.set_process(false)
	atlas.automatic=false
	var index:int=atlas.scenario.cities.find_custom(func(c):return c[0]==town)
	assert(index>=0)
	atlas.visit(index)
	var d=atlas.district
	d.set_clean_view(true)
	if not d.third_person:d.toggle_third_person()
	var aim:=Vector3.ZERO
	var best:=INF
	for group in d.nature.get_children():
		if not group is MultiMeshInstance3D or group.material_override!=d.nature.meadow:continue
		var mm:MultiMesh=group.multimesh
		for k in mm.instance_count:
			var tr:=mm.get_instance_transform(k)
			var spot:Vector3=group.to_global(tr.origin)
			var width:float=spot.x-d.land.river_x(spot.z)
			if width<30. or width>36. or d.land.height_at(spot.x,spot.z)< -1.12:continue
			var rank:=absf(spot.z+49.)+.71*absf(width-32.)-2.*tr.basis.y.length()
			if rank<best:
				best=rank
				aim=spot
	assert(best<160. and not d.nature.tracks.area.has_point(Vector2(aim.x,aim.z)))
	print(town," water edge ",aim," rank ",best)
	d.start_walk(aim+Vector3.BACK*2.4)
	for f in 132:
		var pos:=aim+Vector3.BACK*clampf((35.-f)*.079,-3.9,2.4)
		pos.y=d.walk_height(pos.x,pos.z)
		d.walker.velocity=(pos-d.walker.position)*24.
		d.heading=0.
		d.walker.position=pos
		atlas._process(1./24.)
		var cam=d.camera
		cam.global_position=aim+Vector3(1.67,.76,.31)
		cam.look_at(aim+Vector3(0.,.34,0.))
		cam.fov=39.
		await RenderingServer.frame_post_draw
		if f in [4,20,29,34,38,43,47,52,58,66,74,82,89,97,112,128]:
			var marks=d.nature.tracks
			if "verge" in d.nature:marks=d.nature.verge
			var pixel:=Vector2i((Vector2(aim.x,aim.z)-marks.area.position)*marks.PIXELS)
			var force:float=marks.image.get_pixelv(pixel).r if marks.area.has_point(Vector2(aim.x,aim.z)) else 0.
			print(f," pressure ",force," blend ",marks.blend)
			assert(root.get_texture().get_image().save_png(out.path_join(str(f)+".png"))==OK)
		await process_frame
	atlas.queue_free()
	await process_frame
	quit()
