extends SceneTree
## Use the village campaign clock, keeping the foot observer off the meadow.
var atlas
var out:=OS.get_environment("HANMO_OUT")
func _initialize():run.call_deferred()
func run():
	if out.is_empty():out="res://docs/世界生态实录/21-雀鹰"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.set_process(false)
	atlas.automatic=true
	var index:=0
	for city in atlas.scenario.cities:
		if city[0]=="柳溪村":break
		index+=1
	assert(index<atlas.scenario.cities.size())
	atlas.visit(index)
	var d=atlas.district
	d.controls.hide()
	var birds=d.nature.wildlife.avian
	var cam=d.camera
	var first:Vector3=birds.flock[0].body.position
	var sight:=Vector3.ZERO
	for f in 269:
		atlas._process(1./24.)
		var hawk:Vector3=birds.hawk.body.position
		if f<92:
			var member=birds.flock[0]
			var aim:=first+Vector3.UP*.014
			cam.position=aim+member.body.basis*Vector3(.052,.033,.237)
			cam.look_at(aim)
			cam.fov=36.
		else:
			var wide:=smoothstep(161.,193.,f)*(1.-smoothstep(234.,269.,f))
			var aim:=hawk+Vector3.UP*.032
			sight=aim if f==92 else sight.lerp(aim,.55)
			cam.position=sight+Vector3(.29,.085,.69).lerp(Vector3(.42,.51,1.48),wide)
			cam.look_at(sight)
			cam.fov=42.
		if f%8==0 or f in [189,194,199,202,206,211,218,226,232,238,265]:
			print(f," ",birds.hawk_activity," ",birds.flock[0].activity," ",hawk)
			snap(f)
		await process_frame
	quit()
func snap(f:int):
	await RenderingServer.frame_post_draw
	var result:=root.get_texture().get_image().save_png(out.path_join("%03d.png"%f))
	assert(result==OK)
