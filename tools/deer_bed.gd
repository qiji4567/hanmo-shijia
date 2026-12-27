extends SceneTree
## Midday rest in a live country herd. Time-lapse the approach to noon.
var out:=OS.get_environment("HANMO_OUT")
var atlas

func _initialize():run.call_deferred()
func run():
	if out.is_empty():out="user://deer_bed"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.set_process(false)
	atlas.automatic=false
	atlas.focus=atlas.relief.lonlat(115.25,35.38)
	atlas.open_country(.003)
	var c=atlas.country
	var deer:Dictionary={}
	for i in 52:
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
	var cud:=OS.get_environment("HANMO_CUD")=="1"
	var start_hour:float=deer.sun_hour
	print("Start ",start_hour," animal ",deer.id," at ",start)
	atlas.advance_time(fposmod((12.45 if cud else 11.79)-start_hour,24.))
	atlas.present_country(0.)
	var body:Node3D=deer.body
	if OS.get_environment("HANMO_FOOT")=="1":
		var eye:=body.global_position+Vector3(21.,0.,.0)
		c.look_at_site(Vector2(eye.x,eye.z),3.8,0.,.12)
		c.toggle_foot()
		assert(c.on_foot and not c.sailing)
		c.controls.hide()
		for i in 4:atlas.present_country(0.)
	var heading:=body.rotation.y
	for f in (216 if cud else 120):
		atlas.advance_time(1./86400. if cud else (.006 if f<94 else 1./480.))
		atlas.present_country(1./24.)
		var centre:=body.global_position
		var floor_y:float=c.land.drawn_height_at(centre.x,centre.z)
		centre.y=floor_y+.81*body.scale.y
		if f%24==0:
			var shade=body.get_parent().shade_batch
			if shade:print("contact patches ",shade.used," eye range ",body.global_position.distance_to(c.camera.global_position))
		var side:=Vector3(3.18,.71,1.93).rotated(Vector3.UP,heading-.59*smoothstep(12.,118.,f))
		if cud:
			var head:Transform3D=deer.rig.get_bone_global_pose(deer.rig.HEAD)
			centre=body.to_global(head.origin+Vector3(.093,-.02,0.))
			side=Vector3(.28,.06,1.22).rotated(Vector3.UP,heading+.65*smoothstep(0.,208.,f))
		elif OS.get_environment("HANMO_LOW")=="1":
			centre.y=floor_y+(.53-.22*smoothstep(0.,74.,f))*body.scale.y
			side=Vector3(.69,.21,2.59+.32*smoothstep(0.,115.,f)).rotated(Vector3.UP,heading)
		c.camera.global_position=centre+side*body.scale.y
		c.camera.look_at(centre)
		c.camera.fov=37.
		if f%8==0:
			assert(deer.alert==0.)
			var gaps:=[]
			var rig=deer.rig
			if cud:print("grind ",rig.grinding," swallow ",rig.swallow," jaw ",rig.get_bone_pose_rotation(rig.JAW).get_euler())
			for i in 4:
				var leg:Transform3D=rig.get_bone_global_pose(rig.LEGS+rig.JOINTS*i+3)
				var foot:Vector3=body.to_global(rig.sole_point(leg))
				gaps.append(snappedf(foot.y-c.land.drawn_height_at(foot.x,foot.z),.0001))
			print(f," yaw ",rad_to_deg(body.rotation.y)," base ",Vector2(body.position.x,body.position.z)," soles ",gaps," local ",deer.sun_hour," ",deer.activity," roll ",rad_to_deg(body.rotation.x)," height ",body.position.y-floor_y)
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(out.path_join(str(f)+".png"))==OK)
		await process_frame
	atlas.queue_free()
	await process_frame
	quit()
