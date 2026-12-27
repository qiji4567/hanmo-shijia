extends SceneTree
## Reuse the actual 60-day simulation between takes via a temporary atlas slot.
const Archive=preload("res://atlas/atlas_save.gd")
var out:=OS.get_environment("HANMO_OUT")
func _initialize():run.call_deferred()
func run():
	if out.is_empty():out="user://den_meal"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.set_process(false)
	atlas.automatic=false
	var slot:=OS.get_environment("HANMO_DEN_SLOT")
	if not slot.is_empty():
		assert(Archive.new(slot).load_atlas(atlas))
	else:
		atlas.advance_time(24.*60.)
		atlas.visit(atlas.scenario.cities.find_custom(func(c):return c[0]=="邺"))
	var d=atlas.district
	d.controls.hide()
	var w=d.nature.wildlife
	assert(w.population.day==60 and w.pups.size()==2)
	var cam=d.camera
	for f in 182:
		atlas._process(1./24.)
		var u:=smoothstep(14.,115.,f)
		var aim:Vector3=w.DEN_TABLE+Vector3(0.,.39,.0)
		cam.position=aim+Vector3(3.54-u*1.08,1.38-u*.39,-1.48+u*.70)
		cam.look_at(aim)
		cam.fov=39.
		if f%10==0:
			print(f," ",w.wolves[0].activity," ",w.pups[0].activity," ",w.pups[1].activity," ",w.pack_fullness)
			await RenderingServer.frame_post_draw
			var result:=root.get_texture().get_image().save_png(out.path_join("%03d.png"%f))
			assert(result==OK)
		await process_frame
	quit()
