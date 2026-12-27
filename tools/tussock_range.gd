extends SceneTree
## Follow a footstep through a tall grass clump on the country map.
var out:=OS.get_environment("HANMO_OUT")
var atlas

func measure_roots(c,path:Vector3):
	var roots:=0
	var closest:=INF
	var largest_gap:=0.
	for tile in c.tiles.values():
		var eco=tile[1]
		for patch in eco.grass_cells.values():
			if patch==null:continue
			for node:MultiMeshInstance3D in patch.get_children():
				var mm:=node.multimesh
				if mm.mesh!=eco.shapes.sward:continue
				for i in mm.instance_count:
					var local:=mm.get_instance_transform(i).origin
					var at:=node.to_global(local)
					var gap:=at.distance_to(path)
					if gap>2.:continue
					roots+=1
					closest=minf(closest,gap)
					var floor_y:float=eco.hoof_height(Vector2(local.x,local.z))
					largest_gap=maxf(largest_gap,absf(floor_y-local.y))
	print("Short grass clusters within 2 m ",roots," nearest ",closest," height error ",largest_gap)

func _initialize():run.call_deferred()
func run():
	if out.is_empty():out="user://tussock_range"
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
	var best:=INF
	var batch:=Vector3.ZERO
	for tile in c.tiles.values():
		for patch in tile[1].grass_cells.values():
			if patch==null:continue
			for node in patch.get_children():
				if not node is MultiMeshInstance3D:continue
				var mm:MultiMesh=node.multimesh
				if mm.mesh!=tile[1].shapes.near_tussock:continue
				var center:Vector3=node.to_global(node.get_aabb().get_center())
				for i in mm.instance_count:
					var pose:=mm.get_instance_transform(i)
					var spot:Vector3=node.to_global(pose.origin)
					var cost:=spot.distance_to(start)*.13+spot.distance_to(center)-1.2*pose.basis.y.length()
					if cost<best:
						best=cost
						path=spot
						batch=center
	print("Country meadow ",path," from ",start," ",best)
	assert(best<40.)
	c.look_at_site(Vector2(path.x-1.6,path.z),2.,.0,.12)
	c.toggle_foot()
	assert(c.on_foot and not c.sailing)
	c.controls.hide()
	atlas.automatic=true
	var close:=OS.has_environment("HANMO_TWIST")
	for f in 120:
		c.move_target(Vector2(path.x+clampf((f-32)*.067,-1.6,1.85),path.z))
		atlas._process(1./24.)
		var range_m:=1.68+16.*smoothstep(30.,55.,f)*(1.-smoothstep(69.,106.,f))
		c.camera.global_position=path+Vector3(.07,.62,.78).normalized()*range_m
		c.camera.look_at(path+Vector3.UP*.13)
		c.camera.fov=rad_to_deg(2.*atan(.73/range_m))
		if close:
			c.camera.global_position=path+Vector3(.19,.36,1.22)
			c.camera.look_at(path+Vector3.UP*.169)
			c.camera.fov=29.
		if f==0:measure_roots(c,path)
		if f%8==0:
			var coord:Vector2i=Vector2i((Vector2(path.x,path.z)-c.tracks.area.position)*4.)
			print(f," batch distance ",batch.distance_to(c.camera.global_position)," bend ",c.tracks.image.get_pixelv(coord).r," phase ",c.tracks.blend)
			await RenderingServer.frame_post_draw
			var result:=root.get_texture().get_image().save_png(out.path_join("%03d.png"%f))
			assert(result==OK)
		await process_frame
	atlas.queue_free()
	await process_frame
	quit()
