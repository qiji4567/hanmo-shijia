extends SceneTree
var out:=OS.get_environment("HANMO_OUT")
func _initialize():run.call_deferred()
func run():
	if out.is_empty():out="res://docs/世界生态实录/34-狼爪"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	atlas.set_process(false)
	for name in ["辽东","武威"]:
		var index:=0
		for city in atlas.scenario.cities:
			if city[0]==name:break
			index+=1
		assert(index<atlas.scenario.cities.size())
		atlas.visit(index)
		var d=atlas.district
		d.controls.hide()
		var w=d.nature.wildlife
		for i in 16:atlas._process(1./24.)
		for i in 3:
			var a:Dictionary=w.wolves[0 if i==2 else i]
			var basis:Basis=a.body.global_basis.orthonormalized()
			var size:float=a.body.scale.y
			var aim:Vector3=a.body.global_position+(Vector3.UP*.84+basis.x*.14)*size
			d.camera.global_position=aim+basis*Vector3(1.13,.32,2.06)*size
			if i==2:
				aim=a.body.to_global(Vector3(.609,.49,0.))
				d.camera.global_position=aim+basis*Vector3(.66,.317,.703)
			d.camera.look_at(aim)
			d.camera.fov=35.
			for f in 3:await process_frame
			await RenderingServer.frame_post_draw
			print(name," ",a.habitat," ",i," ",a.rig.coat.get_shader_parameter("pelt_tone"))
			var result:=root.get_texture().get_image().save_png(out.path_join(name+str(i)+".png"))
			assert(result==OK)
		d.leave()
		await process_frame
	quit()
