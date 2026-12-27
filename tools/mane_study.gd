extends SceneTree
## Track the poll and neck on the same two national road services.
var out:=OS.get_environment("HANMO_OUT")
var atlas
func _initialize():run.call_deferred()
func run():
	if out.is_empty():out="res://docs/世界生态实录/59-鬃毛"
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
			for f in 60:
				atlas._process(1./24.)
				var aim:Vector3=actor.global_position+basis*Vector3(0.,1.85 if kind=="驴车" else 1.94,.73)*size
				c.camera.global_position=aim+basis*Vector3(-1.47,.27,-.53+.73*smoothstep(4.,56.,f))*size
				c.camera.look_at(aim)
				c.camera.fov=39.
				await RenderingServer.frame_post_draw
				if f in [4,27,50]:
					assert(actor.draft and actor.draft.visible)
					var shot:=root.get_texture().get_image().save_png(out.path_join(kind+str(f)+".png"))
					assert(shot==OK)
					print(kind," ",crew.id," frame ",f," wind ",actor.draft.last_wind," metres ",actor.draft_metres)
				await process_frame
			atlas.automatic=false
			atlas.close_country()
			return
	assert(false)
