extends SceneTree

const Weather = preload("res://atlas/world_weather.gd")
const Catalog = preload("res://atlas/constellation_catalog.gd")
const GroundWeather = preload("res://atlas/ground_weather.gd")
const SkyView = preload("res://atlas/constellation_view.gd")

var atlas
var failed := false

func check(passed: bool, message: String) -> bool:
	if not passed:
		failed = true
		printerr(message)
	return passed

func _initialize() -> void:
	call_deferred("run")

func wheel(direction: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = direction
	event.position = root.get_visible_rect().size * 0.5
	event.global_position = event.position
	event.pressed = true
	root.push_input(event, true)

func map_key() -> void:
	push_key(KEY_M)

func push_key(key:Key)->void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event, true)

func press_button(parent: Node, caption: String) -> bool:
	for node in parent.find_children("*", "Button", true, false):
		if node.text == caption and node.is_visible_in_tree():
			node.pressed.emit()
			return true
	return check(false, "Visible action missing: " + caption)

func pick_location(globe, caption: String) -> bool:
	for i in globe.menu.item_count:
		if globe.menu.get_item_text(i) == caption:
			globe.menu.select(i)
			globe.menu.item_selected.emit(i)
			return true
	return check(false, "Destination missing: " + caption)

func test_planet_entry() -> void:
	for i in 5:
		if atlas.planet != null:
			break
		wheel(MOUSE_BUTTON_WHEEL_DOWN)
		atlas._process(.20)
	var globe = atlas.planet
	if not check(globe != null, "National map must zoom out into the planet"):
		return
	check(root.get_camera_3d() == globe.camera and not atlas.atlas_ui.visible, "Planet must own the camera and HUD")
	check(globe.geo.boundaries().size() == 241 and globe.plate_lines.mesh != null, "PB2002 boundaries must produce a mesh")
	globe.plate_switch.button_pressed = true
	check(globe.plate_lines.visible, "Tectonic layer switch must show its mesh")
	globe.plate_switch.button_pressed = false
	check(not globe.plate_lines.visible, "Tectonic layer switch must hide the mesh")
	for entry in globe.geo.PLACES:
		var here: Dictionary = globe.geo.describe(entry.position, atlas.calendar)
		if entry.kind == "岛屿":
			check(here.land and here.island == entry.name, entry.name + " must be on its island")
		elif entry.kind == "板块":
			check(here.plate == entry.name, entry.name + " must agree with plate polygons")
		elif entry.kind in ["大洲", "大洋"]:
			check(here.region == entry.name, entry.name + " must agree with the region grid")
			if entry.kind == "大洲":
				check("平方千米" in entry.detail, "Continent details must display area")
	var summer: float = atlas.Almanac.TERM_HOURS * 9
	var south: Dictionary = globe.geo.describe(Vector2(0,-90), summer)
	var north: Dictionary = globe.geo.describe(Vector2(0,90), summer)
	check(south.region == "南极洲" and "南半球" in south.hemisphere and south.daylight_hours == 0., "Antarctic winter must show polar night")
	check(north.region == "北冰洋" and north.daylight_hours == 24., "Arctic summer must show polar day")
	press_button(globe, "赤道环行")
	check(globe.playing and globe.active_journey, "Equatorial trip must start")
	var start: Vector2 = globe.focus
	globe.progress.value = 0.55
	check(globe.focus.x < -150. and is_zero_approx(globe.focus.y) and not globe.playing, "Progress slider must cross the antimeridian and pause")
	globe.travel.pressed.emit()
	globe._process(40.)
	check(not globe.playing and is_equal_approx(globe.fraction, 1.) and globe.focus.distance_to(start)<0.001, "Circumnavigation must end at its start")
	check("40,075" in globe.reading.text and "已回到起点" in globe.reading.text, "Completed distance must be visible")
	map_key()
	check(atlas.planet == null and root.get_camera_3d() == atlas.cam, "M must restore the national map")

func test_district_roundtrip() -> void:
	atlas.visit(0)
	var town = atlas.district
	town.street()
	var expected: Vector2 = atlas.player_location()
	var walker: Vector3 = town.walker.position
	var viewpoint: Transform3D = town.camera.transform
	map_key()
	if not check(atlas.planet != null, "M in town must open globe"):
		return
	check(atlas.planet.origin.distance_to(expected) < 0.0001, "Globe origin must include walker offset")
	check(not town.is_physics_processing() and not town.controls.visible, "Hidden town input and controls must pause")
	map_key()
	check(atlas.district == town and town.on_foot and town.controls.visible and town.is_physics_processing(), "Town walkthrough must resume")
	check(town.camera.current and town.camera.transform.is_equal_approx(viewpoint) and town.walker.position.is_equal_approx(walker), "Walking position and camera must survive round trip")
	town.leave()
	atlas.focus = atlas.relief.lonlat(115.25,35.38)
	atlas.globe_button.pressed.emit()
	if not check(atlas.planet != null, "Globe HUD button must open globe"):
		return
	press_button(atlas.planet, "进入此地")
	check(atlas.country != null and not atlas.global_ground, "Han coordinates must load campaign terrain and cities")
	check(atlas.player_location().distance_to(Vector2(115.25,35.38)) < .0001, "Han landing must retain selected coordinates")

