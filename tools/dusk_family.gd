extends SceneTree
## Follow the forest family through the district's dusk hunt. Never
## move actors or set their targets. Only the camera is scripted.
func _initialize():run.call_deferred()

func run():
	var out:=OS.get_environment("HANMO_OUT")
	if out.is_empty():out="user://dusk_family"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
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
	var calf:Dictionary=w.animals[4]
	var dam:Dictionary=w.animals[calf.mother]
	var headless:=DisplayServer.get_name()=="headless"
	var aim:=Vector3.ZERO
	var best:=INF
	var bearing:=Vector3.ZERO
	var first:=-1
	var hit:=-1
	var frames:=0
	var close:=OS.has_environment("HANMO_NUZZLE")
	for f in 360:
		atlas._process(1./24.)
		var a:Vector3=dam.body.global_position
		var b:Vector3=calf.body.global_position
		var gap:=a.distance_to(b)
		var snout:Vector3=dam.body.to_global(dam.rig.muzzle_point())
		var nose:Vector3=calf.body.to_global(calf.rig.muzzle_point())
		if hit<0 and not w.carcass.is_empty():hit=f
		if calf.kin>=0 and first<0:first=f
		if hit>0:best=minf(best,snout.distance_to(nose))
		if f%12==0:
			print(f," hour %.2f "%w.hour,dam.activity," ",calf.activity," gap %.3f noses %.3f "%[gap,snout.distance_to(nose)],"delta ",nose-snout," dam ",a," calf ",b," warning ",calf.warning)
		if close and f%6==0 and calf.sniff>0.:print("Scent ",f," seconds ",calf.sniff," separation ",snout.distance_to(nose))
		if headless or f<120:continue
		if f==120:
			bearing=a.direction_to(b).cross(Vector3.UP)
			aim=(a+b)*.5+Vector3.UP*.83
		var zoom:=smoothstep(164.,254.,f)
		var focus:=((a+b)*.5+Vector3.UP*.83).lerp((snout+nose)*.5,zoom*.66)
		aim=aim.lerp(focus,.26)
		var cam:Camera3D=d.camera
		cam.global_position=aim+bearing*lerpf(5.94,2.52,zoom)+Vector3.UP*lerpf(1.97,.39,zoom)
		if close:
			var near:=smoothstep(160.,204.,f)*(1.-smoothstep(278.,338.,f))
			aim=aim.lerp((snout+nose)*.5+Vector3.UP*.043,near)
			cam.global_position=cam.global_position.lerp(aim+bearing*1.19+Vector3.UP*.112,near)
		cam.look_at(aim)
		cam.fov=41.
		if f%12==0:
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(out.path_join(str(f)+".png"))==OK)
		frames+=1
		await process_frame
	if close:print("Calf history ",w.history.entries.get("鹿/4",[]))
	print("Capture ",hit," kin ",first," best after hunt ",best," rendered ",frames)
	atlas.queue_free()
	await process_frame
	quit()
