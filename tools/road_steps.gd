extends SceneTree
## Follow a live cart at hoof height, measuring the sole against the road.
var out:=OS.get_environment("HANMO_OUT")
var atlas
func _initialize():run.call_deferred()
func run():
	if out.is_empty():out="user://road_steps"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	atlas.set_process(false)
	atlas.road_button.pressed.emit()
	var kind:=OS.get_environment("HANMO_DRAFT")
	if kind in ["马车","驴车"]:
		await shoot(kind)
	else:
		await shoot("马车")
		await shoot("驴车")
	atlas.queue_free()
	await process_frame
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
			var last:=Vector3.INF
			var planted:=false
			var glide:=0.
			var horizontal:=0.
			var vertical:=0.
			var peak:=0.
			var previous:=Vector3.INF
			var count:=0
			var shoulder:=OS.get_environment("HANMO_SHOULDER")=="1"
			print(route.a," to ",route.b," crew ",crew.id)
			var low:=INF
			for f in 96:
				atlas._process(1./24.)
				var zoom:=smoothstep(4.,49.,f)*(1.-smoothstep(75.,100.,f))
				var aim:Vector3=actor.global_position+basis*Vector3(0,1.16-.72*zoom,.02)*size
				c.camera.global_position=aim+basis*Vector3(-3.36+1.54*zoom,.29-.13*zoom,.85-.57*zoom)*size
				if shoulder:
					var near:=smoothstep(.0,43.,f)*(1.-smoothstep(57.,93.,f))
					basis=actor.global_basis.orthonormalized()
					aim=actor.global_position+basis*Vector3(0,1.12,.31*near)*size
					c.camera.global_position=aim+basis*Vector3(-3.66+2.01*near,.33-.21*near,1.01-.74*near)*size
				c.camera.look_at(aim)
				c.camera.fov=44.
				await RenderingServer.frame_post_draw
				var rig=actor.draft
				if rig and rig.visible:
					var sole:Vector3=rig.to_global(rig.get_bone_global_pose(13)*Vector3(.074,-.156,0.))
					var gap:float=sole.y-actor.road_height(sole.x,sole.z)
					var down:bool=rig.step<.58 and rig.step>.04
					low=minf(low,gap)
					if down and planted:
						glide+=sole.distance_to(last)
						var delta:=sole-last
						var distance:=Vector2(delta.x,delta.z).length()
						horizontal+=distance
						vertical+=absf(delta.y)
						peak=maxf(peak,distance)
						if OS.get_environment("HANMO_SOLES")=="1":
							print("support ",f," stride ",rig.step," delta ",delta," cart ",actor.global_position-previous," yaw ",actor.rotation.y)
						count+=1
					previous=actor.global_position
					last=sole
					planted=down
					if f%12==0:print(kind," ",f," ",actor.global_position," m ",actor.draft_metres," phase ",rig.step," gap ",gap)
				if f in [2,18,34,50,62,72,82,95]:
					var result:=root.get_texture().get_image().save_png(out.path_join(kind+str(f)+".png"))
					assert(result==OK)
				await process_frame
			print(kind," horizontal m/s ",horizontal*24./maxi(1,count)," vertical m/s ",vertical*24./maxi(1,count)," peak step ",peak)
			print(kind," stance speed ",glide*24./maxi(1,count)," samples ",count," min gap ",low)
			atlas.automatic=false
			atlas.close_country()
			return
	assert(false)
