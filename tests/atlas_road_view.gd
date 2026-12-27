extends SceneTree

const Geo = preload("res://atlas/map_geography.gd")
const Atlas = preload("res://atlas/atlas.tscn")
const Layout = preload("res://atlas/road_layout.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var atlas = Atlas.instantiate()
	root.add_child(atlas)
	atlas.automatic = false
	var area := Geo.coverage(atlas.relief.hydro,atlas.relief.W,atlas.relief.H)
	assert(absf(area.total-24104588.5)<1. and absf(area.sea-5712592.1)<1.)
	assert("2410.46" in atlas.coverage_label.text and ("%d 条通路" % atlas.scenario.routes.size()) in atlas.coverage_label.text)
	assert(is_equal_approx(Geo.local_hour(10.,73.)+4., Geo.local_hour(10.,133.)))
	atlas.visit(21) # Dunhuang, west of the register's reference meridian.
	assert(is_equal_approx(atlas.district.local_hour, Geo.local_hour(10.,94.66)))
	atlas.wait_until_dusk()
	assert(is_equal_approx(atlas.district.local_hour,17.75))
	atlas.return_to_map()
	atlas.road_button.pressed.emit()
	var layer = atlas.road_atlas
	assert(layer.visible and layer.route_picker.item_count == atlas.scenario.routes.size() and layer.road_mesh.mesh)
	var sum_km := 0.0
	var crews := 0
	for route: Dictionary in layer.layout.routes:
		sum_km += route.distances[-1]/1000.
		crews += atlas.roads.traffic_on(route.a,route.b,10.).size()
		for p: Vector2 in route.points:
			assert(atlas.relief.hydro[atlas.relief.idx(p.x,p.y)] not in [0,3], "Route went into the ocean or a lake")
	atlas.advance_time(15.)
	atlas.update_reports()
	layer.observe.pressed.emit()
	var country = atlas.country
	var id: String = layer.parties[layer.party_picker.selected].id
	assert(country and country.transport.actors.has(id) and country.transport.mesh)
	var crew=country.transport.actors[id]
	assert(country.radius<=5.2 and not country.transport.caption.is_empty() and country.transport.caption in country.status.text)
	assert(country.camera.global_position.distance_to(crew.global_position)<6.)
	assert(not country.camera.is_position_behind(crew.global_position+Vector3.UP))
	country.zoom(false,Vector2.ZERO)
	country.zoom(true,Vector2(18,18))
	assert(country.transport.followed==id)
	# Measure the moving cart before advancing over the next hourly hazard tick.
	var route: Dictionary = country.transport.followed_route
	assert(atlas.roads.closure_note(route.a,route.b).is_empty())
	assert(layer.parties[layer.party_picker.selected].moving)
	atlas.automatic = true
	var moving: Vector2 = country.target
	var before: float = country.world_hour
	atlas._process(1.)
	assert(absf(country.world_hour-before-1./3600.)<.0000001)
	assert(country.target.distance_to(moving) > .8 and country.target.distance_to(moving) < 1.9)
	atlas.automatic = false
	var stopped: Vector2 = country.target
	var paused_hour: float = country.world_hour
	atlas._process(.5)
	assert(country.world_hour==paused_hour and country.target.is_equal_approx(stopped))
	atlas.advance_time(.25)
	atlas.present_country(0.)
	assert(country.target.distance_to(stopped)>10. and country.transport.along_road(country.target))
	# A closed road freezes the same crew even as the simulation clock advances.
	if atlas.roads.closure_note(route.a,route.b).is_empty():
		atlas.roads.set_closures({route.a:"测试封路"},country.world_hour)
	atlas.automatic = true
	stopped = country.target
	before = country.world_hour
	country.hud_timer = 0.
	atlas._process(1.)
	assert(country.world_hour>before and country.transport.followed==id)
	assert(country.target.is_equal_approx(stopped) and "封路等候" in country.status.text)
	atlas.automatic = false
	country.move_target(stopped+Vector2.ONE)
	assert(country.transport.followed.is_empty())
	atlas.close_country()
	assert(layer.visible and layer.controls.is_visible_in_tree())
	atlas.regenerate()
	assert(layer.visible and layer.road_mesh.mesh and layer.route_picker.item_count==atlas.scenario.routes.size())
	print("PASS atlas area, local clocks, overland roads, live party and ground tracking; %d route km, %d crews" % [roundi(sum_km),crews])
	quit()
