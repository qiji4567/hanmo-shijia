extends SceneTree
## Observe the first spontaneous kill at dusk, then orbit along the fallen flank.
var out:=OS.get_environment("HANMO_OUT")
var atlas
func _initialize():run.call_deferred()

func run():
	if out.is_empty():out="res://docs/世界生态实录/50-分食"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.visit(0)
	atlas.set_process(false)
	atlas.automatic=true
	var d=atlas.district
	d.select_view(7)
	d.controls.hide()
	d.dusk_button.pressed.emit()
	var w=d.nature.wildlife
	for frame in 420:
		atlas._process(1./24.)
		if not w.carcass.is_empty() and w.carcass.roll>1.42:break
	assert(not w.carcass.is_empty())
	var prey:Dictionary=w.carcass
	var axis:Vector3=prey.body.basis.x.normalized()
	print(d.town_name," ",prey.stage," ",prey.body.scale," ",prey.fallen_at," axis ",axis)
	var cam:Camera3D=d.camera
	for f in 156:
		atlas._process(1./24.)
		if w.carcass.is_empty():break
		var t:=smoothstep(12.,151.,float(f))
		var aim:Vector3=prey.fallen_at+Vector3.UP*lerpf(.49,.39,t)
		var distance:=lerpf(4.2,1.76,t)
		cam.position=aim-axis.rotated(Vector3.UP,.36-.53*t)*distance+Vector3.UP*lerpf(2.55,.68,t)
		cam.look_at(aim)
		cam.fov=43.
		if f%10==0:
			var gaps:=[]
			for i in 2:
				var wolf:Dictionary=w.wolves[i]
				var nose:Vector3=wolf.body.transform*wolf.rig.muzzle_point()
				gaps.append([wolf.activity,snappedf(nose.distance_to(w.meal_point(i)),.001)])
			print(f," ",gaps," left ",prey.meat_left)
			if DisplayServer.get_name()!="headless":
				await RenderingServer.frame_post_draw
				var result:=root.get_texture().get_image().save_png(out.path_join("%03d.png"%f))
				assert(result==OK)
		await process_frame
	quit()