func test_global_ground(caption: String, marine: bool) -> void:
	if atlas.planet == null:
		map_key()
	var globe = atlas.planet
	if not check(globe != null, "Globe must open for overseas travel"):
		return
	if not pick_location(globe, caption):
		return
	var destination: Vector2 = globe.focus
	press_button(globe, "进入此地")
	var country = atlas.country
	if not check(country != null and atlas.global_ground and atlas.planet == null, caption + " must load global terrain"):
		return
	check(atlas.player_location().distance_to(destination)<0.0001, caption + " landing must preserve geographic coordinates")
	country.foot_button.pressed.emit()
	check(country.on_foot and country.sailing == marine and country.boat.visible == marine, caption + " must select walking or boating from the actual surface")
	atlas._process(0.)
	var distance_before: float = atlas.foot_km
	Input.action_press("ui_right")
	atlas._process(4.)
	Input.action_release("ui_right")
	atlas._process(0.)
	var moved: Vector2 = atlas.player_location()
	check(moved.distance_to(destination) > .00002, "Movement input must change position at " + caption)
	check(atlas.foot_km > distance_before and atlas.foot_km < distance_before+.02, "Record movement, exclude travel jumps")
	check(atlas.footprints[-1].size() >= 2, "Record at least two footprint positions")
	for i in 65:
		if atlas.planet != null:
			break
		wheel(MOUSE_BUTTON_WHEEL_DOWN)
		atlas._process(.18)
	if not check(atlas.planet != null and atlas.country == null, "Zoom out from overseas terrain must restore globe"):
		return
	check(atlas.planet.origin.distance_to(moved)<.0001 and atlas.planet.trace_km >= atlas.foot_km, "Overseas globe return must show latest position and trace")
	# Looking at a different marker must not replace the saved ground location.
	pick_location(atlas.planet, "南极洲")
	map_key()
	if check(atlas.planet == null and atlas.global_ground and atlas.country != null, "M must return to the overseas ground after zooming out"):
		check(atlas.player_location().distance_to(moved) < .0001 and atlas.country.camera.current, "Overseas return must restore the moved position and local camera")

func test_ground_border() -> void:
	map_key()
	if not check(atlas.planet != null, "Must open globe before approaching campaign boundary"):
		return
	var inner := Vector2(83.9499, 9.6)
	var outer := Vector2(83.9502, 9.6)
	atlas.planet.land_requested.emit(atlas.coordinates(inner), false)
	var national = atlas.country
	if not check(national != null and not atlas.global_ground, "Just inside east boundary must use Han terrain"):
		return
	national.foot_button.pressed.emit()
	check(national.on_foot and national.sailing, "East boundary route must start on the water")
	national.heading = 0.8
	national.elevation = 0.14
	national.move_target(national.land.from_map(outer))
	await process_frame
	if not check(atlas.country != null and atlas.global_ground, "Forward movement must cross from Han terrain to world terrain"):
		return
	var overseas = atlas.country
	check(atlas.player_location().distance_to(atlas.coordinates(outer)) < .0001, "Crossing east boundary must retain destination")
	check(overseas.on_foot and overseas.sailing and is_equal_approx(overseas.heading,.8) and is_equal_approx(overseas.elevation,.14), "Crossing the boundary at sea must keep the boat and look direction")
	# The smaller inbound threshold prevents switching repeatedly on one edge.
	var back := Vector2(83.898, 9.6)
	overseas.move_target(overseas.land.from_map(back))
	await process_frame
	if check(atlas.country != null and not atlas.global_ground, "Movement inland must return to Han terrain"):
		check(atlas.player_location().distance_to(atlas.coordinates(back)) < .0001, "Crossing back must keep position")
		check(atlas.country.on_foot and atlas.country.sailing and is_equal_approx(atlas.country.heading,.8), "Return crossing must preserve sailing and heading")

