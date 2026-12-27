extends SceneTree
## Keep route, sky, actors and camera fixed to compare material responses.
var out:=OS.get_environment("HANMO_OUT")
var atlas
func _initialize():run.call_deferred()
func run():
	if out.is_empty():out="res://docs/世界生态实录/18-役畜"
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
			for f in 8:await process_frame
			var basis:Basis=actor.global_basis.orthonormalized()
			var size:=.83 if kind=="驴车" else 1.
			var aim:Vector3=actor.global_position+basis*Vector3(0,1.21,.24)*size
			c.camera.global_position=aim+basis*Vector3(-3.04,.42,1.21)*size
			c.camera.look_at(aim)
			c.camera.fov=46.
			for f in 3:await process_frame
			assert(actor.draft and actor.draft.visible)
			await RenderingServer.frame_post_draw
			var shot:=root.get_texture().get_image().save_png(out.path_join(kind+"沿途.png"))
			assert(shot==OK)
			print(kind," regional wind ",actor.draft.last_wind)
			actor.set_process(false)
			for state in ["晴","湿","冬"]:
				actor.exposure(3 if state=="冬" else 1,{"wetness":1. if state=="湿" else 0.})
				for f in 2:await process_frame
				await RenderingServer.frame_post_draw
				var result:=root.get_texture().get_image().save_png(out.path_join(kind+state+".png"))
				assert(result==OK)
				print(crew.id," ",state," ",actor.draft.last_season," ",actor.draft.last_wet)
			atlas.close_country()
			await process_frame
			return
	assert(false)
