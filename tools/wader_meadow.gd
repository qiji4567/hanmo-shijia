extends SceneTree
## District feeding patch, followed by an ordinary walker approaching.
func _initialize():run.call_deferred()

func run():
	var out:=OS.get_environment("HANMO_OUT")
	if out.is_empty():out="user://wader_meadow"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.set_process(false)
	atlas.automatic=true
	atlas.visit(0)
	var d=atlas.district
	d.select_view(8)
	d.set_clean_view(true)
	var life=d.nature.wildlife
	var tracks=d.nature.tracks
	var bird:Dictionary=life.birds[0]
	var body:Node3D=bird.body
	var home:Vector3=bird.patch
	var start:=Vector3.ZERO
	var peak:=0.
	var angle:=Vector3.ZERO
	var roost:=OS.has_environment("HANMO_ROOST")
	for f in (168 if roost else 132):
		if f==74:
			d.start_walk(home+Vector3(5.,0.,1.))
			d.set_clean_view(true)
		atlas._process(1./24.)
		if f==0:
			start=body.global_position
			angle=body.global_basis*Vector3(.57,.22,-1.31)
		var height:=body.global_position.y-start.y
		var pull:=smoothstep(62.,102.,f)
		var look:Vector3=body.global_position+Vector3.UP*(-.051+.16*pull)
		var offset:=angle.lerp(angle*2.45+Vector3.UP*1.15,pull)
		if roost:
			var settle:=smoothstep(124.,150.,f)
			look.y-=.22*settle
			offset=offset.lerp(body.global_basis*Vector3(1.15,.19,-.94),settle)
		d.camera.global_position=look+offset
		d.camera.look_at(look)
		d.camera.fov=39.
		if f%4==0:
			var max_r:=0.
			for key:Vector2i in tracks.cells:
				var point:Vector2=tracks.area.position+(Vector2(key)+Vector2(.5,.5))/tracks.PIXELS
				if point.distance_squared_to(Vector2(home.x,home.z))<.6:
					max_r=maxf(max_r,tracks.cells[key].x)
			peak=maxf(peak,max_r)
			print(f," ",bird.activity," height ",height," pressure ",max_r," dip ",bird.rig.dip)
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(out.path_join(str(f)+".png"))==OK)
		await process_frame
	print("peak ",peak)
	assert(peak>.1 and body.global_position.y>start.y+1.)
	atlas.queue_free()
	await process_frame
	quit()