func test_global_wildlife(caption:String, expected:String) -> void:
	if atlas.planet == null: map_key()
	if not pick_location(atlas.planet,caption): return
	press_button(atlas.planet,"进入此地")
	var country = atlas.country
	if not check(country!=null and atlas.global_ground,"Wildlife destination must load global terrain"): return
	for i in 14: atlas._process(.13)
	var candidates := {}
	country.collect_wildlife(candidates)
	if check(candidates.has(expected),caption+" lacks "+expected+" in "+str(candidates.keys())):
		var member:Node3D = candidates[expected][0]
		var point := member.global_position
		country.target = Vector2(point.x,point.z)
		# Cycle until the requested species is focused; nearby herds may sort first.
		for _i in 8:
			if not press_button(country, "观察下一种" if country.observed != null else "观察生物"):
				break
			if country.observed_kind == expected:
				break
		var solitary:bool = country.observed_population <= 1
		var census_ok:bool = country.observed_population > 0 and (
			("独行" in country.help.text) if solitary else ("族群" in country.help.text))
		check(country.observed_kind==expected and census_ok,
			caption+" must offer the local population and show its count")
		if not preload("res://atlas/ecosystem_chapters.gd").note_for(expected).is_empty():
			check("食物关系" in country.help.text or "群体关系" in country.help.text,
				caption+" observation should include ecological notes")

func test_weather_and_sky() -> void:
	if atlas.planet == null: map_key()
	var globe = atlas.planet
	pick_location(globe,"撒哈拉沙漠")
	check("干旱沙漠" in globe.weather_reading.text and "°C" in globe.weather_reading.text,"Sahara must show arid climate and temperature")
	pick_location(globe,"格陵兰冰原")
	var ice := atlas.weather_on_globe(globe.focus,globe.calendar) as Dictionary
	check("极地冰原" in globe.weather_reading.text and ice.temp<0. and ice.snow>0.,"Greenland must show freezing temperatures and snow cover")
	var old_time:float = globe.calendar
	press_button(globe,"寻找海上风暴")
	check(globe.weather_switch.button_pressed and globe.grid_hour==old_time,"Storm finder must display the weather map for the current time")
	globe.find_land_weather("积雪中降雪")
	var snowy:Dictionary=atlas.weather_on_globe(globe.focus,globe.calendar)
	check(not snowy.marine and Weather.precipitation_kind(snowy)==4 and snowy.snow>=.40,
		"Snow finder must select a current land snowfall with an existing snowpack")
	for condition in ["微风","绵绵细雨","雷暴"]:
		globe.find_land_weather(condition)
		var forecast := atlas.weather_on_globe(globe.focus,globe.calendar) as Dictionary
		var found:bool = Weather.caption(forecast)==condition or (condition=="微风" and Weather.wind_caption(forecast.wind.length())==condition)
		check(found and not forecast.marine,"Land weather finder must locate "+condition)
	press_button(globe,"推演 8 小时")
	check(globe.calendar==old_time+8. and atlas.calendar==globe.calendar and globe.grid_hour==globe.calendar,
		"Globe weather and daylight must update from the campaign clock")
	press_button(globe,"寻找海上风暴")
	var selected := atlas.weather_on_globe(globe.focus,globe.calendar) as Dictionary
	check(selected.marine and Weather.caption(selected)=="海上风暴","Storm finder must select a real simulated storm at sea")
	press_button(globe,"进入此地")
	var country = atlas.country
	if not check(country!=null and atlas.global_ground,"Selected storm must enter global terrain"): return
	check(Weather.caption(country.weather)==Weather.caption(selected) and is_equal_approx(country.weather.temp,selected.temp),
		"Ground weather must match the selected globe location and time")
	press_button(country,"登舟观水")
	atlas._process(.25)
	check(country.sailing and country.rain.emitting,"Boating into a storm must show falling rain")
	check(Catalog.FIGURES.size()==90 and Catalog.STARS.size()>700,"Star chart must have all 88 constellations and two asterisms")
	var menu:PopupMenu = country.chart.selector.get_popup()
	menu.id_pressed.emit(1)
	atlas._process(.25)
	check(country.chart.visible and country.chart.tracking and country.chart.mode==1,"All-constellation mode must open at the current ground location")
	var before := country.chart.direction_for(Catalog.STARS[0]) as Vector3
	atlas.advance_time(4.)
	atlas._process(.25)
	check(before.angle_to(country.chart.direction_for(Catalog.STARS[0]))>.5,"The star chart must move with the local sidereal sky")
	menu.id_pressed.emit(3)
	atlas._process(.25)
	check(country.chart.aim_direction().is_equal_approx(country.weather.moon_dir) and country.help.text.contains("月亮"),
		"Moon mode must follow the same moon as the rendered sky")
	menu.id_pressed.emit(0)
	check(not country.chart.visible,"The star chart must be dismissible")

