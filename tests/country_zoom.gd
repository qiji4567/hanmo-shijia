extends SceneTree

var failed := false

func check(ok:bool,message:String) -> void:
	if not ok:
		failed=true
		printerr(message)

func _initialize() -> void: call_deferred("run")

func run() -> void:
	var atlas=preload("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	atlas.toggle_habitats()
	check(atlas.habitat_key.visible and atlas.habitats.sample(Vector2((83.-103.)*2.8,(34.-38.)*2.4))=="arid","National habitat map must agree with desert ground cover")
	atlas.toggle_overlay()
	check(atlas.analysis_layer.visible and not atlas.showing_habitats,"Weather and habitat legends must match the active layer")
	atlas.toggle_overlay()
	var middle := root.get_visible_rect().size*.5
	var wheel := InputEventMouseButton.new()
	wheel.position=middle
	wheel.pressed=true
	wheel.button_index=MOUSE_BUTTON_WHEEL_UP
	# Position the camera well outside the old city-only entry radius.
	atlas.focus=atlas.relief.lonlat(115.25,35.38)
	atlas.distance=5.3
	atlas.camera_update()
	var metres_per_unit:float=111195.08*cos(deg_to_rad(35.38))/2.8
	check(absf(atlas.map_surface.basis.y.y*metres_per_unit-atlas.relief.METRES_PER_UNIT)<.1,"Surveyed altitude must use metre scale at the regional handoff")
	var visible_map:Vector2=Vector2(atlas.view_focus.x,atlas.view_focus.z)
	atlas.focus=atlas.relief.lonlat(115.43,35.49)
	atlas._unhandled_input(wheel)
	var country=atlas.country
	check(country!=null,"Wheel must enter the countryside away from named towns")
	if country==null:
		quit(1)
		return
	check(country.land.to_map(country.center).distance_to(visible_map)<.00002,"Handoff must start over the rendered place while a pan is still moving")
	var original:Vector2=country.land.to_map(country.target)
	var initial_radius:float=country.radius
	for i in 48:
		if country.on_foot: break
		country.zoom(true,middle)
		country.present(.2,atlas.climate.sample_at(original.x,original.y),0,10.,false,"晴")
	check(initial_radius>10000. and country.on_foot,"Regional wheel zoom must reach eye level")
	check(absf(country.camera.position.y-country.land.height_at(country.center.x,country.center.y)-1.68)<.02,"Walking camera must be at human eye level")
	check(country.land.to_map(country.target).distance_to(original)<.00001,"Centred zoom must retain geographic position")
	check(not country.tiles.is_empty(),"Nearby terrain must load scenery")
	country.zoom(false,middle)
	check(not country.on_foot and country.scale_bar.visible,"Wheel down must restore the scale bar")
	country.elevation=.17
	for i in 100:
		if atlas.country==null: break
		country.zoom(false,middle,true)
		atlas._process(.18)
	check(absf(atlas.view_pitch-.17)<.005,"Returning from the countryside must keep the rendered shallow angle")
	check(atlas.country==null and atlas.cam.current and atlas.atlas_ui.visible,"Zoom out to the atlas")
	check(Vector2(atlas.focus.x,atlas.focus.z).distance_to(original)<.00001,"Return to the geographic point just visited")
	atlas.jump(1)
	atlas.open_country(.025)
	country=atlas.country
	country.zoom(true,middle)
	check(atlas.district==null and atlas.country==country,"Inspecting the city from the countryside must keep its terrain")
	country.enter_button.pressed.emit()
	check(atlas.district!=null and atlas.district.town_name==atlas.scenario.cities[0][0],"Explicit town entry must open the named settlement")
	if atlas.district!=null: atlas.district.leave()
	check(atlas.country==country and country.camera.current and country.controls.visible,"Leaving a town must restore its surrounding countryside")
	country.closed.emit()
	atlas.visit(0)
	var city=atlas.district
	var ridge:=Vector2(4096.,-2560.)
	var ground:Vector2=city.land.region_center+ridge
	check(absf(city.land.height_at(ridge.x,ridge.y)+city.land.region_datum-city.land.region.height_at(ground.x,ground.y))<.02,"City skyline must use the surrounding region's physical elevation")
	city.target=Vector3(1999.,0,0)
	city.translate_target(Vector3(5.,0,0))
	check(atlas.district==null and atlas.country!=null,"Crossing the district edge must continue on regional terrain")
	country=atlas.country
	check(absf(country.target.x-country.places.coordinates[0].x-2004.)<.01,"District crossing must preserve the ground offset")
	country.center+=Vector2(33600.,0.)
	country.target=country.center+Vector2(176.,-48.)
	country.view_radius=85.
	country.radius=48.
	var before_center:Vector2=country.land.to_map(country.center)
	var before_target:Vector2=country.land.to_map(country.target)
	var prior_camera=country.camera
	atlas.rebase_country(country.get_instance_id())
	check(atlas.country==country and country.camera==prior_camera,"Floating origin must retain the active scene and camera")
	check(country.land.to_map(country.center).distance_to(before_center)<.00002 and country.land.to_map(country.target).distance_to(before_target)<.00002,"Floating origin must retain the rendered and destination coordinates")
	check(absf(country.view_radius-85.)<.01 and country.radius==48.,"Floating origin must retain an in-progress zoom")
	country.closed.emit()
	atlas.focus=atlas.relief.lonlat(126.,30.)
	atlas.open_country(.006)
	country=atlas.country
	country.toggle_foot()
	check(country.on_foot and country.sailing and country.boat.visible,"Deep zoom on open water must enter the boat")
	var old:Vector2=country.target
	country.move_target(old+Vector2(.025,0))
	check(country.target.x>old.x,"Human-scale movement must survive at eastern longitudes")
	country.closed.emit()
	await process_frame
	if not failed: print("PASS atlas zoom through countryside to foot scale, town entry and geographic return")
	quit(1 if failed else 0)
