extends SceneTree
const Rig=preload("res://atlas/woodland_rig.gd")
func _initialize():run.call_deferred()

func run():
	var out:=OS.get_environment("HANMO_OUT")
	if out.is_empty():out="user://face_coat"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.set_process(false)
	atlas.automatic=false
	atlas.visit(0)
	var d=atlas.district
	d.select_view(7)
	d.set_clean_view(true)
	var w=d.nature.wildlife
	var cam:Camera3D=d.camera
	var inspect:=OS.has_environment("HANMO_COAT_STILLS")
	var muzzle:=OS.has_environment("HANMO_MUZZLE")
	for key in ["鹿","幼鹿","狼"]:
		var member:Dictionary={"鹿":w.animals[0],"幼鹿":w.animals[2],"狼":w.wolves[0]}[key]
		if muzzle and key!="狼":member=w.animals[3 if key=="鹿" else 4]
		var rig:Rig=member.rig
		print(key," style ",rig.last_style," scene ",d.town_name)
		for f in 48:
			atlas._process(1./24.)
			if inspect and f not in [0,24,47]:continue
			var head:=rig.global_transform*rig.get_bone_global_pose(Rig.HEAD)
			var eye:Vector3=rig.coat.get_shader_parameter("eye_center")
			var side:=1. if key=="狼" else -1.
			eye.z*=side
			var aim:=head*(eye-rig.points[Rig.HEAD]+Vector3(.04,-.014,0.))
			var pull:=smoothstep(.0,47.,f)
			var arm:=Vector3(.118,.077,side*.36).lerp(Vector3(.41,.181,side*.745),pull)
			if muzzle:
				aim=rig.to_global(rig.muzzle_point())
				arm=Vector3(.166,.034,side*.148).lerp(Vector3(.198,.056,side*.455),pull)
			cam.global_position=aim+head.basis*arm
			if muzzle:
				cam.global_position.y=maxf(cam.global_position.y,maxf(aim.y+.038,.24))
			cam.look_at(aim)
			cam.near=.018
			cam.fov=36.
			if f%8==0 or f==47:
				await RenderingServer.frame_post_draw
				assert(root.get_texture().get_image().save_png(out.path_join(key+str(f)+".png"))==OK)
			await process_frame
	atlas.queue_free()
	await process_frame
	quit()
