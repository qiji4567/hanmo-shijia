extends SceneTree
## Follow the ordinary dusk chase, slowing simulation around the last stride.
func _initialize():run.call_deferred()

func run():
	var out:=OS.get_environment("HANMO_OUT")
	if out.is_empty():out="user://pack_turn"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.visit(0)
	atlas.set_process(false)
	atlas.automatic=true
	var d=atlas.district
	d.select_view(7)
	d.set_clean_view(true)
	d.dusk_button.pressed.emit()
	var w=d.nature.wildlife
	for step in 128:atlas._process(1./24.)
	assert(not w.quarry.is_empty())
	var flank_view:=OS.has_environment("HANMO_FLANK")
	var flanker:Dictionary=w.wolves[1-w.lead_wolf]
	var deer:Dictionary=w.quarry
	var hunter:Dictionary=w.wolves[w.lead_wolf]
	var cam:Camera3D=d.camera
	var listen:=OS.get_environment("HANMO_LISTEN")=="1"
	var overhead:=OS.get_environment("HANMO_PRESS")=="1"
	var side:Vector3=-deer.body.basis.z.normalized()
	var aim:Vector3=deer.body.global_position
	var hit:=-1
	for f in 168:
		var slow:=smoothstep(25.,37.,f)*(1.-smoothstep(104.,127.,f))
		atlas._process(lerpf(1.,.25,slow)/24.)
		if hit<0 and not deer.alive:hit=f
		var fall:=0. if hit<0 else smoothstep(hit,hit+55.,f)
		var a:Vector3=hunter.body.global_position
		var b:Vector3=deer.body.global_position
		var focus:=b.lerp(a,.37)+Vector3.UP*lerpf(.72,.42,fall)
		aim=aim.lerp(focus,1. if f==0 else .64)
		var range_m:=3.5+.64*a.distance_to(b)
		cam.global_position=aim+side.rotated(Vector3.UP,.18-.53*fall)*range_m+Vector3.UP*range_m*(.25+.26*fall)
		if listen and f<63:
			var pull:=smoothstep(6.,63.,f)
			var ear:Vector3=deer.body.to_global(deer.rig.get_bone_global_pose(deer.rig.HEAD).origin)
			aim=(ear-Vector3.UP*.04).lerp(aim,pull)
			cam.global_position=(ear+side*1.74+Vector3.UP*.24).lerp(cam.global_position,pull)
		if flank_view:
			var wide:=smoothstep(15.,68.,f)
			var point:Vector3=flanker.body.global_position+Vector3.UP*.83
			var ear:Vector3=flanker.body.to_global(flanker.rig.get_bone_global_pose(flanker.rig.HEAD).origin)
			var across:=Vector3(w.second_side.x,0.,w.second_side.z)
			var near:Vector3=ear+across*2.32+Vector3.UP*.55+w.pursuit_axis*.94
			cam.global_position=near.lerp(aim+across*(range_m+1.6)+Vector3.UP*(2.88+fall),wide)
			aim=ear.lerp(point,.24).lerp(aim,wide)
			if f%6==0:print("flanker bearing ",flanker.rig.listening," angle ",flanker.rig.get_bone_pose_rotation(flanker.rig.NECK).get_euler().y)
		if overhead:
			cam.global_position=aim+side*range_m*.73+Vector3.UP*range_m*(.39+.33*fall)
		cam.look_at(aim)
		cam.fov=40.
		await RenderingServer.frame_post_draw
		if f==0 or f==84:
			print("Hour ",atlas.calendar," sky energy ",d.atmosphere.ambient_light_energy," tint ",d.atmosphere.ambient_light_color)
		if f%6==0:
			if listen:print("local bearing ",deer.rig.listening)
			if overhead:
				var tracks=d.nature.tracks
				var point:Vector3=deer.body.transform*Vector3(-.08,.87,0.)
				var pixel:=Vector2i((Vector2(point.x,point.z)-tracks.area.position)*tracks.PIXELS)
				var pressure:float=tracks.image.get_pixelv(pixel).r
				print("rib pressure ",pressure," at ",point," cell ",pixel)
				if deer.roll>=1.42 and f>hit+64:assert(pressure>.35)
			print(f," ",d.town_name," ",hunter.activity," ",deer.activity," roll ",deer.roll)
			assert(root.get_texture().get_image().save_png(out.path_join(str(f)+".png"))==OK)
		await process_frame
	print("Contact frame ",hit)
	assert(hit>0 and deer.roll>=1.42)
	atlas.queue_free()
	await process_frame
	quit()
