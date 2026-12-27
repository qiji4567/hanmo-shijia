extends SceneTree

const Atlas = preload("res://atlas/atlas.tscn")
const Example = preload("res://examples/river_valley/atlas.tscn")
const Archive = preload("res://atlas/atlas_save.gd")

func _initialize() -> void:
	call_deferred("run")

func arrive(atlas) -> void:
	atlas.travel_paused = false
	while not atlas.trip.is_empty():
		atlas.progress_journey(1.0)

func run() -> void:
	var path := "user://test_atlas_%d.save" % OS.get_process_id()
	var archive := Archive.new(path)
	var atlas = Atlas.instantiate()
	root.add_child(atlas)
	atlas.automatic = false
	atlas.change_season()
	atlas.advance_time(1.375)
	atlas.open_campaign()
	atlas.campaign_screen.begin_grain_campaign()
	atlas.close_campaign()
	atlas.visit(24)
	atlas.start_journey("洛阳")
	atlas.progress_journey(0.65)
	atlas.travel_paused = true
	var travelling: Dictionary = atlas.trip.duplicate(true)
	var before: Dictionary = atlas.climate.snapshot()
	var traveled: int = atlas.travelled
	var ticks: float = atlas.travel_ticks
	var cam_pos: Vector3 = atlas.cam.position
	assert(travelling.has("collect_month"))
	assert(archive.save_atlas(atlas))
	atlas.travel_paused = false
	atlas.progress_journey(1.0)
	var resumed_weather: Dictionary = atlas.climate.snapshot()
	arrive(atlas)
	assert(atlas.roads.received.get("洛阳") == 1 and not atlas.campaign_screen.world.grain_campaign.atlas_supply.is_empty())
	assert(archive.load_atlas(atlas), archive.message)
	assert(atlas.travel_ui.visible and atlas.trip == travelling and atlas.travel_paused)
	assert(atlas.travelled == traveled and atlas.travel_ticks == ticks and atlas.cam.position.is_equal_approx(cam_pos))
	assert(atlas.climate.snapshot() == before and atlas.roads.received.is_empty())
	assert(atlas.campaign_screen.world == atlas.roads.campaign_world and atlas.roads.campaign_world.grain_campaign.atlas_supply.is_empty())
	atlas.travel_paused = false
	atlas.progress_journey(1.0)
	assert(atlas.climate.snapshot() == resumed_weather)
	atlas.finish_journey(false)
	assert(atlas.district.town_name == "柳溪村" and atlas.roads.received.is_empty())
	assert(archive.load_atlas(atlas))
	arrive(atlas)
	assert(atlas.roads.received.get("洛阳") == 1)
	atlas.start_journey("许县")
	assert(atlas.trip.get("transfer_month") == 0)
	assert(archive.save_atlas(atlas))
	var start_grain: int = atlas.roads.campaign_world.stores[0]
	arrive(atlas)
	assert(atlas.roads.campaign_world.stores[0] == start_grain + 100)
	assert(archive.load_atlas(atlas))
	arrive(atlas)
	assert(atlas.roads.campaign_world.stores[0] == start_grain + 100)
	assert(atlas.roads.received["洛阳"] == 1 and atlas.roads.campaign_world.grain_campaign.atlas_receipts.size() == 1)
	atlas.district.select_view(3)
	atlas.district.street()
	atlas.district.road_panel.show()
	var foot: Vector3 = atlas.district.walker.position
	var receipt: String = atlas.district.receipt_label.text
	assert(archive.save_atlas(atlas))
	atlas.return_to_map()
	assert(archive.load_atlas(atlas))
	assert(atlas.district.walker.position == foot and atlas.district.on_foot and atlas.district.selection == 3)
	assert(atlas.district.receipt_label.text == receipt and atlas.district.road_panel.visible)
	atlas.return_to_map()
	atlas.jump(3)
	atlas.yaw = 0.63
	atlas.camera_update(0.3)
	var view_focus: Vector3 = atlas.view_focus
	assert(archive.save_atlas(atlas))
	atlas.jump(0)
	assert(archive.load_atlas(atlas) and atlas.place_picker.selected == 3 and atlas.view_focus == view_focus)
	check_legacy_atlas(atlas, archive, path)
	atlas.free()

	var custom = Example.instantiate()
	root.add_child(custom)
	assert(not archive.load_atlas(custom))
	assert(custom.district == null and custom.trip.is_empty() and custom.place_picker.selected == 0)
	custom.visit(0)
	custom.start_journey("石桥镇")
	assert(archive.save_atlas(custom))
	custom.finish_journey(false)
	assert(archive.load_atlas(custom))
	arrive(custom)
	assert(custom.roads.received["石桥镇"] == 1 and "茶叶" in custom.district.receipt_label.text)
	# Pre-traffic v5 maps stored the original geodesic quote with no departure time.
	var slot = archive._slot(custom)
	var legacy: Dictionary = slot._read(path)
	legacy.erase("traffic")
	var old_book := preload("res://atlas/post_roads.gd").new(custom.scenario.cities,custom.scenario.routes,custom.scenario.goods)
	legacy.trip = old_book.quote("青溪村","石桥镇",0,legacy.trip.day)
	assert(slot.write(legacy))
	assert(archive.load_atlas(custom) and archive.message == "已读取上次存档")
	assert(custom.trip == legacy.trip)
	arrive(custom)
	assert(custom.roads.received["石桥镇"] == 1)
	# Scenario authors can designate a grain supplier outside the Han village.
	# Check both a debited consignment and a short-stock trip across a real load.
	custom.return_to_map()
	custom.scenario = custom.scenario.duplicate(true)
	custom.scenario.goods["青溪村"] = ["石桥镇","稻米"]
	custom.regenerate()
	custom.roads.freight.deposit("青溪村","稻米",120)
	var available: int = custom.roads.freight.grain_available("青溪村","稻米")
	custom.visit(0)
	custom.start_journey("石桥镇")
	assert(custom.trip.grain_units == 100 and custom.roads.freight.grain_available("青溪村","稻米")==available-100)
	assert(archive.save_atlas(custom) and archive.load_atlas(custom) and archive.message=="已读取上次存档")
	custom.finish_journey(false)
	assert(custom.roads.freight.grain_available("青溪村","稻米")==available)
	custom.roads.freight.withdraw_grain("青溪村","稻米",available-7)
	custom.start_journey("石桥镇")
	assert(custom.trip.cargo.is_empty() and "空车" in custom.trip.supply_note)
	assert(archive.save_atlas(custom) and archive.load_atlas(custom) and archive.message=="已读取上次存档")
	assert(custom.roads.freight.grain_available("青溪村","稻米")==7)
	custom.free()
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)
	print("PASS atlas save, weather continuation, split camera, district walk, trip return, shared delivery and custom scenario identity")
	quit()