func test_local_frames() -> void:
	var land = preload("res://atlas/planet_land.gd").new()
	land.set_anchor(atlas.map_point(Vector2(179.9998, 0.)))
	var across: Vector2 = land.to_map(Vector2(1000., 0.))
	var dateline: Vector2 = atlas.coordinates(across)
	check(absf(dateline.x + 179.9912) < .0001 and absf(dateline.y) < .00001, "One kilometre east across 180 degrees must reach the western hemisphere")
	check(land.from_map(atlas.map_point(dateline)).distance_to(Vector2(1000., 0.)) < 5., "Antimeridian must round-trip to the short distance")
	for latitude in [89.9, -89.9]:
		land.set_anchor(atlas.map_point(Vector2(45., latitude)))
		var north: Vector2 = atlas.coordinates(land.to_map(Vector2(0.,-1000.)))
		var east: Vector2 = atlas.coordinates(land.to_map(Vector2(1000.,0.)))
		check(absf(north.y-latitude-.008993)<.0001 and absf(north.x-45.)<.001, "North must increase latitude near either pole")
		check(east.x>50. and east.x<50.3 and absf(east.y-latitude)<.0006, "East near either pole must preserve handedness")
		var poleward := Vector2(0., -20000.*signf(latitude))
		var beyond: Vector2 = atlas.coordinates(land.to_map(poleward))
		check(absf(beyond.x+135.) < .001 and absf(absf(beyond.y)-89.9201) < .001, "Crossing a pole must emerge on the opposite meridian")
		check(land.from_map(atlas.map_point(beyond)).distance_to(poleward)<4., "Polar return must preserve distance and direction")
	var center := Vector2(15000.,-31000.)
	check(is_zero_approx(land.curve_drop(center,center)), "Ground must be tangent under the observer")
	check(absf(land.curve_drop(center+Vector2(10000.,0.),center)-7.848)<.002, "At 10 km the surface must lie 7.85 m below the tangent")
	check(absf(land.curve_drop(center+Vector2(0.,4627.),center)-1.68)<.01, "A 1.68 m eye height must give a sea horizon of about 4.63 km")
	land.free()

func test_continuous_zoom()->void:
	if atlas.country!=null: atlas.close_country(false)
	if atlas.planet==null: map_key()
	var globe=atlas.planet
	if not pick_location(globe,"江南水乡"): return
	var destination:Vector2=globe.focus
	for i in 30: wheel(MOUSE_BUTTON_WHEEL_UP)
	check(atlas.planet==globe and atlas.country==null,"Fast wheel input must wait for the globe camera to reach the local scene")
	globe._process(.8)
	globe._process(.02)
	var country=atlas.country
	if not check(country!=null and not atlas.global_ground,"At 500 km, Jiangnan must enter regional 3D terrain directly"): return
	check(absf(country.camera_altitude()-500000.)<10.,"Handoff must keep a 500 km camera height")
	check(atlas.player_location().distance_to(destination)<.0001,"Handoff must retain its geographic focus")
	for i in 80: wheel(MOUSE_BUTTON_WHEEL_UP)
	check(not country.on_foot and country.foot_entry_pending,"Fast wheel input must interpolate down to walking height before inspection")
	for i in 120:
		if country.on_foot and is_equal_approx(country.view_inspection_height,.01): break
		atlas._process(.045)
	if not check(atlas.country==country and country.on_foot,"Close zoom at the Jiangnan site must stay in the same 3D terrain"): return
	check(is_equal_approx(country.view_inspection_height,.01) and country.camera.near<.005,"Inspection must stop at one centimetre with a usable near plane")
	var point:Vector2=country.center
	var surface:float=maxf(country.land.drawn_height_at(point.x,point.y),country.bridge_height(point,true))
	check(absf(country.camera.position.y-surface-.01)<.002,"Centimetre camera must remain above the drawn surface")
	check(country.scale_bar.visible and "毫米" in country.scale_bar.reading,"Close inspection must display a measurable scale")
	# The player has turned around on foot. A north-up globe should continue
	# from the outgoing camera pose when the outward zoom reaches orbit.
	country.heading=2.3
	country.flight_elevation=.17
	country.overhead_view=false
	var departure:Array[Basis]=[]
	country.closed.connect(func(): departure.append(country.camera.basis))
	for i in 100: wheel(MOUSE_BUTTON_WHEEL_DOWN)
	check(atlas.country==country and country.exit_pending,"Fast outward zoom must wait for the upper camera handoff")
	for i in 16:
		if atlas.planet!=null: break
		atlas._process(.09)
	check(atlas.planet!=null and atlas.country==null,"Outward zoom must return to the globe at the same scale")
	check(departure.size()==1 and departure[0].z.y>.999 and departure[0].y.z<-.999,"High-altitude terrain must align progressively with the north-up globe")
	if atlas.planet!=null: check(atlas.planet.origin.distance_to(destination)<.0001,"The globe must return to Jiangnan")

