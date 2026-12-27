extends SceneTree
## Fixed world-space camera path, same dusk button as the player.
## Track the shoulder-to-rump capsules independently of the steering code.
func _initialize():run.call_deferred()

func run():
	var out:=OS.get_environment("HANMO_OUT")
	var render:=DisplayServer.get_name()!="headless"
	if out.is_empty():out="user://herd_crossing"
	if render:DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.visit(0)
	atlas.set_process(false)
	atlas.automatic=true
	var d=atlas.district
	d.select_view(7)
	d.set_clean_view(true)
	d.dusk_button.pressed.emit()
	var w=d.nature.wildlife
	var nearest:={}
	var contact_frames:=0
	var fps:=maxi(1,int(OS.get_environment("HANMO_HERD_FPS"))) if OS.has_environment("HANMO_HERD_FPS") else 24
	for f in (6 if render else 15)*fps:
		atlas._process(1./fps)
		var contact:=false
		for i in w.animals.size():
			var a:Dictionary=w.animals[i]
			if not a.alive:continue
			var p:Vector3=a.body.position
			var aa:Vector3=a.body.basis.x
			for j in i:
				var b:Dictionary=w.animals[j]
				if not b.alive:continue
				var q:Vector3=b.body.position
				if q.distance_squared_to(p)>6.25:continue
				var bb:Vector3=b.body.basis.x
				var ends:=Geometry3D.get_closest_points_between_segments(p-aa*.42,p+aa*.42,q-bb*.42,q+bb*.42)
				var gap:=ends[0].distance_to(ends[1])-.20*(aa.length()+bb.length())
				var key:=Vector2i(j,i)
				if gap<0.:contact=true
				if not nearest.has(key) or gap<nearest[key][0]:nearest[key]=[gap,f]
		if contact:contact_frames+=1
		if not render:continue
		var progress:=smoothstep(0.,2.65,float(f)/fps)
		var aim:=Vector3(-53.3,.8,89.1).lerp(Vector3(-60.3,.8,87.7),progress)
		var pull:=smoothstep(2.4,5.9,float(f)/fps)
		var cam:Camera3D=d.camera
		cam.global_position=aim+Vector3(1.4,6.7,6.8).lerp(Vector3(1.4,2.25,5.1),pull)
		cam.look_at(aim)
		cam.fov=42.
		if f%6==0:
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(out.path_join(str(f)+".png"))==OK)
		await process_frame
	print("Capsule gaps and frames ",nearest)
	print("Overlap frames ",contact_frames," at ",fps," Hz")
	atlas.queue_free()
	await process_frame
	quit()
