extends SceneTree

const Layout = preload("res://atlas/city_layout.gd")
const Country = preload("res://atlas/country.gd")
const NationalTowns = preload("res://atlas/settlements.gd")
const Relief = preload("res://atlas/relief.gd")
var failed := false

func check(condition:bool, message:String) -> void:
	if not condition:
		failed = true
		printerr(message)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	# Use scenario-supplied ranks and names unknown to the built-in catalogue.
	var cities := [["测试京城",112.45,34.62,6],["测试村落",115.05,35.11,0]]
	var relief := Relief.new()
	relief.build(190)
	var icon := NationalTowns.new()
	root.add_child(icon)
	icon.build(cities,relief)
	var national:PackedVector3Array = icon.get_child(0).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var west := INF
	var north := INF
	for vertex in national:
		west = minf(west,vertex.x*111320.*cos(deg_to_rad(cities[0][2]))/2.8)
		north = minf(north,vertex.z*111320./2.4)
	var city_bounds := Layout.footprint(6)
	check(absf(west-city_bounds.position.x)<10. and absf(north-city_bounds.position.y)<10., "National mesh must reach the actual capital west and north walls")

	var countryside := Country.new()
	root.add_child(countryside)
	var anchor := relief.lonlat(cities[0][1],cities[0][2])
	countryside.build(relief,Vector2(anchor.x,anchor.z),.02,0.,.9,190,ThemeDB.fallback_font,cities)
	var places = countryside.places
	var origin:Vector2 = places.coordinates[0]
	var visits:Array[int] = []
	countryside.visit_requested.connect(func(index:int): visits.append(index))
	check(places.footprints[0].size==city_bounds.size and places.footprints[1].size==Layout.footprint(0).size, "Countryside must preserve custom scenario ranks")
	var suburb:PackedVector3Array = places.active[0].buildings.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var north_wall := false
	var west_wall := false
	for vertex in suburb:
		if absf(vertex.x+1000.)<140. and absf(vertex.z-city_bounds.position.y)<3.:
			north_wall = true
		if absf(vertex.z+1500.)<140. and absf(vertex.x-city_bounds.position.x)<3.:
			west_wall = true
	check(north_wall and west_wall, "Country mesh must draw both walls kilometres from the old core")
	var gates:Dictionary = Layout.landmarks(6).gates
	for name in ["north","west"]:
		var outwards := Vector2.UP if name=="north" else Vector2.LEFT
		countryside.target = origin+gates[name]+outwards*26.
		countryside.center = countryside.target
		countryside.on_foot = true
		countryside.sailing = false
		visits.clear()
		countryside.move_target(origin+gates[name]+outwards*18.)
		check(visits.is_empty() and countryside.target.distance_to(origin+gates[name]+outwards*18.)<.01, "Walking up to the "+name+" gate must retain the countryside and position")
		countryside.on_foot = false
		countryside.target = origin+gates[name]-outwards*80.
		countryside.center = countryside.target
		countryside.radius = 900.
		visits.clear()
		countryside.zoom(true,root.get_visible_rect().size*.5)
		check(visits.is_empty(), "Inspecting the "+name+" gate must retain the countryside")
		countryside.enter_place()
		check(visits==[0], "Explicit town entry must work at the "+name+" gate")
		visits.clear()
		countryside.toggle_foot(false)
		countryside.move_target(countryside.target+outwards*1.)
		check(visits.is_empty() and countryside.on_foot, "Returning on foot must not immediately reopen the district")
	var farm := preload("res://atlas/country_settlement.gd").new()
	farm.named_site = places.footprints[0]
	check(farm.occupied(origin.x-1900.,origin.y-2800.) and not farm.occupied(origin.x+1000.,origin.y), "Rural plots must respect full urban boundary")
	farm.free()
	countryside.free()
	icon.free()
	if not failed:
		print("PASS national and country town footprints, outer-gate walking and zoom, return hysteresis, custom ranks")
	quit(1 if failed else 0)
