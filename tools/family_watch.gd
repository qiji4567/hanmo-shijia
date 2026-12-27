extends SceneTree
## Keep both members of the first registered family in view.
var out:=OS.get_environment("HANMO_OUT")
var atlas
var d
func _initialize():run.call_deferred()
func run():
	if out.is_empty():out="res://docs/世界生态实录/13-母子"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.visit(0)
	d=atlas.district
	d.controls.hide()
	atlas.set_process(false)
	atlas.automatic=true
	var herd=d.nature.wildlife
	var young=herd.animals[2]
	var mother=herd.animals[young.mother]
	var cam=d.camera
	var side:Vector3=(young.body.position-mother.body.position).normalized().cross(Vector3.UP)
	var forward:Vector3=(young.body.position-mother.body.position).normalized()
	var best:=INF
	for f in 145:
		atlas._process(1./24.)
		var gap:float=mother.body.position.distance_to(young.body.position)
		var muzzle:Vector3=young.body.transform*young.rig.muzzle_point()
		var snout:Vector3=mother.body.transform*mother.rig.muzzle_point()
		var aim:Vector3=young.body.position.lerp(mother.body.position,.50)+Vector3.UP*.83
		var zoom:=smoothstep(56.,116.,f)
		cam.position=aim+side*lerpf(gap*.80+2.,2.74,zoom)+Vector3.UP*.34+forward*.38
		cam.look_at(aim)
		cam.fov=lerpf(43.,37.,zoom)
		if f%8==0:
			print(f," ",mother.activity," ",young.activity," gap=",gap," muzzles=",snout.distance_to(muzzle)," offsets ",muzzle-snout)
		if f in [0,12,24,36,48,64,80,92,105,120,136,144]:
			photo(f)
		best=minf(best,snout.distance_to(muzzle))
		await process_frame
	print("Nearest noses ",best)
	quit()
func photo(f:int):
	await RenderingServer.frame_post_draw
	var result:=root.get_texture().get_image().save_png(out.path_join("%03d.png"%f))
	assert(result==OK)
