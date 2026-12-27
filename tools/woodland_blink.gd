extends SceneTree
## Keep the actual Luoyang light, models and ground. Hold the simulation clock
## and sample a common pose cycle relative to each animal's own phase.
var out:=OS.get_environment("HANMO_OUT")
func _initialize():run.call_deferred()
func run():
	if out.is_empty():out="user://woodland_blink"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	atlas.set_process(false)
	atlas.visit(0)
	var d=atlas.district
	d.controls.hide()
	var w=d.nature.wildlife
	for i in 14:atlas._process(1./24.)
	w.sync_den(1)
	var crew={"母鹿":w.animals[w.animals[2].mother],"幼鹿":w.animals[2],"成狼":w.wolves[0],"幼狼":w.pups[0]}
	for label in crew:
		var actor:Dictionary=crew[label]
		var rig=actor.rig
		var eye:Vector3={"母鹿":Vector3(.786,1.495,.089),"幼鹿":Vector3(.778,1.495,.105),
			"成狼":Vector3(.758,1.011,.109),"幼狼":Vector3(.754,1.011,.132)}[label]
		print(label," style ",rig.last_style," scale ",actor.body.scale," phase ",rig.offset)
		for f in 34:
			var t:float=(TAU*3.-rig.offset)/1.48-rig.offset+(f-15.)/24.
			rig.pose(t,1./24.,0.,0.,0.,.22)
			var head:Transform3D=rig.global_transform*rig.get_bone_global_pose(rig.HEAD)
			var aim:Vector3=head*(eye-rig.points[rig.HEAD])
			d.camera.global_position=aim+head.basis*Vector3(.205,.048,.575)
			d.camera.look_at(aim)
			d.camera.fov=31.
			await RenderingServer.frame_post_draw
			if f in [4,14,15,18,26]:
				var result:=root.get_texture().get_image().save_png(out.path_join(label+str(f)+".png"))
				assert(result==OK)
				print(label," ",f," closed ",rig.blink)
			await process_frame
	quit()
