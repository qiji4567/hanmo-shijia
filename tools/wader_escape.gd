extends SceneTree
## Main map, normal walking toggle. Only the filming camera follows the bird.
func _initialize() -> void: run.call_deferred()

func run():
	var out := OS.get_environment("HANMO_OUT")
	if out.is_empty(): out="res://docs/世界生态实录/36-水鸟"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	atlas.set_process(false)
	atlas.focus=Vector3(25.92296,atlas.relief.elevation(25.92296,8.844567),8.844567)
	atlas.open_country(.002)
	var c=atlas.country
	var bird:Dictionary
	for k in 29:
		atlas.present_country(0.)
		for tile in c.tiles.values():
			if not tile[1].birds.is_empty():
				bird=tile[1].birds[0]
				break
		if not bird.is_empty(): break
	assert(not bird.is_empty())
	var p:Vector3=bird.body.global_position
	var site:=Vector2(p.x,p.z)
	c.look_at_site(site,2.,.2,.2)
	c.view_radius=c.radius
	c.controls.hide()
	atlas.automatic=true
	var peck:=OS.get_environment("HANMO_BILL")=="1"
	var depths:=Vector3(INF,INF,0.)
	var wing:=OS.get_environment("HANMO_WING")=="1"
	var road:=OS.get_environment("HANMO_ROAD_CLOCK")=="1"
	print("road clock ",road)
	for f in (120 if peck else 158):
		if not peck and f==24: c.toggle_foot()
		if not peck and f==54: c.look_at_site(site,3.,.2,.2)
		atlas.advance_time(1./86400. if road else 1./480.)
		atlas.present_country(1./24.)
		var focus:Vector3=bird.body.global_position
		var height:=smoothstep(.0,1.9,focus.y-p.y)
		c.camera.global_position=focus+Vector3(.17,.24,1.31).lerp(Vector3(1.4,1.17,3.1),height)
		if wing:
			var orbit:=Vector3(.57,2.12,1.07).rotated(Vector3.UP,.42*smoothstep(49.,147.,f))
			c.camera.global_position=focus+Vector3(.45,.54,1.74).lerp(orbit,smoothstep(18.,54.,f))
		c.camera.look_at(focus+Vector3(.045,0.,0.))
		c.camera.fov=42.
		if peck:
			var rig=bird.rig
			var bill:Vector3=bird.body.to_global(rig.get_bone_global_pose(rig.SKULL)*Vector3(.275,-.009,0.))
			var tip:=bill.y-float(c.land.drawn_height_at(bill.x,bill.z))
			var toe:=INF
			for foot in [rig.FOOT_L,rig.FOOT_R]:
				var contact:Vector3=bird.body.to_global(rig.get_bone_global_pose(foot)*Vector3(.074,-.006,0.))
				toe=minf(toe,contact.y-c.land.drawn_height_at(contact.x,contact.z))
			depths=Vector3(minf(depths.x,tip),minf(depths.y,toe),maxf(depths.z,absf(toe)))
			var look:Vector3=bird.body.to_global(Vector3(.104,-.052,0.))
			c.camera.global_position=look+bird.body.global_basis*Vector3(.28,.101,1.12)
			c.camera.look_at(look)
			c.camera.fov=37.
			if f%4==0:print("sample ",f," bill ",tip," lower toe ",toe," dip ",rig.dip)
		if f%8==0 or (peck and f%4==0):
			print(f," ",bird.id," ",bird.activity," ",focus," ",c.on_foot," climb ",focus.y-p.y)
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(out.path_join("%03d.png"%f))==OK)
		await process_frame
	if peck:print("min bill / min toe / max abs support error ",depths)
	atlas.close_country()
	atlas.queue_free()
	await process_frame
	quit()
