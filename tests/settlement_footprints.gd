extends SceneTree
## Exercise one playable district per rank, or pass -- --all for the entire atlas.
## WORLD_LIST accepts a comma-separated list of zero-based indices for a partial run.
const Layout = preload("res://atlas/city_layout.gd")
const Places = preload("res://atlas/settlement_catalog.gd")
const Housing = preload("res://atlas/city_housing.gd")
const Scenario = preload("res://atlas/han_scenario.gd")
const EXAMPLES := ["柳溪村","桑田乡","河津镇","许县","建业","长安","洛阳"]
const AREA := ["0.4588","0.8772","1.5008","2.4424","3.872","6.1204","9.5"]

func _initialize() -> void: run.call_deferred()

func run() -> void:
	var atlas = preload("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic = false
	assert(atlas.scenario.cities.size() == Places.CITIES.size() and Places.CITIES.size() >= 157)
	assert(Scenario.new(true).cities.size() == 30)
	var entry:Button
	for node in atlas.town_button.get_parent().get_children():
		if node is Button and node.text == "俯瞰聚落":
			entry = node
	assert(entry != null)
	var indices:Array[int] = []
	if "--all" in OS.get_cmdline_user_args():
		indices.assign(range(atlas.scenario.cities.size()))
	elif OS.has_environment("WORLD_LIST"):
		for raw in OS.get_environment("WORLD_LIST").split(",",false):
			assert(raw.is_valid_int())
			indices.append(int(raw))
	else:
		for example in EXAMPLES:
			indices.append(atlas.scenario.cities.find_custom(func(p): return p[0] == example))
	assert(not indices.is_empty())
	for index in indices:
		assert(index >= 0 and index < atlas.scenario.cities.size())
		var place:String = atlas.scenario.cities[index][0]
		var rank:int = atlas.scenario.cities[index][3]
		atlas.jump(index+1)
		var area:String = AREA[rank]+" 平方公里"
		assert("聚落 "+area in atlas.status.text and "辖区" in atlas.status.text)
		entry.pressed.emit()
		var d = atlas.district
		assert(d.town_name == place and d.town_rank == rank)
		assert(d.selection == 4 and not d.on_foot)
		d.street()
		assert(d.on_foot)
		var overview_button:Button
		for button in d.controls.find_children("*","Button",true,false):
			if button.pressed.is_connected(d.overview):
				overview_button=button
				break
		assert(overview_button != null and overview_button.text in ["全城俯瞰","聚落俯瞰"])
		overview_button.pressed.emit()
		await process_frame
		await process_frame
		var layout:Dictionary = d.city_layout
		var bounds:Rect2 = layout.bounds
		var district_map := Layout.landmarks(rank,Places.fortified(place))
		assert(bounds == Layout.footprint(rank) and bounds == district_map.bounds)
		assert(layout.walled == district_map.walled and layout.lots.size() == district_map.lots.size())
		assert(d.walk_bounds.encloses(bounds))
		assert(d.selection == 4 and not d.on_foot and d.radius >= bounds.size.x)
		assert(area in d.caption.text and str(layout.lots.size())+" 处" in d.caption.text)
		assert("东西 %.0f 米 × 南北 %.0f 米" % [bounds.size.x,bounds.size.y] in d.caption.text)
		assert(d.caption.get_global_rect().end.x <= root.get_visible_rect().end.x)
		d.city_book.open_book()
		assert(area in d.city_book.area_label.text and "辖区" in d.city_book.area_label.text)
		d.city_book.hide()
		var roster = d.townsfolk
		assert(roster.household_count == layout.lots.size())
		var cells := {}
		var extent := Rect2(layout.lots[0].entrance, Vector2.ZERO)
		for n in roster.household_count:
			var home:Vector3 = roster.resident_state(roster.core_count+n).home_position
			var at := Vector2(home.x,home.z)
			assert(bounds.has_point(at) and at.distance_to(layout.lots[n].entrance) < .05)
			extent = extent.expand(at)
			cells[Vector2i((at-bounds.position)*4./bounds.size)] = true
		# Each side has an entrance within a block plus the market road width.
		# Stockaded villages leave more room along both sides of the gate.
		var margin:float = Layout.PITCH[rank] + 8.
		assert(cells.size() == 16 and extent.grow(margin).encloses(bounds),place)
		var houses := 0
		for layer in d.get_children():
			if layer is Housing:
				for block in layer.get_children():
					if block is StaticBody3D:
						# Four walls with two triangles each per physical dwelling.
						houses += block.get_child(0).shape.get_faces().size()/24
		assert(houses >= roster.household_count)
		var path := Layout.route(layout,layout.gates.south,layout.gates.north)
		var length := 0.
		for k in range(1,path.size()): length += path[k-1].distance_to(path[k])
		assert(length >= bounds.size.y)
		print(index," ",place, "  ", area, "  homes=",roster.household_count,"  address span=",extent.size,"  occupied=",cells.size(),"/16  colliders=",houses,"  south to north=",length," m")
		atlas.return_to_map()
		await process_frame
	print("PASS ",indices.size()," playable settlement footprints, addresses, house colliders, overview controls and street maps")
	quit()
