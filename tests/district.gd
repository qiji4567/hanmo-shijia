extends SceneTree

var failed:=false

func check(condition:bool,message:String)->void:
	if not condition:
		printerr(message)
		failed=true

func _initialize()->void: call_deferred("run")

func run()->void:
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	var opening_distance:float=atlas.view_distance
	atlas.jump(1)
	atlas._process(1./60.)
	check(atlas.view_distance<opening_distance and atlas.view_distance>atlas.distance,"Map zoom should ease into the selected place")
	atlas.visit_selected()
	var city=atlas.district
	city.street()
	await physics_frame
	await physics_frame
	var probe=PhysicsTestMotionParameters3D.new()
	probe.from=Transform3D(Basis.IDENTITY,Vector3(0,0,54))
	probe.motion=Vector3(0,0,-18)
	check(not PhysicsServer3D.body_test_motion(city.walker.get_rid(),probe),"South gate must allow walking")
	probe.from.origin=Vector3(14,0,54)
	check(PhysicsServer3D.body_test_motion(city.walker.get_rid(),probe),"City wall must stop pedestrians")
	check(absf(city.camera.position.y-city.walker.position.y-1.68)<.001,"Eye level must be in metres")
	var month=atlas.season
	var hours=atlas.climate.hours
	city.leave()
	await process_frame
	check(atlas.cam.current and atlas.atlas_ui.visible and atlas.climate.hours==hours and atlas.season==month,"Atlas state and camera must survive a visit")
	atlas.jump(8)
	atlas.visit_selected()
	check(atlas.district.town_name=="交趾" and atlas.district.rain.emitting,"Weather must follow the selected city")
	city=atlas.district
	city.select_view(8)
	check(city.nature.wildlife.birds[0].activity=="觅食","Birds should feed at the opening hour")
	for i in 2: city.advance_requested.emit()
	atlas._process(.016)
	check(city.nature.wildlife.birds[0].activity=="夜栖","Local time controls should send birds back to their perches at night")
	for i in 3: city.season_requested.emit()
	atlas._process(.51)
	check(not city.nature.deciduous_crowns.visible,"Changing season inside a district should shed broadleaf crowns")
	city.leave()
	await process_frame
	if not failed: print("PASS city scale, wall collisions, walkable gateway, weather and round trip")
	quit(1 if failed else 0)
