extends SceneTree

func _initialize():
	run.call_deferred()

func track(d,label:String):
	d.fill_animal_menu()
	var menu:PopupMenu=d.animal_menu.get_popup()
	for i in menu.item_count:
		if menu.get_item_text(i).begins_with(label):
			menu.index_pressed.emit(i)
			return
	assert(false,"No matching bird")

func run():
	var out:=OS.get_environment("HANMO_OUT")
	if out.is_empty(): out="user://flock_camera"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.set_process(false)
	atlas.automatic=true
	atlas.visit(0)
	var d=atlas.district
	d.select_view(d.HAWK_VIEW)
	var birds=d.nature.wildlife.avian
	var cut:=int(birds.rest*24.)-62
	for i in maxi(0,cut):atlas._process(1./24.)
	for f in 164:
		if f==0:track(d,"树麻雀")
		if f==39:track(d,"雀鹰")
		atlas._process(1./24.)
		if f%10==0 or f in [64,66,68,84,86,88,92,93,94,95,96,98,101,104,106,111]:
			print(f," ",d.following_name," ",birds.hawk_activity)
			await RenderingServer.frame_post_draw
			var result:=root.get_texture().get_image().save_png(out.path_join("%03d.png"%f))
			assert(result==OK)
		await process_frame
	quit()
