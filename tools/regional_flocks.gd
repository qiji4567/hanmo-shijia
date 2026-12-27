extends SceneTree
var out:=OS.get_environment("HANMO_OUT")
var atlas
func _initialize():run.call_deferred()
func run():
	if out.is_empty():out="res://docs/世界生态实录/22-各地鸟群"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	atlas.set_process(false)
	for town in ["洛阳","武威","会稽"]:
		var index:int=atlas.scenario.cities.find_custom(func(c):return c[0]==town)
		atlas.visit(index)
		var d=atlas.district
		var birds=d.nature.wildlife.avian
		var camera=d.camera
		d.viewpoint.item_selected.emit(d.viewpoint.get_item_index(d.HAWK_VIEW))
		assert(d.selection==d.HAWK_VIEW)
		for i in 15:atlas._process(.1)
		print(town," ",birds.position," ",birds.rest," ",birds.brief())
		await photo(town+"入口")
		d.controls.hide()
		var aim:Vector3=birds.hawk.body.global_position+Vector3.UP*.025
		camera.global_position=aim+Vector3(.38,.18,.76)
		camera.look_at(aim)
		camera.fov=40.
		await photo(town+"雀鹰")
		var sparrow=birds.flock[0]
		aim=sparrow.body.global_position+Vector3.UP*.02
		camera.global_position=aim+sparrow.body.global_basis*Vector3(.103,.076,.28)
		camera.look_at(aim)
		camera.fov=39.
		await photo(town+"麻雀")
		d.leave()
		await process_frame
	quit()
func photo(label:String):
	for i in 3:await process_frame
	await RenderingServer.frame_post_draw
	var result:=root.get_texture().get_image().save_png(out.path_join(label+".png"))
	assert(result==OK)
