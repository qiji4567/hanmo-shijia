extends SceneTree
## Side view of a grazing deer in the streamed country map.
var out:=OS.get_environment("HANMO_OUT")
var atlas

func _initialize():run.call_deferred()
func run():
	if out.is_empty():out="res://docs/世界生态实录/47-坡地"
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
	for f in 120:
		atlas.advance_time(1./480.)
		atlas.present_country(1./24.)
		var body:Node3D=deer.body
		var tip:Vector3=body.to_global(deer.rig.muzzle_point())
		var aim:=body.to_global(Vector3(.805,.34,0.))
		var distance:=smoothstep(14.,114.,f)
		c.camera.global_position=aim+body.global_basis*Vector3(.58-.30*distance,.23,1.58+.84*distance)
		c.camera.look_at(aim+body.global_basis*Vector3(-.38,.14,0.)*distance)
		c.camera.fov=41.
		if f%8==0:
			var ground:float=c.land.drawn_height_at(tip.x,tip.z)
			print(f," ",deer.activity," ",deer.rig.graze," ",body.global_position," rise=",ground-body.global_position.y," gap=",tip.y-ground," target=",deer.get("tuft")," turn=",deer.rig.browse_yaw)
			await RenderingServer.frame_post_draw
			var result:=root.get_texture().get_image().save_png(out.path_join("%03d.png"%f))
			assert(result==OK)
		await process_frame
	quit()
