extends SceneTree
## Records real moving crews from the national map's 道路车马 panel.
var atlas
var out:=OS.get_environment("HANMO_OUT")
var movie:=OS.get_environment("HANMO_TAKE")=="movie"

func _initialize(): run.call_deferred()

func snap(label:String):
	await RenderingServer.frame_post_draw
	if not movie:
		var result := root.get_texture().get_image().save_png(out.path_join(label+".png"))
		assert(result==OK)
		print(label," ",atlas.country.status.text)

func follow(kind:String):
	var layer=atlas.road_atlas
	var slot:=OS.get_environment("HANMO_SKIP").to_int()
	for route in layer.layout.routes:
		if route.a!="洛阳" and route.b!="洛阳": continue
		for crew in atlas.roads.traffic_on(route.a,route.b,atlas.atmosphere_time+10.):
			if crew.kind!=kind or not crew.moving: continue
			if slot>0:
				slot-=1
				continue
			atlas.inspect_party(route,crew)
			var c=atlas.country
			var actor=c.transport.actors[crew.id]
			atlas.set_process(false)
			print("Tracking ",crew.id," ",actor.global_position)
			if not movie:
				for f in 8: await process_frame
				await snap(kind+"跟车")
			c.controls.hide()
			atlas.automatic=true
			for i in (84 if movie else 16):
				atlas._process(1./24.)
				var basis:Basis=actor.global_basis.orthonormalized()
				var aim:Vector3=actor.global_position+Vector3.UP*(.98 if kind=="驴车" else 1.15)-basis.z*.37
				var yaw:=lerpf(-1.27,-.45,smoothstep(0.,83.,i)) if movie else (-1.20 if i<8 else -.73)
				var dist:=4.3 if kind=="驴车" else 5.15
				c.camera.global_position=aim+basis*Vector3(dist*sin(yaw),.59,dist*cos(yaw))
				c.camera.look_at(aim)
				c.camera.fov=40.
				if not movie and i in [7,15]: await snap(kind+("侧面" if i==7 else ""))
				await process_frame
			atlas.automatic=false
			atlas.close_country()
			return
	assert(false,"No moving crew")

func run():
	if out.is_empty(): out="res://docs/世界生态实录/07-驿路"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	atlas.set_process(false)
	atlas.road_button.pressed.emit()
	await follow("马车")
	await follow("驴车")
	quit()
