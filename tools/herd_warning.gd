extends SceneTree
## A walker stands inside the first grazing lane's alarm radius only.
func _initialize():run.call_deferred()
func run():
	var out:=OS.get_environment("HANMO_OUT")
	if out.is_empty():out="res://docs/世界生态实录/43-群警"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.set_process(false)
	atlas.automatic=false
	atlas.focus=atlas.relief.lonlat(115.25,35.38)
	atlas.open_country(.003)
	var c=atlas.country
	var eco
	for i in 30:
		atlas.present_country(0.)
		for tile in c.tiles.values():
			if tile[1].herd.size()==3:
				eco=tile[1]
				break
		if eco!=null:break
	assert(eco!=null)
	var road:=OS.get_environment("HANMO_ROAD_CLOCK")=="1"
	var first:Dictionary=eco.herd[0]
	var across:Vector2=first.home.direction_to(eco.herd[1].home)
	var foot:Vector2=first.home-across*10.7+first.dir*3.
	var anchor:Vector3=eco.to_global(Vector3(foot.x,0.,foot.y))
	c.look_at_site(Vector2(anchor.x,anchor.z),3.,.3,.2)
	c.view_radius=c.radius
	c.controls.hide()
	for i in 12:atlas.present_country(.04)
	atlas.automatic=true
	var side:=Vector3(across.x,0.,across.y)
	var forward:=Vector3(first.dir.x,0.,first.dir.y)
	var aim:=Vector3.ZERO
	var bend_view:=OS.has_environment("HANMO_BEND")
	var signal_view:=OS.has_environment("HANMO_FLAG")
	for f in 131:
		if f==25:c.toggle_foot()
		atlas.advance_time(1./86400. if road else 1./480.)
		atlas.present_country(1./24.)
		var mid:=Vector3.ZERO
		for deer in eco.herd:mid+=deer.body.global_position/3.
		aim=aim.lerp(mid+Vector3.UP*.89,1. if f==0 else .22)
		c.camera.global_position=aim+(forward*.86-side*.51)*11.1+Vector3.UP*3.1
		c.camera.look_at(aim)
		c.camera.fov=42.
		if signal_view:
			var body:Node3D=first.body
			var back:=body.global_basis.x.normalized()
			var rear:=body.global_position+Vector3.UP*body.scale.y*.93-back*.46
			var wide:=smoothstep(58.,104.,f)
			var camera_arm:=(-side*1.95+forward*.66+Vector3.UP*.37)
			c.camera.global_position=(rear+camera_arm).lerp(aim-side*8.+forward*3.+Vector3.UP*2.3,wide)
			c.camera.look_at(rear.lerp(aim,wide))
			c.camera.fov=37.
			if f%5==0:print("signal ",f," ",first.rig.tail_signal," tip ",first.rig.tail_tip)
		if bend_view:
			var body:Node3D=first.body
			var chest:=body.global_position+Vector3.UP*body.scale.y*1.03
			var arm:=-side*3.32+forward*1.22+Vector3.UP*1.47
			c.camera.global_position=chest+arm
			c.camera.look_at(chest)
			c.camera.fov=36.
			if f%2==0:
				var rig=first.rig
				print(f," yaw rate ",rig.foot_yaw," m/s ",rig.last_speed," ribs ",rig.get_bone_pose_rotation(rig.RIBS).get_euler())
		if road and f>=25 and f<=43:
			print("witness ",f," age ",first.watch_age," listeners ",eco.herd[1].alert," ",eco.herd[2].alert)
		if f%5==0:
			print(f," ",first.activity," ",eco.herd[1].activity," ",eco.herd[2].activity)
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(out.path_join("%03d.png"%f))==OK)
		await process_frame
	atlas.close_country()
	atlas.queue_free()
	await process_frame
	quit()
