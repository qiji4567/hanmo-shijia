extends SceneTree
## Follow two live carts from eye to muzzle. No change to their gait or breath.
var out:=OS.get_environment("HANMO_OUT")
var atlas
func _initialize():run.call_deferred()
func run():
	if out.is_empty():out="user://road_muzzle"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	atlas.set_process(false)
	atlas.road_button.pressed.emit()
	await shoot("马车")
	await shoot("驴车")
	quit()
func shoot(kind:String):
	for route in atlas.road_atlas.layout.routes:
		if route.a!="洛阳" and route.b!="洛阳":continue
		for crew in atlas.roads.traffic_on(route.a,route.b,atlas.atmosphere_time+10.):
			if crew.kind!=kind or not crew.moving:continue
			atlas.inspect_party(route,crew)
			var c=atlas.country
			var actor=c.transport.actors[crew.id]
			c.controls.hide()
			atlas.automatic=true
			var basis:Basis=actor.global_basis.orthonormalized()
			var size:=.83 if kind=="驴车" else 1.
			c.camera.global_position=actor.global_position+basis*Vector3(-1.47,1.94,.73)*size
			c.camera.look_at(actor.global_position+basis*Vector3(0.,1.94,.73)*size)
			for i in 3:await process_frame
			assert(actor.draft)
			var rig=actor.draft
			actor.set_process(false)
			var ass:=kind=="驴车"
			var nose:Vector3=(Vector3(1.239,1.628,0.) if ass else Vector3(1.318,1.69,0.))-rig.points[rig.HEAD]
			var eye:=Vector3(.167,.012,.15 if ass else .141)
			var brief:=OS.has_environment("HANMO_SCOUT")
			for f in 120:
				atlas._process(1./24.)
				actor._process(1./24.)
				var head:Transform3D=rig.global_transform*rig.get_bone_global_pose(rig.HEAD)
				var u:=smoothstep(19.,65.,f)
				var v:=smoothstep(89.,119.,f)
				var aim:=head*eye.lerp(nose+Vector3(.006,.025,.083),u-.41*v)
				var arm:=Vector3(.099,.045,.486).lerp(Vector3(.305,.069,.295),u)
				arm=arm.lerp(Vector3(.84,.39,1.42),v)
				c.camera.global_position=aim+head.basis*arm
				c.camera.look_at(aim)
				c.camera.near=.023
				c.camera.fov=33.
				if brief and f not in [6,47,70,119]:continue
				await RenderingServer.frame_post_draw
				if f%6==0 or f in [47,70,119]:
					var shot:=root.get_texture().get_image().save_png(out.path_join(kind+str(f)+".png"))
					assert(shot==OK)
					print(kind," ",crew.id," frame ",f," lid ",rig.coat.get_shader_parameter("blink")," nose ",rig.coat.get_shader_parameter("nasal_flare")," metres ",actor.draft_metres)
				await process_frame
			atlas.automatic=false
			atlas.close_country()
			return
	assert(false)
