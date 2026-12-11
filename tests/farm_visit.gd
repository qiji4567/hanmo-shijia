extends SceneTree

const Atlas = preload("res://atlas/atlas.tscn")
const Archive = preload("res://atlas/atlas_save.gd")
const Slot = preload("res://life/save_slot.gd")

func _initialize() -> void: call_deferred("run")

func run() -> void:
	var atlas = Atlas.instantiate()
	root.add_child(atlas)
	atlas.automatic = false
	atlas.open_farms()
	var book = atlas.nature_panel.farm_almanac
	assert(atlas.nature_panel.tabs.current_tab == 4 and book.village_button.visible)
	book.village_button.pressed.emit()
	assert(atlas.district.town_name == "柳溪村" and atlas.district.selection == 5)
	assert(atlas.village_panel.tab == "田亩农事")
	atlas.close_village_register()
	atlas.return_to_map()
	var index: int = atlas.scenario.cities.find(atlas.roads.sites["南海"])
	atlas.jump(index+1)
	atlas.open_farms()
	book = atlas.nature_panel.farm_almanac
	var f: Dictionary = atlas.farms.fields["南海"]
	assert(book.picker.selected == index and "水稻" in book.field_title.text)
	assert(book.work_button.text == "播下种谷")
	var seeds: int = f.seed
	book.work_button.pressed.emit()
	assert(f.stage == "sown" and f.seed == seeds - atlas.farms.SOW_SEED and f.store == 0)
	book.wait_button.pressed.emit()
	atlas.tick_farm_wait()
	if atlas.farm_wait_hour >= 0: book.wait_button.pressed.emit()
	assert(atlas.farm_wait_hour == -1 and not atlas.is_processing())
	book.day_button.pressed.emit()
	assert(atlas.climate.hours >= 25 and f.days > 0 and f.store == 0)
	atlas.visit_farm(false)
	assert(atlas.district.town_name == "南海" and atlas.district.farm.crop == "稻")
	assert(atlas.district.farm.stage == f.stage and atlas.district.selection == 5)
	atlas.change_season()
	atlas.change_season()
	assert(atlas.farms.fields["南海"].store == 0 and atlas.farms.fields["南海"].ripe == 0)
	var path := "user://test_farm_ledger_%d.save" % OS.get_process_id()
	var archive := Archive.new(path)
	assert(archive.save_atlas(atlas))
	var original: Dictionary = atlas.farms.fields.duplicate(true)
	atlas.advance_time(49.)
	assert(archive.load_atlas(atlas) and atlas.farms.fields == original)
	var old: Dictionary = Slot.new(path)._read(path)
	old.version = 4
	old.calendar = fposmod(old.calendar - 10., atlas.SEASON_HOURS)
	old.erase("farms")
	assert(Slot.new(path).write(old) and archive.load_atlas(atlas))
	assert(atlas.farms.fields["南海"].stage == "fallow" and atlas.farms.fields["南海"].harvested == 0)

	atlas.return_to_map()
	atlas.visit(atlas.scenario.cities.find(atlas.roads.sites["柳溪村"]))
	for hour in 240:
		if atlas.roads.closure_note("柳溪村","洛阳").is_empty(): break
		atlas.advance_time(1.)
	assert(atlas.roads.closure_note("柳溪村","洛阳").is_empty())
	var e: Dictionary = atlas.village_world.state.economy
	e.grain = 103
	atlas.start_journey("洛阳")
	assert(e.grain == 3 and atlas.trip.grain_units == 100)
	assert(archive.save_atlas(atlas))
	atlas.finish_journey(false)
	assert(e.grain == 103)
	assert(archive.load_atlas(atlas))
	e = atlas.village_world.state.economy
	assert(e.grain == 3)
	atlas.finish_journey(false)
	assert(e.grain == 103 and atlas.roads.received.is_empty())
	e.grain = 2
	atlas.start_journey("洛阳")
	assert(atlas.trip.cargo.is_empty() and not atlas.trip.has("grain_units") and e.grain == 2)
	assert(archive.save_atlas(atlas) and archive.load_atlas(atlas))
	atlas.finish_journey(true)
	assert(atlas.roads.received.is_empty() and atlas.village_world.state.economy.grain == 2)
	atlas.free()
	for suffix in ["",".bak"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(path+suffix)
	print("PASS farm almanac, field visit, regional sowing, calendar, old saves, grain debit, return and empty cart")
	quit()
