extends SceneTree
## Time-lapse to dusk, then follow the second wolf out of the den.
func _initialize():run.call_deferred()
func run():
	var out:=OS.get_environment("HANMO_OUT")
	if out.is_empty():out="res://docs/世界生态实录/39-起卧"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.set_process(false)
	atlas.automatic=false
	atlas.visit(0)
	var d=atlas.district
	d.controls.hide()
	var w=d.nature.wildlife
	var wolf:Dictionary=w.wolves[1]
	var cam=d.camera
	for f in 102:
		if f<19:atlas.advance_time(.34)
		elif f<48:atlas.advance_time(.0355)
		else:atlas.automatic=true
		atlas._process(1./24.)
		var focus:Vector3=wolf.body.global_position+Vector3.UP*.72
		cam.global_position=focus+Vector3(1.44,.44,-3.28)
		cam.look_at(focus)
		cam.fov=37.
		if f%6==0:
			print(f," ",d.town_name," ",w.hour," ",wolf.activity," ",wolf.crouch," ",wolf.body.position)
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(out.path_join("%03d.png"%f))==OK)
		await process_frame
	quit()
