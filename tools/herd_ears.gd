extends SceneTree
## Actual south pasture: approach one herd mate from outside the
## neighbouring deer's observation distance. Follow the listener.
func _initialize():run.call_deferred()
func run():
	var out:=OS.get_environment("HANMO_OUT")
	if out.is_empty():out="user://herd_ears"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.set_process(false)
	atlas.automatic=false
	atlas.visit(0)
	var d=atlas.district
	d.select_view(8)
	d.set_clean_view(true)
	var w=d.nature.wildlife
	var actor:Dictionary=w.animals[0]
	var body:Node3D=actor.body
	var rig=actor.rig
	var count:=0
	var offset:=Vector3.ZERO
	var gaze:=Vector3.ZERO
	for f in 120:
		if f==24:
			var other:Node3D=w.animals[2].body
			var toward:Vector3=body.position.direction_to(other.position)
			var point:Vector3=body.position+toward*16.15
			print("approach ",point," distance to runner ",point.distance_to(other.position))
			d.start_walk(point)
			d.set_clean_view(true)
		atlas._process(1./24.)
		var head:Transform3D=rig.global_transform*rig.get_bone_global_pose(rig.HEAD)
		if f==0:
			offset=body.global_basis.orthonormalized()*Vector3(1.19,.33,1.41)
			gaze=head.origin
		gaze=gaze.lerp(head.origin,.42)
		var pull:=smoothstep(58.,108.,f)
		var aim:=gaze.lerp((body.global_position+w.animals[2].body.global_position)*.5+Vector3.UP*.86,pull)
		d.camera.global_position=aim+offset.lerp(Vector3(1.2,2.7,9.7),pull)
		d.camera.look_at(aim)
		d.camera.fov=35.
		var gap:float=body.position.distance_to(d.walker.position)
		if actor.warning>0. and gap>=16. and rig.listening.length()>.2:count+=1
		if f%6==0:
			print(f," ",w.animals[2].activity," -> ",actor.activity," walker ",gap," warning ",actor.warning," ear ",rig.listening)
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(out.path_join(str(f)+".png"))==OK)
		await process_frame
	print("indirect ",count)
	atlas.queue_free()
	await process_frame
	quit()
