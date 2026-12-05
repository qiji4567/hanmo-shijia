extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func find_button(node: Node, caption: String) -> Button:
	if node is Button and node.text == caption:
		return node
	for child in node.get_children():
		var found := find_button(child, caption)
		if found: return found
	return null

func run() -> void:
	var atlas = preload("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic = false
	find_button(atlas.atlas_ui, "山川手记").pressed.emit()
	var panel = atlas.nature_panel
	assert(panel.visible and not atlas.atlas_ui.visible and not atlas.is_processing())
	panel.tabs.current_tab = 1
	find_button(panel, "河口堆积").pressed.emit()
	assert(panel.stage_view.stage == 3 and "岸线" in panel.stage_note.text)
	assert(panel.stage_view.sediment_surface(.57) < .49 and panel.stage_view.rock_surface(.57) > .49)
	panel.tabs.current_tab = 2
	find_button(panel, "前往　长江 · 荆江").pressed.emit()
	assert(atlas.country != null and atlas.nature_panel == null)
	find_button(atlas.country.controls, "山川手记").pressed.emit()
	panel = atlas.nature_panel
	assert("长江" in panel.heading.text)
	var before: int = atlas.climate.hours
	find_button(panel, "推演 8 小时，再观此地").pressed.emit()
	assert(atlas.climate.hours == before + 8 and not atlas.automatic)
	panel.tabs.current_tab = 2
	find_button(panel, "前往　汉中 · 山溪瀑布").pressed.emit()
	assert(atlas.district.town_name == "汉中" and atlas.country == null)
	find_button(atlas.district.controls, "山川手记").pressed.emit()
	panel = atlas.nature_panel
	assert(panel.observation.get_child(0).text == "瀑布")
	find_button(panel, "合上手记").pressed.emit()
	assert(atlas.district.controls.visible and atlas.district.can_process() and atlas.is_processing())
	atlas.return_to_map()
	atlas.toggle_habitats()
	assert(atlas.river_labels.visible and atlas.river_labels.get_child_count() == 2)
	assert(atlas.habitats.sample(Vector2(33.6, -24.0)) == "steppe")
	print("PASS nature notebook coast formation, atlas and local visits, river and falls, calendar and overlay")
	quit()
