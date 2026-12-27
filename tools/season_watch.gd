extends SceneTree
## Godot --fixed-fps 24 --script tools/season_watch.gd -- --city=洛阳 --wildlife
var atlas
var d
var out:=OS.get_environment("HANMO_OUT")

func _initialize(): run.call_deferred()

func snap(label:String):
	await RenderingServer.frame_post_draw
	var file:=out.path_join(label+".png")
	var result := root.get_texture().get_image().save_png(file)
	assert(result==OK)
	print("Shot ",label," ",d.caption.text)

func run():
	if out.is_empty(): out="res://docs/世界生态实录/06-四季"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	if not atlas.district:
		atlas.visit(0)
		atlas.district.fill_animal_menu()
		atlas.district.follow_animal(0)
	d=atlas.district
	assert(d.tracked_animal==d.nature.wildlife.animals[0])
	for i in 8: await process_frame
	await snap("跟看")
	d.controls.hide()
	for i in 4:
		if i>0: d.season_requested.emit()
		for f in 15: await process_frame
		await snap(["春","夏","秋","冬"][i])
	d.fill_animal_menu()
	var popup:PopupMenu=d.animal_menu.get_popup()
	for i in popup.item_count:
		if popup.get_item_text(i).begins_with("狼 1"):
			d.follow_animal(i)
			break
	for i in 6: await process_frame
	await snap("林下")
	d.select_view(7)
	d.dusk_button.pressed.emit()
	var w=d.nature.wildlife
	for i in 220:
		if not w.carcass.is_empty(): break
		atlas._process(1./24.)
	print("Seasonal hunt result ",w.wolves[0].activity," herd ",w.population.animals.size())
	await process_frame
	await snap("薄暮")
	quit()
