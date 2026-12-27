extends SceneTree
## Side view of a grazing deer in the streamed country map.
var out:=OS.get_environment("HANMO_OUT")
var atlas

func _initialize():run.call_deferred()
func run():
	if out.is_empty():out="res://docs/世界生态实录/28-肩颈"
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
	for i in 18: atlas.present_country(0.)
	c.controls.hide()
	atlas.automatic=true
	for f in 144:
		if f==56:
			var here:Vector3=deer.body.global_position
			c.look_at_site(Vector2(here.x+3.,here.z),2.,0.,.12)
			c.toggle_foot()
			assert(c.on_foot)
		atlas._process(1./24.)
		var body:Node3D=deer.body
		var aim:=body.to_global(Vector3(.24,.84+.16*smoothstep(40.,56.,f),0.))
		c.camera.global_position=aim+body.global_basis*Vector3(.36,.14,2.51)
		c.camera.look_at(aim)
		c.camera.fov=41.+10.*smoothstep(40.,56.,f)
		if f%8==0 or f in [55,57,59,61]:
			print(f," ",deer.activity," ",deer.rig.graze," ",body.global_position)
			await RenderingServer.frame_post_draw
			var result:=root.get_texture().get_image().save_png(out.path_join("%03d.png"%f))
			assert(result==OK)
		await process_frame
	quit()
