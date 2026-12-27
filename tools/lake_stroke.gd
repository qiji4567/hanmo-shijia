extends SceneTree
## Godot --fixed-fps 24 --script tools/lake_stroke.gd
## Normal campaign, no save writes. Pause the clock for photographs.
var atlas
var out := OS.get_environment("HANMO_OUT")

func _initialize(): call_deferred("run")

func run():
	if out.is_empty(): out="res://docs/世界生态实录/35-鱼鳃"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	atlas.set_process(false)
	await lake()
	quit()

func lake():
	atlas.focus=Vector3(-7.6,atlas.relief.elevation(-7.6,-6.9),-6.9)
	atlas.open_country(.002)
	var c=atlas.country
	var fish := {}
	for k in 27:
		atlas.present_country(0.)
		for tile in c.tiles.values():
			if not tile[1].fish.is_empty():
				fish=tile[1].fish[0]
				break
		if not fish.is_empty(): break
	if fish.is_empty():
		print("No school near station")
		atlas.close_country()
		return
	var p:Vector3=fish.ring.global_position
	var aim := p+Vector3(fish.dir.x,0.,fish.dir.y)*.45
	var yaw:float = -fish.dir.angle()+.28
	c.look_at_site(Vector2(aim.x,aim.z),.99,yaw,.23)
	c.observed = weakref(fish.ring)
	c.subject_height=.07
	c.view_radius=c.radius
	c.camera.fov=37.
	c.controls.hide()
	var now:float=atlas.atmosphere_time+10.
	# Wait for a feeding window, then the next breach in this school's cycle.
	atlas.advance_time(fposmod(6.4-now-fish.clock_offset,24.))
	now=atlas.atmosphere_time+10.
	var period := 28. if atlas.season==3 else 14.
	var beat:=fposmod(fposmod(now,168.)*20.+float(fish.phase),period)
	atlas.advance_time(fposmod(.005-beat,period)/20.)
	var axis:=Vector3(fish.dir.x,0.,fish.dir.y)
	var side:=axis.cross(Vector3.UP)
	for f in 120:
		if f>0:atlas.advance_time(1./2400.)
		atlas.present_country(1./120.)
		var focus:Vector3=fish.body.global_position+axis*.069
		c.camera.global_position=focus+axis*.34+side*.67+Vector3.UP*.295
		c.camera.look_at(focus)
		c.camera.fov=32.
		if f%8==0:
			print(f," ",fish.species," ",fish.activity," ",fish.body.global_position)
			await RenderingServer.frame_post_draw
			var result:=root.get_texture().get_image().save_png(out.path_join("%03d.png"%f))
			assert(result==OK)
		await process_frame
