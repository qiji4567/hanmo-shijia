extends SceneTree
## Anatomical details during live foraging and alert head lift.
var out:=OS.get_environment("HANMO_OUT")
var atlas

func _initialize():run.call_deferred()
func run():
	if out.is_empty():out="res://docs/世界生态实录/53-分区茸毛"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.set_process(false)
	atlas.automatic=false
	atlas.focus=atlas.relief.lonlat(114.1,44.6)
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
	for f in 75:
		if f==44:
			var here:Vector3=deer.body.global_position
			c.look_at_site(Vector2(here.x+3.,here.z),2.,0.,.12)
			c.toggle_foot()
		atlas.advance_time(1./480.)
		atlas.present_country(1./24.)
		if f not in [12,37,49]:continue
		var body:Node3D=deer.body
		var aim:=body.to_global(Vector3(.27,.42,0.) if f==12 else Vector3(.46,.84 if f==37 else 1.19,0.))
		c.camera.global_position=aim+body.global_basis*(Vector3(.21,.026,1.04) if f==12 else Vector3(.67,.16,1.42))
		c.camera.look_at(aim)
		c.camera.fov=38.
		print(f," ",deer.activity," ",deer.breed," ",deer.stag," ",deer.rig.graze)
		for frame in 2:await process_frame
		await RenderingServer.frame_post_draw
		var result:=root.get_texture().get_image().save_png(out.path_join("%03d.png"%f))
		assert(result==OK)
	quit()
