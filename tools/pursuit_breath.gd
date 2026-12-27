extends SceneTree
## Follow the natural dusk encounter. Neither prey nor outcome is scripted.
func _initialize():run.call_deferred()
func run():
	var out:=OS.get_environment("HANMO_OUT")
	if out.is_empty():out="res://docs/世界生态实录/41-追逐"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.visit(0)
	atlas.set_process(false)
	atlas.automatic=true
	var d=atlas.district
	d.select_view(7)
	d.controls.hide()
	d.dusk_button.pressed.emit()
	var w=d.nature.wildlife
	var cam=d.camera
	var prey:Dictionary
	var hunter:Dictionary
	var side:=Vector3.ZERO
	var finish:=-1
	var aim:=Vector3.ZERO
	var dist:=0.
	for f in 278:
		atlas._process(1./24.)
		if prey.is_empty():
			assert(not w.quarry.is_empty())
			prey=w.quarry
			hunter=w.wolves[w.lead_wolf]
			side=w.pursuit_axis.cross(Vector3.UP)
			if side.z>0.:side=-side
		if finish<0 and w.quarry.is_empty():finish=f
		var close:=0. if finish<0 else smoothstep(finish,finish+57.,f)
		var a:Vector3=hunter.body.global_position
		var b:Vector3=prey.body.global_position
		var head:Vector3=hunter.rig.to_global(hunter.rig.get_bone_global_pose(4).origin)
		var center:=((a+b)*.5+Vector3.UP*.57).lerp(a.lerp(head,.59)+Vector3.UP*.15,close)
		aim=aim.lerp(center,1. if f==0 else .54)
		dist=lerpf(dist,lerpf(3.6+.84*a.distance_to(b),2.47,close),1. if f==0 else .42)
		cam.global_position=aim+side.rotated(Vector3.UP,-.41*close)*dist+Vector3.UP*(.27*dist)
		cam.look_at(aim)
		cam.fov=42.
		if f%8==0:
			print(f," ",hunter.activity," ",hunter.exertion," ",prey.stage," ",prey.activity," ",prey.exertion)
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(out.path_join("%03d.png"%f))==OK)
		await process_frame
		if finish>=0 and f-finish>=88:break
	print("Chase ended at ",finish)
	quit()
