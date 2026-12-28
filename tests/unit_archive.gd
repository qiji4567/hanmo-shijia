extends SceneTree

const Atlas = preload("res://atlas/atlas.tscn")
const Land = preload("res://atlas/country_land.gd")

func _initialize() -> void:
	call_deferred("run")

func open_archive(atlas) -> void:
	for item in atlas.find_children("*", "Button", true, false):
		if item.text == "万物档案" and item.is_visible_in_tree():
			item.pressed.emit()
			return
	assert(false, "The archive must be reachable from the visible toolbar")

func run() -> void:
	var atlas = Atlas.instantiate()
	root.add_child(atlas)
	var village: Dictionary = atlas.village_world.state
	var before := village.duplicate(true)
	var prefix := "village/%d/" % village.seed
	var he_zhao := prefix + "he_zhao"
	var household := prefix + "household/he"
	var village_point := Vector2(atlas.village_site.x, atlas.village_site.z)
	var cell := Vector2i((Land.project(village_point) / 512.).floor())
	var farm: Dictionary = atlas.rural_farms.visit_site(cell, 200., 1, 2, village.hour)
	open_archive(atlas)
	assert(atlas.unit_archive_layer != null and not atlas.is_processing() and not atlas.atlas_ui.visible)
	var panel = atlas.unit_archive_layer.get_child(0)
	var entries: Dictionary = panel.archive.entries
	assert(entries.has(he_zhao) and entries[household].links.has(he_zhao))
	assert(entries[he_zhao].links.has(household) and entries[he_zhao].lines.has("出生地：旧籍未载"))
	var coat: String = village.people.he_zhao.dressed.coat
	assert(entries[prefix + "clothing/" + coat].links.has(he_zhao))
	assert(entries[prefix + "place/home_he"].links.has(household))
	assert(entries.has(prefix + "field/1"))
	var field_id := prefix + "%s/畦1" % farm.place
	var farm_house := prefix + str(farm.book.house_info(farm.place, 0).id)
	assert(entries[field_id].links.has(farm_house) and entries[farm_house].links.has(field_id))
	var field: Dictionary = farm.book.plot_view(farm.place, 0)
	assert(entries[field_id].lines.has("登记农人：" + str(field.worker_name)))
	assert(entries[field_id].links.has(prefix + str(field.worker_id)))
	assert(not entries[field_id].lines.has("当值农人：" + str(field.worker_name)))
	var service = atlas.roads.links["柳溪村"].values().front()
	assert(entries[service.crews[0].id].links.has(service.crews[0].person_id))
	assert(village == before, "Browsing must leave the village unchanged")
	panel.search.text = he_zhao
	panel.refresh()
	assert(panel.list.item_count == 1 and panel.selected_id == he_zhao)
	panel.search.text = "无匹配条目"
	panel.refresh()
	assert(panel.list.item_count == 0 and not panel.resident.visible)
	panel.follow(household)
	assert(panel.selected_id == household and panel.search.text == "")
	panel.follow(he_zhao)
	panel.resident.pressed.emit()
	assert(atlas.unit_archive_layer == null and atlas.village_panel.selected == "he_zhao")
	atlas.close_village_register()
	assert(atlas.atlas_ui.visible and atlas.is_processing())

	var liuxi: int = atlas.scenario.cities.find(atlas.roads.sites["柳溪村"])
	atlas.visit(liuxi)
	var willow: Dictionary = atlas.district.gate_tree_subject()
	assert(not willow.is_empty())
	atlas.journal.encounter(willow, int(atlas.climate.hours) + 10)
	open_archive(atlas)
	panel = atlas.unit_archive_layer.get_child(0)
	assert(panel.archive.entries[willow.id].kind == "植物" and not atlas.district.controls.visible)
	panel.closed.emit()
	assert(atlas.district.controls.visible and atlas.is_processing())
	atlas.return_to_map()
	var restored_journal = atlas.FieldJournal.new()
	assert(restored_journal.restore(atlas.journal.snapshot(), village.hour))
	atlas.journal = restored_journal
	open_archive(atlas)
	panel = atlas.unit_archive_layer.get_child(0)
	assert(panel.archive.entries[willow.id].title == willow.name and panel.archive.entries.has(he_zhao))
	panel.closed.emit()
	atlas.free()
	print("PASS searchable village archive, related records, shared resident and tree IDs, modal restoration and read-only browsing")
	quit()
