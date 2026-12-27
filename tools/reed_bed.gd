extends SceneTree
func _initialize() -> void: run.call_deferred()

func run():
	var out := OS.get_environment("HANMO_OUT")
	if out.is_empty(): out="user://reed_bed"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	atlas.set_process(false)
	atlas.focus=Vector3(25.92296,atlas.relief.elevation(25.92296,8.844567),8.844567)
	atlas.open_country(.002)
	var c=atlas.country
	var site:=Vector3.INF
	var scale_y:=1.
	for k in 25:
		atlas.present_country(0.)
		for tile in c.tiles.values():
			var eco=tile[1]
			for group in eco.reed_sites.values():
				for pose:Transform3D in group:
					var p:Vector3=eco.to_global(pose.origin)
					if p.length_squared()<site.length_squared():
						site=p
						scale_y=pose.basis.y.length()
		if site.is_finite(): break
	assert(site.is_finite())
	c.look_at_site(Vector2(site.x,site.z),2.,.2,.2)
	c.view_radius=c.radius
	c.controls.hide()
	for k in 8:atlas.present_country(.04)
	for f in 112:
		atlas.present_country(1./24.)
		var near:=smoothstep(18.,99.,f)
		var focus:=site+Vector3.UP*lerpf(1.07,1.65,near)*scale_y
		c.camera.global_position=focus+Vector3(.72,.07,3.1).lerp(Vector3(.18,-.19,1.62),near)*scale_y
		c.camera.look_at(focus)
		c.camera.fov=39.
		if f%8==0:
			print(f," reed ",site," ",scale_y)
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(out.path_join("%03d.png"%f))==OK)
		await process_frame
	atlas.queue_free()
	await process_frame
	quit()
