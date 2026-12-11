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
	city.street()
	atlas._process(.1)
	check(city.nature.wildlife.birds[0].activity=="受惊飞起","Stepping down at the meadow should flush nearby feeding birds")
	for i in 2: city.advance_requested.emit()
	atlas._process(.016)
	check(city.nature.wildlife.birds[0].activity=="夜栖","Local time controls should send birds back to their perches at night")
	for i in 3: city.season_requested.emit()
	atlas._process(.51)
	check(city.nature.deciduous_crowns.visible and "暖地凉季" in city.caption.text,"Jiaozhi's lowland canopy stays green in the calendar winter")
	city.leave()
	await process_frame
	atlas.jump(7)
	atlas.visit_selected()
	city=atlas.district
	check(city.town_name=="辽东" and not city.nature.deciduous_crowns.visible,"Liaodong sheds deciduous crowns during the same winter")
	city.season_requested.emit()
	atlas._process(.51)
	check(city.nature.deciduous_crowns.visible,"Liaodong's deciduous crowns return in spring")
	for i in 3: city.season_requested.emit()
	atlas._process(.51)
	check(not city.nature.deciduous_crowns.visible and city.land.winter_stands.visible,"Changing to winter inside Liaodong exposes bare boughs")
	city.leave()
	await process_frame
	atlas.open_nature()
	atlas.visit_nature_site({"town":"柳溪村","wildlife":true})
	city=atlas.district
	var initial_count: int = city.observed_animals().filter(func(a): return a.species=="鹿").size()
	check(initial_count>5,"The visited district must draw its regional deer population")
	city.dusk_button.pressed.emit()
	for i in 190: atlas._process(.05)
	var wildlife = city.nature.wildlife
	check(not wildlife.carcass.is_empty() and city.caption.text.contains("分食鹿肉"), "The forest viewpoint at dusk should show the wolves feeding")
	check(city.watching_pack and city.target.distance_to(wildlife.wolves[0].body.position)<2., "The hunt must stay in view as the pack moves")
	var active: Array = city.observed_animals()
	check(active.filter(func(a):return a.species=="鹿").size()==initial_count-1 and city.case_subject("deer").index==0,"The fallen deer leaves the live picker without renumbering the village deer")
	check(active.any(func(a):return a.species=="狼" and a.activity=="低头分食鹿肉"),"The field guide must reflect feeding on the ground")
	city.translate_target(Vector3.RIGHT)
	check(not city.watching_pack,"Panning should release the forest camera")
	if not failed: print("PASS city scale, collisions, weather, round trip and observable dusk hunt")
	quit(1 if failed else 0)