func test_city_inspection()->void:
	if atlas.planet!=null: atlas.close_planet(false)
	if atlas.country!=null: atlas.close_country(false)
	atlas.visit(0)
	var town=atlas.district
	town.start_walk(Vector3(0,0,30))
	for i in 30: town.zoom(true)
	atlas._process(.9)
	var street:float=town.land.street_height_at(0.,30.)
	check(street>.025 and absf(town.camera.position.y-street-.01)<.002,"Town inspection must resolve the built road surface, including its height over the ground")
	test_sky_pose(town.chart,town.camera,Vector3.UP,"centimetre street view")
	town.leave()

func test_sky_pose(chart,camera:Camera3D,up:Vector3,label:String)->void:
	var before:=camera.global_transform
	push_key(KEY_V)
	check(chart.mode==SkyView.LOOK_UP,"V must open sky view from "+label)
	check(camera.global_position.is_equal_approx(before.origin),"Looking up must preserve the observer position in "+label)
	check((-camera.global_basis.z).dot(up)>.3,"Camera must point above the horizon in "+label)
	push_key(KEY_V)
	check(chart.mode==0 and camera.global_transform.is_equal_approx(before),"V must restore the map pose in "+label)

func test_sky_at_all_scales()->void:
	if atlas.planet!=null: atlas.close_planet(false)
	if atlas.country!=null: atlas.close_country(false)
	atlas._process(.04)
	test_sky_pose(atlas.atlas_chart,atlas.cam,Vector3.UP,"national atlas")
	map_key()
	var globe=atlas.planet
	test_sky_pose(globe.chart,globe.camera,globe.camera.position.normalized(),"globe")
	if not pick_location(globe,"喜马拉雅山脉"): return
	push_key(KEY_V)
	globe.land_requested.emit(globe.focus,true)
	var country=atlas.country
	if not check(country!=null and country.chart.mode==SkyView.LOOK_UP,"Sky direction must carry through descent from globe to 500 km"): return
	var sky_height:float=country.camera_altitude()
	push_key(KEY_V)
	check(is_equal_approx(country.camera_altitude(),sky_height) and roundi(sky_height/1000.)==500,"Sky view must preserve 500 km height")
	test_sky_pose(country.chart,country.camera,Vector3.UP,"500 km terrain view")
	country.toggle_foot(false)
	for i in 30: country.zoom(true,root.get_visible_rect().size*.5)
	atlas._process(1.2)
	check(country.on_foot and is_equal_approx(country.view_inspection_height,.01),"Set up centimetre-level country view")
	test_sky_pose(country.chart,country.camera,Vector3.UP,"centimetre terrain view")
	atlas.close_country(false)

func run() -> void:
	# This test simulates several seconds between single frames. The audio test
	# drives the playback nodes directly without simulated travel jumps.
	GroundWeather.sound_enabled = false
	atlas = preload("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	await process_frame
	atlas.automatic = false
	test_planet_entry()
	if not failed:
		test_district_roundtrip()
	if not failed:
		test_global_ground("马达加斯加岛", false)
	if not failed:
		test_global_ground("太平洋", true)
	if not failed:
		await test_ground_border()
	if not failed:
		test_global_wildlife("塞伦盖蒂草原","zebra")
		test_global_wildlife("塞伦盖蒂草原","wildebeest")
		test_global_wildlife("卡纳季风林","chital")
		test_global_wildlife("卡纳季风林","tiger")
		test_global_wildlife("黄石河谷","bison")
		test_global_wildlife("北美大平原","bison")
		test_global_wildlife("澳洲东部疏林","kangaroo")
		test_global_wildlife("马达加斯加岛","lemur")
		test_global_wildlife("太平洋","skipjack")
	if not failed:
		test_weather_and_sky()
	if not failed:
		test_continuous_zoom()
	if not failed:
		test_city_inspection()
	if not failed:
		test_sky_at_all_scales()
	test_local_frames()
	await process_frame
	if not failed:
		print("PASS globe navigation, wildlife and weather, continuous zoom and sky observation at all map scales")
	atlas.free()
	quit(1 if failed else 0)
