extends SceneTree
## Follow a pedestrian through an existing flower clump on the country map.
var out:=OS.get_environment("HANMO_OUT")
var atlas

func _initialize():run.call_deferred()
func run():
	if out.is_empty():out="res://docs/世界生态实录/54-草茎"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.set_process(false)
	atlas.automatic=false
	atlas.focus=atlas.relief.lonlat(115.25,35.38)
	atlas.open_country(.003)
	var c=atlas.country
	var deer:Dictionary={}
	for i in 28:
		atlas.present_country(0.)
		for tile in c.tiles.values():
			if not tile[1].herd.is_empty():
				deer=tile[1].herd[0]
				break
		if not deer.is_empty():break
	assert(not deer.is_empty())
	var start:Vector3=deer.body.global_position
	c.look_at_site(Vector2(start.x,start.z),3.8,deer.body.rotation.y+.45,.14)
	c.view_radius=c.radius
	c.watch_wildlife()
	for i in 18:atlas.present_country(0.)
	var path:=Vector3.ZERO
	var clump:=Transform3D.IDENTITY
	var blooms:Mesh
	var macro:=OS.has_environment("HANMO_COROLLA")
	var best:=INF
	for tile in c.tiles.values():
		for patch in tile[1].grass_cells.values():
			if patch==null or not patch.has_node("Blossoms"):continue
			var flowers=patch.get_node("Blossoms")
			var mm:MultiMesh=flowers.multimesh
			for i in mm.instance_count:
				var spot:Vector3=flowers.to_global(mm.get_instance_transform(i).origin)
				var cost:=spot.distance_to(start)
				if cost<best:
					best=cost
					path=spot
					clump=flowers.global_transform*mm.get_instance_transform(i)
					blooms=mm.mesh
	print("Country meadow ",path," from ",start," ",best)
	assert(best<40.)
	var top:=path
	if macro:
		var points:PackedVector3Array=blooms.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for point in points:
			var world:=clump*point
			if world.y>top.y:top=world
		print("Highest bloom ",top)
	c.look_at_site(Vector2(path.x-1.6,path.z),2.,.0,.12)
	c.toggle_foot()
	assert(c.on_foot and not c.sailing)
	c.controls.hide()
	atlas.automatic=true
	for f in 120:
		c.move_target(Vector2(path.x+clampf((f-32)*.067,-1.6,1.85),path.z))
		atlas._process(1./24.)
		c.camera.global_position=path+Vector3(.16,.37,.89)
		c.camera.look_at(path+Vector3.UP*.13)
		c.camera.fov=41.
		if macro:
			var pull:=smoothstep(8.,33.,f)*(1.-smoothstep(68.,109.,f))
			var aim:=top.lerp(path+Vector3.UP*.12,pull)
			c.camera.global_position=aim+Vector3(.052,.185,.264).lerp(Vector3(.17,.49,.78),pull)
			c.camera.look_at(aim)
			c.camera.near=.018
		if f%8==0:
			var coord:Vector2i=Vector2i((Vector2(path.x,path.z)-c.tracks.area.position)*4.)
			print(f," bend ",c.tracks.image.get_pixelv(coord).r," phase ",c.tracks.blend)
			await RenderingServer.frame_post_draw
			var result:=root.get_texture().get_image().save_png(out.path_join("%03d.png"%f))
			assert(result==OK)
		await process_frame
	atlas.queue_free()
	await process_frame
	quit()
