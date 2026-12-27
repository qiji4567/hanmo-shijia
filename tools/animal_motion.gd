extends SceneTree
## Fixed-time campaign recording. Camera only, all poses from normal play.
var out:=OS.get_environment("HANMO_OUT")
var atlas
var d
var w
func _initialize(): run.call_deferred()

func run():
	if out.is_empty(): out="res://docs/世界生态实录/12-转身"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.visit(0)
	d=atlas.district
	d.fill_animal_menu()
	d.follow_animal(0)
	w=d.nature.wildlife
	d.controls.hide()
	atlas.set_process(false)
	atlas.automatic=true
	for i in 252:
		if i==122:
			d.select_view(7)
		if i==174:
			d.dusk_button.pressed.emit()
		atlas._process(1./24.)
		var subject:Dictionary=w.animals[0] if i<122 else w.wolves[0]
		if i<122:
			var eye:Vector3=subject.body.global_position+Vector3.UP*.91
			d.camera.global_position=eye+Vector3(.77,.27,2.58)
			d.camera.look_at(eye)
			d.camera.fov=43.
		elif i<174:
			var eye:Vector3=subject.body.global_position+Vector3(.29,.80,0.)
			d.camera.global_position=eye+Vector3(1.05,.31,1.64)
			d.camera.look_at(eye)
			d.camera.fov=33.
		else:
			var aim:Vector3=subject.body.global_position+Vector3(.08,.73,0.)
			d.camera.global_position=aim+Vector3(2.72,.92,3.90)
			d.camera.look_at(aim)
			d.camera.fov=45.
		if i in [0,4,12,24,32,48,72,96,112,125,147,173,180,204,232,248]:
			print(i," ",subject.activity," pivot ",subject.rig.pivot," turn ",subject.rig.gaze," ",subject.body.rotation.y)
			snap(i)
		await process_frame
	quit()

func snap(index:int):
	await RenderingServer.frame_post_draw
	var result:=root.get_texture().get_image().save_png(out.path_join("%03d.png"%index))
	assert(result==OK)
