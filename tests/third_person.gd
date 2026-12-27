extends SceneTree

var failed:=false

func check(ok:bool,message:String)->void:
	if not ok:
		failed=true
		printerr(message)

func _initialize()->void: call_deferred("run")

func run()->void:
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	atlas.visit(0)
	var city=atlas.district
	city.street()
	await physics_frame
	await physics_frame
	check(not city.third_person,"Walking must start in the existing first-person camera")
	check(absf(city.camera.position.y-city.walker.position.y-1.68)<.001,"First-person eye level must stay in metres")
	city.toggle_third_person()
	city.refresh_camera()
	check(city.third_person and city.walker_body.visible,"Third-person toggle must show the walker")
	check(city.walker_body.get_node_or_null("HanRig") is Skeleton3D,"Third-person walker must keep a visible skeleton")
	check(city.walker_body.get_node_or_null("Figure/Attire")!=null,"Third-person walker must wear the same lofted wardrobe as residents")
	check(city.walker_body.find_child("Trousers",true,false)!=null,"Third-person walker must wear cloth trousers")
	check(city.camera.position.distance_to(city.walker.position)>2.2,"Follow camera must sit behind the walker")
	check(city.camera.position.y>city.walker.position.y+1.2,"Follow camera must stay above the street")
	var probe=PhysicsTestMotionParameters3D.new()
	probe.from=Transform3D(Basis.IDENTITY,Vector3(0,0,54))
	probe.motion=Vector3(0,0,-18)
	check(not PhysicsServer3D.body_test_motion(city.walker.get_rid(),probe),"South gate must stay walkable in third person")
	probe.from.origin=Vector3(24,0,58)
	check(PhysicsServer3D.body_test_motion(city.walker.get_rid(),probe),"City wall must still stop the walker")
	city.toggle_third_person()
	city.refresh_camera()
	check(not city.third_person and not city.walker_body.visible,"Toggling back must restore first person")
	check(absf(city.camera.position.y-city.walker.position.y-1.68)<.001,"Restored eye level must stay in metres")
	city.leave()
	await process_frame
	atlas.open_country(.023)
	check(atlas.country!=null,"Country view must open for the walking camera check")
	if atlas.country!=null:
		if not atlas.country.on_foot: atlas.country.toggle_foot()
		atlas.country.move_camera()
		# At a road or bridge the walker stands on the deck, above the terrain.
		var point:Vector2=atlas.country.center
		var terrain:float=atlas.country.land.height_at(point.x,point.y)
		var surface:=maxf(terrain,atlas.country.bridge_height(point,true))
		var eye:Vector3=atlas.country.camera.position
		print("Country heights (m) terrain=%.4f surface=%.4f eye=%.4f" % [terrain,surface,eye.y])
		check(not atlas.country.sailing and not atlas.country.third_person and absf(eye.y-surface-1.68)<.001,
			"Country walking must keep the first-person eye 1.68 m above the walking surface")
		var toggle:=InputEventKey.new()
		toggle.physical_keycode=KEY_T
		toggle.pressed=true
		atlas.country._unhandled_input(toggle)
		check(atlas.country.third_person and atlas.country.walker_body.visible,"Country T key must show the third-person walker")
		check(absf(eye.y-atlas.country.walker_body.position.y-1.68)<.001,
			"Country walker must stand 1.68 m below the first-person eye")
		check(atlas.country.camera.position.distance_to(Vector3(atlas.country.center.x,atlas.country.camera.position.y,atlas.country.center.y))>2.,
			"Country follow camera must sit behind the walker")
		atlas.country.toggle_third_person()
		atlas.country.move_camera()
		check(not atlas.country.third_person and not atlas.country.walker_body.visible and atlas.country.camera.position.distance_to(eye)<.001,
			"Country camera must restore the first-person eye position and hide the walker")
	if not failed: print("PASS third-person toggle, follow camera, wall collision and first-person restore")
	quit(1 if failed else 0)
