extends SceneTree
## Record both wolves' pads through the district hunt and first feeding turn.
func _initialize():run.call_deferred()
func run():
	var out:=OS.get_environment("HANMO_OUT")
	if out.is_empty():out="user://pack_footing"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.set_process(false)
	atlas.automatic=true
	atlas.visit(0)
	var d=atlas.district
	d.select_view(7)
	d.set_clean_view(true)
	d.dusk_button.pressed.emit()
	var w=d.nature.wildlife
	var dt:=1./24.
	for i in 152:atlas._process(dt)
	var prey:Dictionary=w.quarry
	assert(not prey.is_empty())
	var hunter:Dictionary=w.wolves[w.lead_wolf]
	var cam:Camera3D=d.camera
	var aim:Vector3=hunter.body.global_position
	var plane:Vector3=-prey.body.basis.z.normalized()
	var previous:={}
	var slide:=0.
	var count:=0
	var peak:=0.
	var caught:=-1
	for frame in 144:
		atlas._process(dt)
		if not prey.alive and caught<0:caught=frame
		for i in 2:
			var wolf:Dictionary=w.wolves[i]
			var rig=wolf.rig
			var body:Node3D=wolf.body
			var turning:bool=absf(rig.foot_yaw)>.25 and not prey.alive and rig.last_speed<1.4
			for j in 4:
				var k:=i*4+j
				var pad:Vector3=body.global_transform*rig.get_bone_global_pose(13+4*j)*Vector3(.022,-.073,0.)
				if turning and previous.has(k) and maxf(pad.y,previous[k].y)<.009:
					var shift:Vector3=pad-previous[k]
					shift.y=0.
					slide+=shift.length()
					count+=1
					peak=maxf(peak,shift.length())
				previous[k]=pad
			if frame%6==0:
				print(frame," wolf ",i," ",wolf.activity," pivot ",snappedf(rig.foot_yaw,.01)," speed ",snappedf(rig.last_speed,.01)," pos ",body.position," yaw ",body.rotation.y)
		if DisplayServer.get_name()=="headless":continue
		var focus:Vector3=hunter.body.global_position.lerp(prey.body.global_position,.25)+Vector3.UP*.44
		aim=aim.lerp(focus,1. if frame==0 else .73)
		var side:=plane.rotated(Vector3.UP,-.32)
		cam.global_position=aim+side*2.8+Vector3.UP*1.27
		cam.look_at(aim)
		cam.fov=42.
		if frame%6==0:
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(out.path_join(str(frame)+".png"))==OK)
		await process_frame
	print("Contact ",caught," samples ",count," mean mm/frame ",slide*1000./maxi(count,1)," peak mm/frame ",peak*1000.)
	atlas.queue_free()
	await process_frame
	quit()
