extends SceneTree

const Archive = preload("res://atlas/atlas_save.gd")
const Field = preload("res://atlas/field_observations.gd")

func _initialize() -> void:
	call_deferred("run")

func open_site(atlas, title: String) -> void:
	atlas.open_nature()
	var panel = atlas.nature_panel
	panel.tabs.current_tab = panel.tabs.get_tab_count()-1
	for button: Button in panel.tabs.find_children("*","Button",true,false):
		if button.text == title:
			button.pressed.emit()
			return
	assert(false,"Missing animal observation site: "+title)

func run() -> void:
	var atlas = preload("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic = false
	open_site(atlas,"柳溪村 · 篱边观鹰")
	var district = atlas.district
	assert(district.town_name == "柳溪村" and district.selection == district.HAWK_VIEW)
	var meadow: Array = district.observed_animals()
	for species in ["树麻雀","雀鹰"]:
		var index := meadow.find_custom(func(row): return row.species == species)
		assert(index >= 0)
		var bird: Dictionary = meadow[index]
		district.inspect_observation(bird)
		assert(atlas.journal_panel.live_id == bird.id and atlas.journal_panel.live_card.lenses.size() == 5)
		atlas.close_journal()
	open_site(atlas,"柳溪村 · 何家鸡舍")
	district = atlas.district
	assert(district.selection == district.YARD_VIEW)
	var chickens: Array = district.observed_animals().filter(func(row): return row.species=="家鸡")
	assert(chickens.size() >= 3)
	var chick: Dictionary = chickens.filter(func(row): return "雏鸡" in row.name).front()
	assert(Field.position_of(chick).distance_to(district.target)<6.)
	district.inspect_observation(chick)
	assert(atlas.journal.notes[chick.id].species == "家鸡" and atlas.journal_panel.live_card.lenses.size() == 5)
	atlas.close_journal()
	district.street()
	assert(district.on_foot and district.walker.position.distance_to(district.poultry.position)<5.)
	var path := "user://test_avian_visits_%d.save" % OS.get_process_id()
	var archive := Archive.new(path)
	var yard: Dictionary = atlas.journal.poultry_yard.duplicate(true)
	var birds: Dictionary = atlas.journal.meadow_birds.duplicate(true)
	assert(not yard.is_empty() and not birds.is_empty())
	assert(archive.save_atlas(atlas) and archive.load_atlas(atlas))
	district = atlas.district
	assert(district.on_foot and district.selection == district.YARD_VIEW)
	assert(district.viewpoint.get_selected_id() == district.YARD_VIEW)
	assert(atlas.journal.poultry_yard == yard and atlas.journal.meadow_birds == birds)
	assert(not Field.match_subject(district.observed_animals(),chick.id).is_empty())
	var saved: Dictionary = atlas.journal.snapshot().duplicate(true)
	var journal := preload("res://atlas/field_journal.gd").new()
	for key in ["meadow_birds","poultry_yard"]:
		var bad := saved.duplicate(true)
		bad[key] = {"broken":true}
		assert(not journal.restore(bad,10))
	saved.erase("meadow_birds")
	saved.erase("poultry_yard")
	assert(journal.restore(saved,10) and journal.poultry_yard.is_empty() and journal.meadow_birds.is_empty())
	atlas.return_to_map()
	atlas.advance_time(48.)
	open_site(atlas,"柳溪村 · 何家鸡舍")
	district = atlas.district
	var older := Field.match_subject(district.observed_animals(),chick.id)
	assert(older.age_days == chick.age_days+2 and older.dam == chick.dam)
	district.viewpoint.item_selected.emit(district.viewpoint.get_item_index(district.HAWK_VIEW))
	assert(district.selection == district.HAWK_VIEW and district.viewpoint.get_selected_id() == district.HAWK_VIEW)
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	atlas.free()
	print("PASS bird observation viewpoints, individual field notes, walking, archive and old journals")
	quit()
