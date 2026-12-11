extends SceneTree
const Atlas = preload("res://atlas/atlas.tscn")
const Archive = preload("res://atlas/atlas_save.gd")
const Slot = preload("res://life/save_slot.gd")

class WeatherFixture:
	var readings := {"temp":25., "wetness":.98, "precip":.92, "kind":2, "humidity":.92, "wind":Vector2(7.,0.), "snow":0.}
	func sample_at(_x: float, _z: float) -> Dictionary: return readings

func _initialize() -> void: call_deferred("run")

func run() -> void:
	var atlas = Atlas.instantiate()
	root.add_child(atlas)
	atlas.automatic = false
	atlas.hazard_button.pressed.emit()
	var panel = atlas.nature_panel
	var report = panel.disaster_report
	assert(panel.tabs.current_tab == 3 and report.profile.heights.size() >= 6)
	report.wait_button.pressed.emit()
	atlas._process(.1)
	report.wait_button.pressed.emit()
	assert(report.current_hour == 1 and not atlas.is_processing())
	report.wait_button.pressed.emit()
	for i in 72:
		atlas._process(.1)
		if not report.waiting: break
	assert(not report.waiting and report.visit_button.visible and not report.chosen_id.is_empty())
	var record: Dictionary = report.records[report.picker.selected - 1].duplicate(true)
	assert(record.start == atlas.climate.hours and atlas.village_world.state.hour == record.start + 10)
	var when: int = atlas.climate.hours
	report.visit_button.pressed.emit()
	assert(atlas.district.town_name == record.place and atlas.district.hazards.levels.has(record.kind))
	assert(atlas.climate.hours == when and not atlas.automatic)
	atlas.open_disaster_report()
	atlas.nature_panel.disaster_report.map_button.pressed.emit()
	assert(atlas.district == null and atlas.analysis_layer.visible and not atlas.hazard_areas.displayed.is_empty())
	assert(Vector2(atlas.focus.x,atlas.focus.z).is_equal_approx(record.position))

	var path := "user://regional_disaster_visit_%s.save" % OS.get_process_id()
	var archive := Archive.new(path)
	var storage := Slot.new(path)
	assert(archive.save_atlas(atlas))
	var before: Dictionary = atlas.hazards.snapshot()
	var legacy: Dictionary = storage._read(path)
	legacy.version = 3
	legacy.erase("hazards")
	atlas.advance_time(8.25)
	var after: Dictionary = atlas.hazards.snapshot()
	assert(archive.load_atlas(atlas) and atlas.hazards.snapshot() == before)
	atlas.advance_time(8.25)
	assert(atlas.hazards.snapshot() == after)
	assert(storage.write(legacy) and archive.load_atlas(atlas))
	assert(atlas.hazards.hour == when and atlas.hazards.active().is_empty() and atlas.hazards.recent().is_empty())
	assert(atlas.hazard_areas.displayed.is_empty())
	var fixture := WeatherFixture.new()
	atlas.hazards.advance(when + 18, 1, fixture)
	atlas.sync_hazard_areas()
	assert(not atlas.roads.closures.is_empty())
	var place: String = atlas.roads.closures.keys()[0]
	var destination: String = atlas.roads.neighbors[place][0]
	atlas.visit(atlas.scenario.cities.find(atlas.roads.sites[place]))
	assert(atlas.district.depart.disabled and "暂缓发车" in atlas.district.quote_label.text)
	atlas.start_journey(destination)
	assert(atlas.trip.is_empty())
	fixture.readings.merge({"precip":0., "kind":0, "temp":15., "humidity":.45, "wetness":.40}, true)
	atlas.hazards.advance(when + 200, 0, fixture)
	atlas.sync_hazard_areas()
	assert(not atlas.district.depart.disabled)
	atlas.start_journey(destination)
	assert(not atlas.trip.is_empty())
	atlas.finish_journey(false)
	atlas.return_to_map()
	atlas.regenerate()
	atlas.change_season()
	atlas.advance_time(24.)
	atlas.open_disaster_report()
	var relief_button: Button = atlas.nature_panel.disaster_report.village_button
	assert(relief_button.visible)
	relief_button.pressed.emit()
	assert(atlas.district.town_name == "柳溪村" and atlas.village_panel.tab == "村中记事")
	for suffix in ["", ".bak"]:
		if FileAccess.file_exists(path + suffix): DirAccess.remove_absolute(path + suffix)
	atlas.free()
	print("PASS disaster watch, site inspection, footprint, save continuation, legacy migration and road recovery")
	quit()
