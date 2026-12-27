extends SceneTree
## Approach a hanging branch from land looking out over the river.
func _initialize():run.call_deferred()

func run():
	var out:=OS.get_environment("HANMO_OUT")
	if out.is_empty():out="user://willow_breeze"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.set_process(false)
	atlas.automatic=false
	var index:int=atlas.scenario.cities.find_custom(func(c):return c[0]=="柳溪村")
	atlas.visit(index)
	var d=atlas.district
	d.set_clean_view(true)
	d.select_view(8)
	var tree:=Transform3D.IDENTITY
	var crown:Mesh
	var best:=INF
	for group in d.nature.deciduous_crowns.get_children():
		if not group is MultiMeshInstance3D or group.material_override!=d.nature.willow_leaf:continue
		if group.visibility_range_begin>0. or group.visibility_range_end<70.:continue
		var mm:MultiMesh=group.multimesh
		for i in mm.instance_count:
			var tr:Transform3D=group.global_transform*mm.get_instance_transform(i)
			var p:=tr.origin
			var offset:float=p.x-d.land.river_x(p.z)
			if absf(offset)<30. or absf(offset)>48.:continue
			var rank:=absf(p.z+48.)+absf(offset)*.25
			if rank<best:
				best=rank
				tree=tr
				crown=mm.mesh
	assert(crown!=null)
	var near:=Vector3(signf(tree.origin.x-d.land.river_x(tree.origin.z)),0.,.16).normalized()
	var aim:=Vector3.INF
	var data:=crown.surface_get_arrays(0)
	var points:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var uv:PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
	best=-INF
	for i in points.size():
		if uv[i].y<.48:continue
		var tip:=tree*points[i]
		var rel:=tip-tree.origin
		var score:=rel.dot(near)-.52*absf(rel.y-2.6)
		if score>best:
			best=score
			aim=tip+Vector3.UP*.34
	# Repeat the inspection of the original outer shoot after adding
	# new branches that could otherwise change the automatic selection.
	if OS.has_environment("HANMO_WILLOW_REPEAT"):
		aim=tree.origin+Vector3(5.0468,4.864398,-.94753)
	print("柳溪村 ",tree.origin," branch ",aim," facing ",near)
	var probe:=OS.has_environment("HANMO_SCOUT")
	for f in 144:
		atlas._process(1./24.)
		var zoom:=smoothstep(0.,62.,f)*(1.-smoothstep(103.,143.,f))
		var arm:=near.rotated(Vector3.UP,lerpf(.43,-.31,smoothstep(.0,143.,f)))
		var subject:=aim.lerp(tree.origin+Vector3.UP*3.77,.51*(1.-zoom))
		d.camera.global_position=subject+arm*lerpf(7.6,1.28,zoom)+Vector3.UP*(.6+.21*zoom)
		d.camera.look_at(subject)
		d.camera.fov=40.
		if probe and f not in [0,48,72,96,143]:continue
		if f%12==0 or f==143:
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(out.path_join(str(f)+".png"))==OK)
			print(f," wind ",d.nature.willow_leaf.get_shader_parameter("plant_wind"))
		await process_frame
	atlas.queue_free()
	await process_frame
	quit()