func check_legacy_atlas(atlas, archive: Archive, path: String) -> void:
	var changan: int = atlas.scenario.cities.find(atlas.roads.sites["长安"])
	atlas.visit(changan)
	assert(not atlas.district.land.watershed.has_stream and archive.save_atlas(atlas))
	var legacy: Dictionary = archive._slot(atlas)._read(path)
	legacy.version = 6
	legacy.calendar = float(atlas.SEASON_HOURS) - 6.
	legacy.weather.erase("term")
	legacy.town.selection = 10
	var station: Dictionary = atlas.hazards.stations["交趾"]
	var start: int = legacy.weather.hours
	var flood := {"id": "交趾/flood/%d" % start, "kind": "flood", "name": "洪涝", "place": "交趾",
		"position": station.position, "start": start, "end": start + 24, "severity": 1,
		"radius": .44 * (1. + .45), "terrain": "河湖平地", "trigger": ""}
	legacy.hazards.active.push_front(flood)
	assert(station.terrain != flood.terrain)
	var district = atlas.district
	archive._atlas = atlas
	var damaged := legacy.duplicate(true)
	damaged.hazards.active[0].terrain = "无效地貌"
	assert(not archive.restore(damaged) and atlas.district == district)
	damaged = legacy.duplicate(true)
	damaged.location = atlas.scenario.cities.find(atlas.roads.sites["柳溪村"])
	assert(not archive.restore(damaged) and atlas.district == district)
	assert(archive.restore(legacy))
	archive._atlas = null
	assert(atlas.district.town_name == "长安" and atlas.district.selection == 12)
	assert(atlas.atmosphere_time == legacy.clock and atlas.season == legacy.weather.season and atlas.day_in_season() == 89)
	assert(is_equal_approx(fposmod(atlas.calendar, 24.), fposmod(legacy.clock + 10., 24.)))
	var restored: Dictionary = atlas.hazards.active()[0]
	assert(restored.id == flood.id and restored.end == flood.end and restored.terrain == station.terrain)
	assert(flood.terrain == "河湖平地")
	assert(archive.save_atlas(atlas) and archive.load_atlas(atlas) and archive.message == "已读取上次存档")
	var current: Dictionary = archive._slot(atlas)._read(path)
	current.hazards.active[0].terrain = flood.terrain
	archive._atlas = atlas
	assert(not archive.restore(current))
	archive._atlas = null
