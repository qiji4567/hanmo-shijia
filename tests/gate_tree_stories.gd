extends SceneTree
const Atlas = preload("res://atlas/atlas.tscn")
const Journal = preload("res://atlas/field_journal.gd")
const Field = preload("res://atlas/field_observations.gd")
const GateTrees = preload("res://atlas/gate_tree_stories.gd")

func _initialize() -> void:
	call_deferred("run")

func read_old_case(atlas, tree: Dictionary) -> Dictionary:
	var journal = atlas.journal
	var old := tree.duplicate()
	old.erase("gate_town")
	old.name = ""
	var card: Dictionary = journal.encounter(old,10)
	journal.examine(old.id,0,card)
	journal.examine(old.id,3,card)
	journal.record_choice(old.id,1)
	var deer: Dictionary = atlas.district.case_subject("deer")
	journal.examine(deer.id,4,journal.encounter(deer,10))
	atlas.observe_resident("he_zhao")
	var id: String = atlas.journal_panel.selected
	journal.examine(id,1,atlas.journal_panel.live_card)
	atlas.close_journal()
	journal.rule(2)
	assert(journal.verdict==2)
	return {"title":card.title, "clipping":journal.notes[old.id].seen[0].duplicate(true)}

func run() -> void:
	var atlas = Atlas.instantiate()
	root.add_child(atlas)
	atlas.automatic = false
	var species := {"洛阳":"阔叶树","成都":"柳树","南海":"榕树","辽东":"松树","柳溪村":"柳树"}
	for place: String in species:
		atlas.visit(atlas.scenario.cities.find(atlas.roads.sites[place]))
		var district = atlas.district
		district.select_view(0)
		var tree: Dictionary = district.gate_tree_subject()
		var older: Dictionary = read_old_case(atlas,tree) if place=="柳溪村" else {}
		assert(tree.species==species[place] and tree.name==GateTrees.TALES[place][0])
		var point := Field.position_of(tree)
		assert(point.is_equal_approx(Vector3(-14,0,56) if GateTrees.SLOTS[place]==0 else Vector3(17.4,0,62)))
		var coords: PackedVector3Array = district.nature.field_plants.plants[tree.species]
		assert(point.is_equal_approx(coords[tree.index]))
		district.open_observation_menu()
		var popup = district.field_menu.get_popup()
		var found := false
		for submenu in popup.get_children():
			if not submenu is PopupMenu: continue
			for i in submenu.item_count:
				var candidate = submenu.get_item_metadata(i)
				if candidate==null or candidate.id!=tree.id: continue
				assert(submenu.get_item_text(i).begins_with(tree.name))
				submenu.index_pressed.emit(i)
				found = true
				break
		popup.hide()
		assert(found,place+"门口菜单找不到 "+tree.name)
		var card: Dictionary = atlas.journal_panel.live_card
		assert(card.local_story and card.title==tree.name and card.lenses.size()==5)
		assert(card.lenses[1].text.contains(tree.activity))
		var neighbour: String = district.nature.field_plants.neighbour_note(tree.species,tree.index)
		assert(card.lenses[2].text.contains(neighbour))
		atlas.close_journal()
		if place=="柳溪村":
			var note: Dictionary = atlas.journal.notes[tree.id]
			assert(note.role=="willow" and note.old_page.contains(older.title) and note.seen[0]==older.clipping)
			assert(atlas.journal.can_rule(2) and Journal.new().restore(atlas.journal.snapshot()))
		atlas.return_to_map()
		await process_frame
	atlas.free()
	print("PASS five named gate trees, menu picks, actual species and neighbours, and adjudicated legacy willow clipping")
	quit()
