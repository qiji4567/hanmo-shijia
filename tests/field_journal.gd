extends SceneTree

const Atlas = preload("res://atlas/atlas.tscn")
const Example = preload("res://examples/river_valley/atlas.tscn")
const Archive = preload("res://atlas/atlas_save.gd")
const Slot = preload("res://life/save_slot.gd")
const Journal = preload("res://atlas/field_journal.gd")
const Fauna = preload("res://atlas/fauna_stories.gd")
const OtherLife = preload("res://atlas/other_life_stories.gd")

func _initialize() -> void:
	call_deferred("run")

func press(node: Node, title: String) -> void:
	for b in node.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and b.text == title:
			b.pressed.emit()
			return
	assert(false, "Button unavailable: " + title)

func run() -> void:
	var atlas = Atlas.instantiate()
	root.add_child(atlas)
	var day_start: int = atlas.village_world.state.hour
	press(atlas.atlas_ui,"万物手记")
	for button in atlas.journal_panel.find_children("*","Button",true,false):
		assert(button.text != "另记两行青粟垫车")
	press(atlas.journal_panel, "暂留空栏")
	press(atlas.journal_panel, "去村外循鹿")
	var panel = atlas.journal_panel
	var deer: String = panel.selected
	var note: Dictionary = atlas.journal.notes[deer]
	assert(note.title == "缺口" and panel.beside_subject and atlas.district.town_name == "柳溪村")
	assert(not atlas.is_processing() and not atlas.journal.can_rule(1) and atlas.district.camera.h_offset > 0)
	press(panel, note.labels[0])
	press(panel, note.labels[4]+" · 夹页")
	press(panel, note.readings[0].label)
	press(panel, "将这页与东畦旧账对读")
	assert(is_zero_approx(atlas.district.camera.h_offset))
	press(panel, "照录鹿迹，数目存疑")
	assert(atlas.journal.previous_verdict == 0 and not atlas.journal.can_rule(2))
	press(panel, "去村口看柳")
	panel = atlas.journal_panel
	var willow: String = panel.selected
	assert(atlas.journal.notes[willow].species == "柳树")
	press(panel, atlas.journal.notes[willow].labels[0]+" · 夹页")
	press(panel, "将这页与东畦旧账对读")
	press(panel, "翻何昭的家录")
	panel = atlas.journal_panel
	var farmer: String = panel.selected
	assert(atlas.village_panel.selected == "he_zhao" and atlas.journal.notes[farmer].name == "何昭")
	press(panel, atlas.journal.notes[farmer].labels[1]+" · 夹页")
	press(panel,"将这页与东畦旧账对读")
	press(panel,"另记两行青粟垫车")
	assert(atlas.journal.verdict == 2 and atlas.journal.previous_verdict == 1)
	press(panel,"收起手记")
	assert(atlas.village_layer.visible and not atlas.is_processing())
	press(atlas.village_panel,"返回柳溪村")
	assert(atlas.is_processing() and atlas.village_world.state.hour == day_start)
	atlas.manual_advance()
	atlas.district.inspect_observation(atlas.district.case_subject("deer"))
	assert(atlas.journal.notes.size() == 3 and note.visits.size() == 2 and atlas.journal_panel.selected == deer)
	for i in [1,2,3]: press(atlas.journal_panel, note.labels[i])
	press(atlas.journal_panel, note.readings[1].label)
	assert(note.seen.size() == 5 and note.choice == 1)
	press(atlas.journal_panel,"收起手记")
	atlas.return_to_map()
	var path := "user://journal_test_%d.save" % OS.get_process_id()
	var archive := Archive.new(path)
	var slot := Slot.new(path)
	assert(archive.save_atlas(atlas))
	var expected: Dictionary = atlas.journal.snapshot().duplicate(true)
	atlas.regenerate()
	assert(atlas.journal.notes.is_empty() and archive.load_atlas(atlas))
	assert(atlas.journal.snapshot() == expected)
	press(atlas.atlas_ui, "万物手记")
	panel = atlas.journal_panel
	panel.turn_to(willow)
	assert(panel.live_id.is_empty() and atlas.journal.notes[willow].seen.size() == 1)
	press(panel, "收起手记")
	var legacy := slot._read(path)
	legacy.version = 2
	legacy.erase("journal")
	assert(slot.write(legacy) and archive.load_atlas(atlas) and atlas.journal.notes.is_empty())
	expected.notes[willow].seen[5] = {"text":"", "hour":0}
	var bad := Journal.new()
	assert(not bad.restore(expected) and bad.notes.is_empty())
	for suffix in ["",".bak"]:
		DirAccess.remove_absolute(path+suffix)
	for species: String in OtherLife.PLANTS:
		for i in 2:
			check_card(OtherLife.profile({"kind":"plant","species":species,"index":i}))
	for role: String in OtherLife.STREET_TALES:
		check_card(OtherLife.profile({"kind":"person","species":role,"place":"洛阳 · 市集","activity":"当值"}))
	for id: String in atlas.village_world.state.order:
		check_card(OtherLife.profile({"kind":"person","resident_id":id,"village":atlas.village_world.state}))
	for species: String in ["鹿","草甸鸟","狼","水鸟","鲤鱼","青海湖裸鲤"]:
		for i in 12: check_card(Fauna.profile({"species":species,"index":i}))
	atlas.free()
	var custom = Example.instantiate()
	root.add_child(custom)
	press(custom.atlas_ui, "万物手记")
	assert(not custom.journal_panel.has_case and custom.journal.notes.is_empty())
	press(custom.journal_panel, "去当地察看生灵")
	assert(custom.district.field_menu.get_popup().item_count > 0)
	custom.district.field_menu.get_popup().hide()
	var locals: Array = custom.district.observed_people()
	assert(not locals.is_empty())
	custom.district.inspect_observation(locals[0])
	var street: Dictionary = custom.journal.notes[locals[0].id]
	assert(street.name == locals[0].name and custom.journal_panel.beside_subject and street.labels.size() == 5)
	custom.close_journal()
	custom.free()
	print("PASS field guide, first and repeat sightings, three-source case, revisable readings, legacy saves, all species and custom maps")
	quit()

func check_card(card: Dictionary) -> void:
	assert(not card.title.is_empty() and not card.lead.is_empty() and card.lenses.size() == 5 and card.readings.size() >= 2)
	for entry in card.lenses + card.readings:
		assert(not entry.label.is_empty() and not entry.text.is_empty())
