extends SceneTree
## Use the ordinary forest viewpoint and its label, with no camera overrides.
var out:=OS.get_environment("HANMO_OUT")
var atlas
func _initialize():run.call_deferred()
func run():
	if out.is_empty():out="res://docs/世界生态实录/51-食量"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.set_process(false)
	atlas.automatic=true
	atlas.visit(0)
	var d=atlas.district
	d.select_view(7)
	d.dusk_button.pressed.emit()
	var w=d.nature.wildlife
	var next:=0
	for f in 940:
		atlas._process(1./24.)
		if w.carcass.is_empty() or w.pack_fullness<next*.3+.08: continue
		if "分食鹿肉" not in d.caption.text:continue
		print(f," ",d.caption.text)
		for k in 2: await process_frame
		await RenderingServer.frame_post_draw
		var result:=root.get_texture().get_image().save_png(out.path_join("分食%d.png"%next))
		assert(result==OK)
		next+=1
		if next==3:break
	assert(next==3)
	quit()
