extends SceneTree
## Follow the first spontaneous hunt after using the district's dusk button.
var out:=OS.get_environment("HANMO_OUT")
var atlas
func _initialize():run.call_deferred()
func run():
	if out.is_empty():out="res://docs/世界生态实录/15-围猎"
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
	var cam=d.camera
	var target:Dictionary={}
	var aim:=Vector3.ZERO
	var yaw:=Vector3.ZERO
	var span:=0.
	var finish:=-1
	for f in 282:
		atlas._process(1./24.)
		if target.is_empty() and not w.quarry.is_empty():
			target=w.quarry
			yaw=w.pursuit_axis.cross(Vector3.UP)
			if yaw.z>0.: yaw=-yaw
			print("Chase ",w.animals.find(target)," ",target.stage," axis ",w.pursuit_axis," ",yaw)
		if target.is_empty(): continue
		if finish<0 and w.quarry.is_empty():finish=f
		var a:Vector3=w.wolves[0].body.position
		var b:Vector3=w.wolves[1].body.position
		var p:Vector3=target.body.position
		var center:Vector3=(a+b)*.25+p*.50+Vector3.UP*.60
		var width:=maxf(a.distance_to(p),b.distance_to(p))
		aim=aim.lerp(center,1. if f==0 else .38)
		span=lerpf(span,width,1. if f==0 else .21)
		var end:=smoothstep(finish,finish+109.,f) if finish>=0 else 0.
		cam.position=aim+(yaw*.87-w.pursuit_axis*.26).rotated(Vector3.UP,-.78*end)*(3.22+span*.66)+Vector3.UP*(lerpf(2.72,1.92,end)+span*.34)
		cam.look_at(aim)
		cam.fov=43.
		if f%10==0:
			print(f," ",a," ",b," ",p," ",target.activity," ",w.wolves[0].activity," ",w.wolves[1].activity)
			if DisplayServer.get_name()!="headless":snap(f)
		await process_frame
		if finish>=0 and f-finish>=126:break
	print("Done ",finish)
	quit()
func snap(f:int):
	await RenderingServer.frame_post_draw
	var result:=root.get_texture().get_image().save_png(out.path_join("%03d.png"%f))
	assert(result==OK)
