extends SceneTree
var out:=OS.get_environment("HANMO_OUT")
func _initialize():run.call_deferred()
func run():
	if out.is_empty():out="res://docs/世界生态实录/24-栖枝"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.set_process(false)
	atlas.automatic=true
	var index:int=atlas.scenario.cities.find_custom(func(c):return c[0]=="柳溪村")
	atlas.visit(index)
	var d=atlas.district
	d.controls.hide()
	var birds=d.nature.wildlife.avian
	var aim:Vector3=birds.PERCH+Vector3(.08,0.,0.)
	var camera=d.camera
	for i in 142:atlas._process(1./24.)
	for f in 160:
		atlas._process(1./24.)
		camera.position=aim+Vector3(.38,.18,.86)
		camera.look_at(aim)
		camera.fov=40.
		if f%8==0 or f in [49,50,53,54,55,60,66,104,107,108,109,110,113,115]:
			print(f," ",birds.hawk_activity," ",birds.perch.high)
			await RenderingServer.frame_post_draw
			var result:=root.get_texture().get_image().save_png(out.path_join("%03d.png"%f))
			assert(result==OK)
		await process_frame
	quit()
