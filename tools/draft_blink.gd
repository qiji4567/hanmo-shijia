extends SceneTree
## Time a close-up around the next blink, leaving road travel untouched.
var out:=OS.get_environment("HANMO_OUT")
var atlas
func _initialize():run.call_deferred()
func run():
	if out.is_empty():out="res://docs/世界生态实录/60-眼睑"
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
			# Set only the idle cycle phase. Lids, head and ears still use pull().
			rig.time=TAU/1.35-.83-rig.offset
			for f in 42:
				atlas._process(1./24.)
				var head:Transform3D=rig.global_transform*rig.get_bone_global_pose(rig.HEAD)
				var aim:=head*Vector3(.167,.012,.15 if kind=="驴车" else .141)
				c.camera.global_position=aim+basis*Vector3(-.53,.055,.082)*size
				c.camera.look_at(aim)
				c.camera.fov=29.
				await RenderingServer.frame_post_draw
				var amount:float=rig.coat.get_shader_parameter("blink")
				if f in [6,16,17,18,19,20,21,22,23,24,32]:
					var shot:=root.get_texture().get_image().save_png(out.path_join(kind+str(f)+".png"))
					assert(shot==OK)
					print(kind," ",crew.id," frame ",f," lid ",amount," metres ",actor.draft_metres)
				await process_frame
			atlas.automatic=false
			atlas.close_country()
			return
	assert(false)
