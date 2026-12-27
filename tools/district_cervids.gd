extends SceneTree
## Film the same tracked register slots in three settlements and the live ledger.
var out:=OS.get_environment("HANMO_OUT")
var atlas
func _initialize():run.call_deferred()

func shot(label:String):
	for f in 3:await process_frame
	await RenderingServer.frame_post_draw
	var result:=root.get_texture().get_image().save_png(out.path_join(label+".png"))
	assert(result==OK)

func run():
	if out.is_empty():out="res://docs/世界生态实录/46-聚落鹿群"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	atlas.set_process(false)
	for town in ["辽东","武威","洛阳"]:
		var index:int=atlas.scenario.cities.find_custom(func(city):return city[0]==town)
		assert(index>=0)
		atlas.visit(index)
		var d=atlas.district
		d.select_view(7)
		var w=d.nature.wildlife
		d.fill_animal_menu()
		d.follow_animal(0)
		var label:String=w.Cervids.LABEL[w.cervid]
		assert(label in d.following_name)
		d.controls.hide()
		for f in 16:atlas._process(1./24.)
		for i in [0,2]:
			var animal:Dictionary=w.animals[i]
			var body:Node3D=animal.body
			var aim:=body.to_global(Vector3(.1,1.,0.))
			d.camera.global_position=aim+body.global_basis*Vector3(.75,.22,3.49)
			d.camera.look_at(aim)
			d.camera.fov=40.
			print(town,label,i," ",body.scale.y," ",animal.stage," ",animal.activity)
			await shot(town+str(i))
		if town=="洛阳":
			d.controls.show()
			atlas.open_nature()
			var panel=atlas.nature_panel
			panel.tabs.current_tab=panel.tabs.get_tab_count()-1
			var ledger=panel.herd_ledger
			ledger.overview.button_pressed=true
			ledger.ranges.column_title_clicked.emit(9,MOUSE_BUTTON_LEFT)
			await shot("鹿群表")
			atlas.close_nature()
		d.leave()
		await process_frame
	quit()
